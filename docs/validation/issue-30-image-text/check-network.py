"""Compare the production Mac recognizer with and without process networking."""
import argparse
import errno
import hashlib
import json
import random
from pathlib import Path
import secrets
import socket
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path, help="New, empty evidence directory")
parser.add_argument("--seed", type=int, help="Replay the markers of a previous run")
args = parser.parse_args()
output = args.output.resolve()
seed = args.seed if args.seed is not None else secrets.randbits(64)
locales = ("zh-Hans", "zh-Hant", "en-US")
markers = random.Random(seed).sample(range(10000000, 100000000), len(locales))
output.mkdir(parents=True, exist_ok=True)
if any(output.iterdir()):
    parser.error("The output directory must be empty")

here = Path(__file__).resolve().parent
repo = here.parents[2]
assets = repo / "docs/release/store-assets-2.0-20260926/ios"
probe = output / "probe"
subprocess.run(["xcrun", "swiftc", "-O", repo / "OpenCCman/Services/ImageTextRecognizer.swift",
                here / "NetworkProbe.swift", "-o", probe], check=True)

def digest(data):
    return hashlib.sha256(data).hexdigest()

report = []
profile = "(version 1)(allow default)(deny network*)"
with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
    listener.bind(("127.0.0.1", 0))
    listener.listen(1)
    port = str(listener.getsockname()[1])
    for locale, number in zip(locales, markers):
        source = assets / locale / "01-workspace.png"
        image = output / (locale + ".png")
        marker = str(number)
        subprocess.run(["magick", source, "(", "-size", "1320x128", "xc:white",
                        "-font", "/System/Library/Fonts/Helvetica.ttc", "-pointsize", "68",
                        "-fill", "black", "-gravity", "center", "-annotate", "0",
                        "OCR TEST " + marker, ")", "-append", "-strip", "-define", "png:exclude-chunks=date,time", image], check=True)
        baseline = [probe, port, image]
        results = {}
        errors = {}
        for mode, cmd in (("denied", ["sandbox-exec", "-p", profile, *baseline]),
                          ("control", baseline)):
            run = subprocess.run(cmd, capture_output=True, timeout=90)
            (output / f"{locale}-{mode}.log").write_bytes(run.stderr)
            run.check_returncode()
            (output / f"{locale}-{mode}.txt").write_bytes(run.stdout)
            states = [int(line.split("=")[1]) for line in run.stderr.decode().splitlines()
                      if line.startswith("loopback_errno=")]
            expected = (errno.EPERM, errno.EACCES) if mode == "denied" else (0,)
            if len(states) != 1 or states[0] not in expected:
                raise ValueError(f"{locale} {mode}: loopback result {states}")
            if mode == "control":
                listener.settimeout(2)
                connection, _ = listener.accept()
                connection.close()
            compact = "".join(run.stdout.decode().split())
            if marker not in compact or "硅二极管" not in compact:
                raise ValueError(f"{locale} {mode}: missing new marker or source passage")
            results[mode] = run.stdout
            errors[mode] = states[0]
        if results["denied"] != results["control"]:
            raise ValueError(f"{locale}: UTF-8 results differ")
        report.append(dict(locale=locale, marker=marker, loopback_errno=errors,
                           input_sha256=digest(image.read_bytes()), bytes=len(results["denied"]),
                           text_sha256=digest(results["denied"])))
(output / "results.json").write_text(json.dumps({"seed": seed, "samples": report}, indent=2) + "\n")
print("PASS: all three new image markers and source passages recognized with network denied")
print("PASS: three full UTF-8 outputs match controls with confirmed loopback connections")
