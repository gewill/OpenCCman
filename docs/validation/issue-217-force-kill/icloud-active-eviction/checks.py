"""Local-only controller safety checks. Mock runner never calls cloud APIs."""
import importlib.util
import json
import os
import pathlib
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True

spec = importlib.util.spec_from_file_location("cloud_eviction_replay", pathlib.Path(__file__).with_name("replay.py"))
replay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(replay)


class LocalProbe:
    def __init__(self, source):
        self.source = source
        self.cloud_calls = []
        self.timeout_validate = False
        self.timeout_state = False
        self.state_error = False
        self.content_reads = 0
        self.placeholder = True
        self.validation_calls = 0
        self.before_eviction_entry = None
        self.authorization_error = False

    def state(self):
        status = self.source.lstat()
        return {
            "dev": status.st_dev, "inode": status.st_ino, "size": status.st_size,
            "mtimeSec": status.st_mtime_ns // 1_000_000_000,
            "mtimeNsec": status.st_mtime_ns % 1_000_000_000,
            "isRegularFile": stat.S_ISREG(status.st_mode), "isUbiquitousItem": True,
            "isUploaded": True, "isUploading": False,
            "dataless": self.placeholder,
            "downloadingStatus": "NotDownloaded" if self.placeholder else "Current",
        }

    def __call__(self, mode, *arguments, timeout):
        if mode == "state":
            if self.state_error:
                return 2, json.dumps({"event": "fatal", "domain": "Mock.MetadataUnavailable"})
            if self.timeout_state:
                raise subprocess.TimeoutExpired("local mock state", timeout)
            return 0, json.dumps(self.state())
        if mode == "validate":
            self.validation_calls += 1
            if self.timeout_validate:
                raise subprocess.TimeoutExpired("local mock validation", timeout)
            self.content_reads += 1
            actual = self.source.read_bytes()
            if replay.sha256(actual) != replay.SOURCE_HASH:
                return 2, json.dumps({"event": "fatal", "domain": "Probe.SourceMismatch"})
            self.placeholder = False
            return 0, json.dumps({"event": "validated", "bytes": len(actual), "sha256": replay.sha256(actual)})
        if mode == "evict":
            if self.authorization_error:
                return 2, json.dumps({"event": "fatal", "domain": "NSCocoaErrorDomain", "code": 257})
            if self.before_eviction_entry is not None:
                self.before_eviction_entry()
            initial = json.loads(pathlib.Path(arguments[2]).read_text())
            current = self.state()
            same_identity = all(current[key] == initial[key] for key in replay.IDENTITY_KEYS)
            accepted = initial.get("acceptedContentSHA256") == replay.SOURCE_HASH
            if not same_identity or not accepted:
                return 2, json.dumps({"event": "fatal", "domain": "Probe.SourceOrPhaseRejected"})
            if arguments[3] == "restore":
                self.content_reads += 1
                if replay.sha256(self.source.read_bytes()) != replay.SOURCE_HASH:
                    return 2, json.dumps({"event": "fatal", "domain": "Probe.SourceOrPhaseRejected"})
            # This is an observation counter, not a call to FileManager.
            self.cloud_calls.append("mock eviction")
            self.placeholder = True
            return 0, (json.dumps({"event": "evict-start"}) + "\n"
                       + json.dumps({"event": "evict-returned"}))
        raise RuntimeError("Unexpected mock mode: " + mode)


class ControllerChecks(unittest.TestCase):
    original = None
    oracle = None

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="openccman-cloud-controller-")
        self.root = pathlib.Path(self.temporary.name)
        self.source = self.root / "synthetic.txt"
        shutil.copyfile(self.original, self.source)
        self.probe = LocalProbe(self.source)
        self.controller = replay.Replay("unused-mock-binary", self.source, self.original,
                                        self.oracle, self.root / "evidence", runner=self.probe)

    def tearDown(self):
        self.temporary.cleanup()

    def test_wrong_size_never_evicts(self):
        self.source.write_bytes(b"wrong synthetic source")
        with self.assertRaises(replay.CheckFailure):
            self.controller.accept_initial_source()
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.validation_calls, 0)
        self.assertEqual(self.probe.cloud_calls, [])

    def test_same_size_wrong_content_never_evicts(self):
        content = bytearray(self.source.read_bytes())
        content[0] ^= 1
        self.source.write_bytes(content)
        with self.assertRaises(replay.CheckFailure):
            self.controller.accept_initial_source()
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_initial_validation_timeout_never_evicts(self):
        self.probe.timeout_validate = True
        with self.assertRaises(replay.ProbeTimeout):
            self.controller.accept_initial_source()
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_timeout_after_accepted_read_never_evicts(self):
        self.controller.accept_initial_source()
        self.probe.timeout_state = True
        with self.assertRaises(replay.ProbeTimeout):
            self.controller.request_eviction("active-eviction-request")
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_replaced_path_after_read_is_not_evicted_in_finally(self):
        self.controller.accept_initial_source()
        replacement = self.root / "replacement.txt"
        shutil.copyfile(self.original, replacement)
        os.replace(replacement, self.source)
        with self.assertRaises(replay.CheckFailure):
            self.controller.restore_source()
        self.assertEqual(self.probe.cloud_calls, [])

    def test_changed_bytes_with_restored_mtime_are_not_evicted(self):
        self.controller.accept_initial_source()
        previous = self.source.stat()
        with self.source.open("r+b") as handle:
            handle.write(b"X")
        os.utime(self.source, ns=(previous.st_atime_ns, previous.st_mtime_ns))
        with self.assertRaises(replay.CheckFailure):
            self.controller.restore_source()
        self.assertEqual(self.probe.cloud_calls, [])

    def test_expired_pause_guard_prevents_request_and_restoration(self):
        self.controller.accept_initial_source()
        class PausedWorker:
            def poll(self):
                return None

        self.controller.worker = PausedWorker()
        (self.controller.trial / "release").touch()
        with self.assertRaises(replay.CheckFailure):
            self.controller.request_eviction("active-eviction-request")
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_owned_worker_timeout_prevents_restoration(self):
        class BlockedWorker:
            pid = 12345  # Test object only; no OS process uses this value.
            killed = False

            def poll(self):
                return 0 if self.killed else None

            def wait(self, timeout=None):
                if not self.killed:
                    raise subprocess.TimeoutExpired("local mock worker", timeout)
                return 0

            def kill(self):
                self.killed = True

        self.controller.accept_initial_source()
        self.controller.worker = BlockedWorker()
        self.controller.stop_owned_processes()
        self.assertTrue(self.controller.worker.killed)
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_replaced_path_at_requesting_entry_point_is_not_evicted(self):
        self.controller.accept_initial_source()

        def replace_before_entry():
            replacement = self.root / "entry-replacement.txt"
            shutil.copyfile(self.original, replacement)
            os.replace(replacement, self.source)

        self.probe.before_eviction_entry = replace_before_entry
        with self.assertRaises(replay.CheckFailure):
            self.controller.restore_source()
        self.assertEqual(self.probe.cloud_calls, [])

    def test_active_request_does_not_reread_source_content(self):
        class PausedWorker:
            def poll(self):
                return None

        self.controller.accept_initial_source()
        self.controller.worker = PausedWorker()
        self.controller.request_eviction("active-eviction-request")
        self.assertEqual(self.probe.validation_calls, 1)
        self.assertEqual(self.probe.content_reads, 1)
        self.assertEqual(self.probe.cloud_calls, ["mock eviction"])

    def test_read_error_before_api_does_not_authorize_another_eviction(self):
        self.controller.accept_initial_source()
        self.probe.authorization_error = True
        with self.assertRaises(replay.CheckFailure):
            self.controller.restore_source()
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_metadata_error_after_read_prevents_cleanup_eviction(self):
        self.controller.accept_initial_source()
        self.probe.state_error = True
        with self.assertRaises(replay.CheckFailure):
            self.controller.restore_source()
        self.assertFalse(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, [])

    def test_positive_control_reaches_only_mock_eviction(self):
        self.controller.accept_initial_source()
        self.assertTrue(self.controller.restore_source())
        self.assertEqual(self.probe.cloud_calls, ["mock eviction"])
        self.assertEqual(self.probe.content_reads, 2)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: checks.py LOCAL_ORIGINAL LOCAL_ORACLE")
    ControllerChecks.original = pathlib.Path(sys.argv[1])
    ControllerChecks.oracle = pathlib.Path(sys.argv[2])
    unittest.main(argv=[sys.argv[0]])
