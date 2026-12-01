"""Run the custom term experiment with a local checkout of the pinned wrapper."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("wrapper", type=Path)
dependency = parser.parse_args().wrapper.resolve()
here = Path(__file__).resolve().parent
repo = here.parents[2]
lock = repo / "OpenCCman.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
pin = next(p["state"]["revision"] for p in json.loads(lock.read_text())["pins"] if p["identity"] == "swiftyopencc")
if subprocess.check_output(["git", "-C", dependency, "rev-parse", "HEAD"], text=True).strip() != pin:
    raise SystemExit("SwiftyOpenCC must match Package.resolved")
official = dependency / "Sources/OpenCC/Resources/Official"
with tempfile.TemporaryDirectory(prefix="openccman-terms-") as directory:
    root = Path(directory)
    source = root / "Sources/TermProbe"
    source.mkdir(parents=True)
    shutil.copy2(here / "main.swift", source)
    (root / "Package.swift").write_text(
        '// swift-tools-version: 5.9\nimport PackageDescription\n'
        'let package = Package(name: "TermProbe", platforms: [.macOS(.v12)], '
        f'dependencies: [.package(name: "Wrapper", path: {json.dumps(str(dependency), ensure_ascii=False)})], '
        'targets: [.executableTarget(name: "TermProbe", dependencies: [.product(name: "OpenCC", package: "Wrapper")])])\n'
    )
    for version, replacement in [("v1", "專案元件"), ("v2", "第二版元件")]:
        profile = root / version
        profile.mkdir()
        for file in official.glob("*.ocd2"):
            (profile / file.name).symlink_to(file)
        (profile / "terms.txt").write_text(
            f"硅二极管\t{replacement}\n磁盘\t磁碟\n鼠標\t鼠標\n"
            "台灣高速鐵路股份有限公司\t台灣高速鐵路股份有限公司\n慈禧太后\t慈禧太后\n"
        )
        config = json.loads((official / "s2twp.json").read_text())
        entry = {"type": "text", "file": "terms.txt"}
        config["segmentation"]["dict"]["dicts"].insert(0, entry)
        config["conversion_chain"][0]["dict"]["dicts"].insert(0, entry)
        (profile / "config.json").write_text(json.dumps(config))
    invalid = root / "invalid"
    invalid.mkdir()
    (invalid / "config.json").write_text("{")
    subprocess.run(["swift", "run", "-c", "release", "--package-path", root, "TermProbe", root], check=True)
