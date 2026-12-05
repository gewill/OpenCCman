"""Measure the production macOS recognizer on stitched screenshots and their original-size crops."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path, help="Directory for images, raw output and measurements")
output = parser.parse_args().output.resolve()
output.mkdir(parents=True, exist_ok=True)
if any(output.iterdir()):
    parser.error("Choose an empty output directory")

here = Path(__file__).resolve().parent
repo = here.parents[2]
pages = [repo / "docs/release/store-assets-2.0-20260926/ios" / locale / "01-workspace.png"
         for locale in ("zh-Hans", "zh-Hant", "en-US", "zh-Hans")]
probe = output / "probe"
subprocess.run(["xcrun", "swiftc", "-O", repo / "OpenCCman/Services/ImageTextRecognizer.swift",
                here / "ScreenshotSizeProbe.swift", "-o", probe], check=True)

for count in (2, 4):
    subprocess.run(["magick", *pages[:count], "-append", "+repage", "-strip",
                    output / f"long-{count}.png"], check=True)
for index, original in enumerate(pages):
    crop = output / f"crop-{index + 1}.png"
    subprocess.run(["magick", output / "long-4.png", "-crop", f"1320x2868+0+{2868 * index}",
                    "+repage", "-strip", crop], check=True)
    subprocess.run(["magick", "compare", "-metric", "AE", original, crop, "null:"],
                   check=True, capture_output=True)

order = ["crop-1", "long-2", "crop-2", "long-4", "crop-3", "crop-4"]
measurements = []
for run, samples in enumerate((order, reversed(order)), start=1):
    for sample in samples:
        observation = subprocess.run(["/usr/bin/time", "-l", probe, output / f"{sample}.png"],
                                     capture_output=True, check=True)
        (output / f"{run}-{sample}.txt").write_bytes(observation.stdout)
        (output / f"{run}-{sample}.time").write_bytes(observation.stderr)
        timing = observation.stderr.decode()
        # Rejoin wrapped lines. Keep all punctuation, whitespace and character variants.
        joined = observation.stdout.decode("utf-8").replace("\n", "")
        measurements.append({
            "run": run, "sample": sample,
            "simplified_exact": joined.count("鼠标里面的硅二极管坏了，导致光标分辨率降低。"),
            "traditional_exact": joined.count("鼠標裏面的硅二極管壞了，導致光標分辨率降低。"),
            "text_sha256": hashlib.sha256(observation.stdout).hexdigest(),
            "seconds": float(re.search(r"OCR_SECONDS ([0-9.]+)", timing)[1]),
            "peak_rss_bytes": int(re.search(r"(\d+)\s+maximum resident set size", timing)[1]),
        })

report = output / "measurements.json"
report.write_text(json.dumps(measurements, indent=2) + "\n")
print(f"Measured {len(measurements)} recognitions. Full output and timing logs are in {output}.")
