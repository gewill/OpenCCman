#!/usr/bin/env python3
"""Observe production Vision work before cancellation, then recognize a new image.

macOS only. Uses synthetic images and a new output directory; never opens an App.
This service probe does not establish SwiftUI sheet or workspace behavior.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
args = parser.parse_args()
output = args.output.resolve()
output.mkdir(parents=True, exist_ok=False)
here = Path(__file__).resolve().parent
root = here.parents[3]
source = root / "OpenCCman/Services/ImageTextRecognizer.swift"
expected = "\n".join(["NEW OCR REOPEN 85920731"] * 5)


def run(command, **kwargs):
    return subprocess.run(command, check=True, timeout=120, **kwargs)


def events(path):
    return [json.loads(line) for line in path.read_text().splitlines() if line]


run(["swiftc", "-O", str(here / "Fixture.swift"), "-o", str(output / "fixture")])
run([str(output / "fixture"), str(output)])
run(["swiftc", "-O", "-g", str(source), str(here / "Probe.swift"), "-o", str(output / "probe")])
report = {
    "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
    "source_revision": subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip(),
    "host": subprocess.check_output(["sw_vers"], text=True),
    "xcode": subprocess.check_output(["xcodebuild", "-version"], text=True),
    "images": {name: hashlib.sha256((output / name).read_bytes()).hexdigest() for name in ["dense.png", "new.png"]},
    "runs": [],
}
# A noncancelled control rules out an image that fails before OCR can complete.
control = output / "control"
control.mkdir()
for name in ["dense.png", "new.png"]:
    shutil.copy2(output / name, control / name)
with (control / "events.jsonl").open("w") as stdout, (control / "stderr.txt").open("w") as stderr:
    completed = run([str(output / "probe"), str(control)], stdout=stdout, stderr=stderr)
control_events = events(control / "events.jsonl")
control_by_name = {row["event"]: row for row in control_events}
if "old_succeeded" not in control_by_name or "OLD OCR CANCEL 73194628" not in control_by_name["old_succeeded"]["text"]:
    raise SystemExit("FAIL: the synthetic old image did not produce its reference label without cancellation")
if control_by_name.get("reopen_finished", {}).get("text") != expected:
    raise SystemExit("FAIL: the synthetic new image did not produce its expected text")
report["control"] = {"exit_code": completed.returncode, "events": control_events}
for index in range(3):
    directory = output / f"run-{index + 1}"
    directory.mkdir()
    for name in ["dense.png", "new.png"]:
        shutil.copy2(output / name, directory / name)
    event_file = directory / "events.jsonl"
    active_sample = None
    with event_file.open("w") as stdout, (directory / "stderr.txt").open("w") as stderr:
        process = subprocess.Popen([str(output / "probe"), str(directory), "active"], stdout=stdout, stderr=stderr)
        try:
            deadline = time.monotonic() + 5
            while not event_file.stat().st_size and process.poll() is None and time.monotonic() < deadline:
                time.sleep(0.005)
            snapshot = directory / "active.sample.txt"
            sample_started = time.time()
            sample = subprocess.run(
                ["sample", str(process.pid), "3", "1", "-file", str(snapshot)],
                capture_output=True, text=True, timeout=10,
            )
            sample_finished = time.time()
            (directory / "sample.log").write_text(sample.stdout + sample.stderr)
            stack = snapshot.read_text() if snapshot.exists() else ""
            if sample.returncode == 0 and re.search(r"VNImageRequestHandler.*perform", stack) and "VNRecognizeTextRequest internalPerform" in stack:
                active_sample = snapshot.name
            (directory / "reopen").write_text("sampling finished; allow the new image request\n")
            process.wait(timeout=30)
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=10)
    rows = events(event_file)
    by_name = {row["event"]: row for row in rows}
    passed = (
        active_sample is not None and process.returncode == 0
        and "old_succeeded" not in by_name and "old_failed" in by_name
        and "cancel_invoked" in by_name and "reopen_finished" in by_name
        and by_name["cancel_invoked"]["uptime"] < by_name["old_failed"]["uptime"]
        and by_name["reopen_finished"]["text"] == expected
    )
    report["runs"].append({"pid": process.pid, "active_sample": active_sample, "exit_code": process.returncode, "passed": passed, "sample_started": sample_started, "sample_finished": sample_finished, "events": rows})
    (output / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2))
    if not passed:
        raise SystemExit(f"FAIL: run {index + 1} did not prove active cancellation and correct reopen; see report.json")
    print(f"PASS: run {index + 1} observed active Vision, cancelled without old text, and recognized the new synthetic image")
