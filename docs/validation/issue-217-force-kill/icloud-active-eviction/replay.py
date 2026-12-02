"""Manual, single-fixture iCloud observation; never used by CI to access iCloud."""
import datetime
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import time

SOURCE_HASH = "ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f"
ORACLE_HASH = "d2c942e321b641a7fb95e8937e8b60c16dff607d4c25aaeb81e2bf1e2a081826"
SOURCE_SIZE = 12_582_908
IDENTITY_KEYS = ("dev", "inode", "size", "mtimeSec", "mtimeNsec")


class CheckFailure(RuntimeError):
    pass


class ProbeTimeout(CheckFailure):
    pass


def require(condition, message):
    if not condition:
        raise CheckFailure(message)


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def release_guard(directory):
    start = time.monotonic()
    reason = "deadline"
    while time.monotonic() - start < 45:
        if (directory / "request-finished").exists():
            reason = "request observation complete"
            break
        time.sleep(0.05)
    result = {
        "utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "monotonic": time.monotonic(),
        "elapsed": time.monotonic() - start,
        "reason": reason,
    }
    (directory / "release").write_text(json.dumps(result))
    (directory / "release-guard-result.json").write_text(json.dumps(result, indent=2) + "\n")


class Replay:
    def __init__(self, binary, source, original, oracle, output, runner=None):
        self.binary = str(binary)
        self.source = os.path.abspath(os.path.expanduser(str(source)))
        self.original_path = str(original)
        self.output = pathlib.Path(output)
        self.output.mkdir(exist_ok=False)
        self.original = pathlib.Path(original).read_bytes()
        self.oracle = pathlib.Path(oracle).read_bytes()
        require(sha256(self.original) == SOURCE_HASH, "Unrecognized local original")
        require(sha256(self.oracle) == ORACLE_HASH, "Unrecognized local reference")
        self.result = {"source_sha256": SOURCE_HASH, "oracle_sha256": ORACLE_HASH, "events": []}
        self.runner = runner
        self.initial = None
        self.source_verified = False
        self.unsafe_reason = None
        self.worker = None
        self.guard = None
        self.worker_log = None
        self.trial = self.output / "trial"
        self.trial.mkdir()
        self.identity_file = self.output / "accepted-source-identity.json"

    def event(self, name, **details):
        event = {
            "event": name,
            "utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
            "monotonic": time.monotonic(),
            **details,
        }
        self.result["events"].append(event)
        (self.output / "report.json").write_text(json.dumps(self.result, indent=2) + "\n")
        return event

    def command(self, name, mode, *arguments, timeout=15, allow_error=False):
        start = self.event(name + "-start")
        try:
            if self.runner is not None:
                code, text = self.runner(mode, *arguments, timeout=timeout)
            else:
                completed = subprocess.run(
                    [self.binary, mode, *map(str, arguments)],
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    text=True,
                    timeout=timeout,
                )
                code, text = completed.returncode, completed.stdout
        except (subprocess.TimeoutExpired, ProbeTimeout) as error:
            self.unsafe_reason = name + " timed out"
            self.event(name + "-timeout", elapsed=time.monotonic() - start["monotonic"])
            raise ProbeTimeout(self.unsafe_reason) from error
        (self.output / (name + ".txt")).write_text(text)
        self.event(name + "-end", returncode=code, elapsed=time.monotonic() - start["monotonic"])
        if not allow_error:
            require(code == 0, name + " failed; inspect its output")
        return code, text

    def state(self, name):
        try:
            _, text = self.command(name, "state", self.source, timeout=5)
            state = json.loads(text)
            require(isinstance(state, dict), "Invalid source metadata response")
            (self.output / (name + ".json")).write_text(json.dumps(state, indent=2) + "\n")
            return state
        except Exception as error:
            self.unsafe_reason = "Source metadata is uncertain: " + str(error)
            raise

    def require_same_source(self, state):
        try:
            require(self.initial is not None, "No accepted initial identity")
            require(state.get("isRegularFile") is True, "Source is not a regular file")
            require(state.get("isUbiquitousItem") is True, "Source is not a cloud item")
            require(state.get("isUploaded") is True, "Source is not confirmed uploaded")
            require(state.get("isUploading") is False, "Upload state is uncertain or active")
            require(state.get("size") == SOURCE_SIZE, "Wrong source size")
            require(all(state.get(key) == self.initial.get(key) for key in IDENTITY_KEYS),
                    "Source path identity changed")
        except CheckFailure as error:
            self.unsafe_reason = str(error)
            raise

    def accept_initial_source(self):
        initial = self.state("before")
        self.initial = initial
        self.result["initial"] = initial
        self.require_same_source(initial)
        require(initial.get("dataless") is True, "Initial source is not a placeholder")
        require(initial.get("downloadingStatus", "").endswith("NotDownloaded"),
                "Initial downloading state is not NotDownloaded")
        self.identity_file.write_text(json.dumps(initial, indent=2) + "\n")
        self.verify_source_content("source-validate-before")
        accepted = {**initial, "acceptedSourcePath": self.source, "acceptedContentSHA256": SOURCE_HASH}
        self.identity_file.write_text(json.dumps(accepted, indent=2) + "\n")
        self.source_verified = True

    def verify_source_content(self, name):
        """Check identity before reading, exact bytes, then identity after reading."""
        try:
            self.require_same_source(self.state(name + "-identity-before"))
            _, text = self.command(name, "validate", self.source, self.original_path,
                                   str(self.identity_file), timeout=15)
            validation = json.loads(text)
            require(validation.get("event") == "validated", "Missing content validation")
            require(validation.get("sha256") == SOURCE_HASH, "Wrong source content")
            require(validation.get("bytes") == SOURCE_SIZE, "Wrong validated source size")
            self.require_same_source(self.state(name + "-identity-after"))
            self.event(name + "-authorized", identity={key: self.initial[key] for key in IDENTITY_KEYS},
                       source_sha256=SOURCE_HASH)
        except (CheckFailure, ValueError) as error:
            self.unsafe_reason = str(error)
            raise

    def request_eviction(self, name):
        require(self.source_verified, "Source content has not been verified")
        require(self.unsafe_reason is None, "Source safety is uncertain")
        self.require_same_source(self.state(name + "-identity-before"))
        active = name.startswith("active-")
        if active:
            self.require_paused()
        phase = "active" if active else "restore"
        arguments = [self.source, self.original_path, str(self.identity_file), phase]
        if active:
            arguments.append(str(self.trial))
        # Active requests inspect metadata and the accepted token only. They do
        # not open/read the source again while the production worker is paused.
        # Restore requests repeat full content verification in the Swift process.
        code, text = self.command(name, "evict", *arguments, timeout=35, allow_error=True)
        try:
            events = [json.loads(line) for line in text.splitlines() if line.strip()]
        except ValueError as error:
            self.unsafe_reason = "Unrecognized eviction response"
            raise CheckFailure(self.unsafe_reason) from error
        started = any(event.get("event") == "evict-start" for event in events)
        returned = any(event.get("event") == "evict-returned" for event in events)
        last = events[-1] if events else {}
        if not started or (code == 0 and not returned) or last.get("domain", "").startswith("Probe."):
            self.unsafe_reason = "Eviction was not authorized or its result is uncertain"
            raise CheckFailure(self.unsafe_reason)
        return code

    def require_paused(self):
        try:
            require(self.worker is not None and self.worker.poll() is None, "Worker is no longer paused")
            require(not (self.trial / "release").exists(), "Release deadline already elapsed")
        except CheckFailure as error:
            self.unsafe_reason = str(error)
            raise

    def stop_owned_processes(self):
        (self.trial / "request-finished").write_text("finally release")
        if self.guard is None:
            (self.trial / "release").touch()
        else:
            try:
                self.guard.wait(timeout=50)
            except subprocess.TimeoutExpired:
                self.guard.kill()
                self.guard.wait()
                (self.trial / "release").touch()
                self.unsafe_reason = "Release guard timed out"
        if self.worker is not None and self.worker.poll() is None:
            try:
                self.worker.wait(timeout=30)
            except subprocess.TimeoutExpired:
                self.worker.kill()
                self.worker.wait()
                self.unsafe_reason = "Owned worker timed out"
                self.event("own-worker-timeout-killed", pid=self.worker.pid)
        if self.worker_log is not None:
            self.worker_log.close()

    def restore_source(self):
        if not self.source_verified or self.unsafe_reason is not None:
            self.event("skipped-restoration", reason=self.unsafe_reason or "source content was never accepted")
            return False
        # A failure/rename after the earlier read cannot authorize cleanup of a
        # new file at the same path. Swift rechecks identity and full content.
        self.request_eviction("restore-evict")
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            restored = self.state("restore-state")
            self.require_same_source(restored)
            self.result["restored"] = restored
            if restored.get("dataless") is True and restored.get("downloadingStatus", "").endswith("NotDownloaded"):
                self.event("restored", restored_not_downloaded=True)
                return True
            time.sleep(0.25)
        self.unsafe_reason = "Restoration deadline elapsed"
        raise ProbeTimeout(self.unsafe_reason)

    def observe(self):
        sentinel = b"OpenCCman 217 active eviction old destination\n"
        self.result["sentinel_sha256"] = sha256(sentinel)
        for mode in ("paused", "normal"):
            (self.trial / (mode + "-output.txt")).write_bytes(sentinel)
        self.accept_initial_source()
        self.state("downloaded-before-convert")
        self.worker_log = (self.output / "worker-paused.jsonl").open("w")
        self.worker = subprocess.Popen(
            [self.binary, "paused", self.source, str(self.trial)],
            stdout=self.worker_log, stderr=subprocess.STDOUT,
        )
        self.event("worker-started", pid=self.worker.pid)
        deadline = time.monotonic() + 30
        while not (self.trial / "paused.json").exists():
            if time.monotonic() >= deadline:
                self.unsafe_reason = "Pause deadline elapsed"
                raise ProbeTimeout(self.unsafe_reason)
            require(self.worker.poll() is None, "Worker exited before pause")
            time.sleep(0.05)
        paused = json.loads((self.trial / "paused.json").read_text())
        self.result["paused"] = paused
        require(paused.get("worker_pid") == self.worker.pid, "Pause marker belongs to another process")
        stage = pathlib.Path(paused["stage_path"])
        body = stage.read_bytes()
        require(0 < len(body) < len(self.oracle) and body == self.oracle[:len(body)], "Wrong written prefix")
        require(sha256(body) == paused["stage_sha256"], "Staging digest mismatch")
        (self.output / "paused-body.bin").write_bytes(body)
        require((self.trial / "paused-output.txt").read_bytes() == sentinel, "Old target changed before request")
        self.state("paused-before-request")
        self.guard = subprocess.Popen([sys.executable, __file__, "--release-guard", str(self.trial)])
        self.event("release-guard-started", pid=self.guard.pid)
        self.require_paused()
        self.request_eviction("active-eviction-request")
        self.state("paused-after-request")
        time.sleep(1)
        self.state("paused-after-request-1s")
        self.require_paused()
        require((self.trial / "paused-output.txt").read_bytes() == sentinel, "Old target changed while paused")
        require(stage.read_bytes() == body, "Staging changed while paused")
        (self.trial / "request-finished").write_text("observed")
        try:
            self.worker.wait(timeout=60)
            self.guard.wait(timeout=50)
        except subprocess.TimeoutExpired as error:
            self.unsafe_reason = "Worker or guard completion timed out"
            raise ProbeTimeout(self.unsafe_reason) from error
        self.worker_log.close()
        self.result["after_conversion"] = self.state("after-conversion-before-any-source-read")
        events = [json.loads(line) for line in (self.output / "worker-paused.jsonl").read_text().splitlines()]
        finished = [event for event in events if event.get("event") == "finished"]
        require(len(finished) == 1, "Missing worker result")
        self.result["paused_worker"] = finished[0]
        self.result["paused_worker_exit"] = self.worker.returncode
        require(self.worker.returncode == 0, "Probe itself failed; inspect worker log")
        for mode in ("paused", "normal"):
            if mode == "normal":
                self.command("normal-retry", "normal", self.source, str(self.trial), timeout=60)
            output = (self.trial / (mode + "-output.txt")).read_bytes()
            self.result[mode + "_target"] = {
                "bytes": len(output), "sha256": sha256(output),
                "matches_oracle": output == self.oracle, "matches_sentinel": output == sentinel,
            }
            require(output in (self.oracle, sentinel), "Unexpected published target bytes")
        require(self.result["normal_target"]["matches_oracle"], "Normal retry did not match reference")
        if finished[0].get("result") == "success":
            require(self.result["paused_target"]["matches_oracle"], "Successful paused conversion has wrong output")
        else:
            require(self.result["paused_target"]["matches_sentinel"], "Failed conversion replaced old target")
        self.result["records_after"] = len(list((self.trial / "recovery").iterdir()))
        self.result["stage_exists_after"] = stage.exists()
        self.event("observation-complete", paused_conversion_result=finished[0].get("result"))

    def run(self):
        error = None
        try:
            self.observe()
        except Exception as caught:
            error = caught
            self.event("observation-error", error=str(caught))
        finally:
            self.stop_owned_processes()
            try:
                restored = self.restore_source()
                require(restored, "Source restoration was not authorized; inspect report")
            except Exception as restore_error:
                self.event("restoration-error", error=str(restore_error))
                if error is None:
                    error = restore_error
        if error is not None:
            raise error


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--release-guard":
        release_guard(pathlib.Path(sys.argv[2]))
        return
    require(len(sys.argv) == 6, "Usage: replay.py PROBE SOURCE ORIGINAL ORACLE NEW_OUTPUT_DIRECTORY")
    Replay(*sys.argv[1:]).run()


if __name__ == "__main__":
    main()
