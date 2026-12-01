#!/usr/bin/env python3
"""Compile the actual conversion/model sources with their locked dependencies.

Runs on macOS without Xcode Build, a simulator, or modifying the app's defaults.
Optional local checkouts must match Package.resolved exactly.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--opencc-path", type=Path)
parser.add_argument("--defaults-path", type=Path)
modes = parser.add_mutually_exclusive_group()
modes.add_argument("--benchmark", action="store_true", help="Compare conversion processing with the cc8c7e8 baseline")
modes.add_argument("--model-lifetime", action="store_true", help="Check real model release without any UI host")
modes.add_argument("--batch-benchmark", nargs=3, metavar=("INPUT", "OUTPUT", "REPORT"),
                   help="Run the Mac batch coordinator over INPUT/*.txt into OUTPUT and write REPORT JSON")
args = parser.parse_args()
pins = json.loads((root / "OpenCCman.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved").read_text())["pins"]
pins = {pin["identity"]: pin for pin in pins}
dependencies = []
for identity, local in [("swiftyopencc", args.opencc_path), ("swiftyuserdefaults", args.defaults_path)]:
    pin = pins[identity]
    if local:
        revision = subprocess.check_output(["git", "-C", str(local), "rev-parse", "HEAD"], text=True).strip()
        if revision != pin["state"]["revision"]:
            raise SystemExit(f"{identity}: local checkout does not match Package.resolved")
        dependencies.append(f'.package(name: {json.dumps(identity)}, path: {json.dumps(str(local.resolve()))})')
    else:
        dependencies.append(f'.package(url: {json.dumps(pin["location"])}, revision: {json.dumps(pin["state"]["revision"])})')

with tempfile.TemporaryDirectory(prefix="openccman-core-") as directory:
    package = Path(directory)
    sources = package / "Sources/CoreChecks"
    sources.mkdir(parents=True)
    for path in [
        root / "OpenCCman/Services/ChineseConversionService.swift",
        root / "OpenCCman/Services/TextFileService.swift",
        root / "OpenCCman/Services/StreamingTextFileService.swift",
        root / "OpenCCman/Services/FileConversionRecovery.swift",
        root / "OpenCCman/Services/StreamingConversionPump.swift",
        root / "OpenCCman/Services/FileConversionPolicy.swift",
        root / "OpenCCman/Services/MobileLargeFileService.swift",
        root / "OpenCCman/Services/MobileLargeFileCoordinator.swift",
        root / "OpenCCman/Services/MacLargeFileCoordinator.swift",
        root / "OpenCCman/Services/MacBatchConversionCoordinator.swift",
        root / "OpenCCman/Model/BatchConversionPlan.swift",
        root / "OpenCCman/Model/ConversionConfiguration.swift",
        root / "OpenCCman/Model/ConversionDiff.swift",
        root / "OpenCCman/Model/ConversionDiffSnapshot.swift",
        root / "OpenCCman/Model/ConvertedTextDocument.swift",
        root / "OpenCCman/Model/TestNumbersPerDayManager.swift",
        root / "OpenCCman/Model/WorkspaceEditorReadingState.swift",
        root / "OpenCCman/Model/WorkspaceEditorText.swift",
        root / "OpenCCman/Scene/HomeViewModel.swift",
        root / "OpenCCman/Model/ConversionHistory.swift",
        root / "OpenCCmanTextAction/TextActionModel.swift",
        root / "Tests/Regression/CoreSupport.swift",
        root / ("Tests/Benchmarks/ConversionBenchmark.swift" if args.benchmark else
                "Tests/Regression/ModelLifetimeChecks.swift" if args.model_lifetime else
                "Tests/Benchmarks/BatchConversionBenchmark.swift" if args.batch_benchmark else
                "Tests/Regression/CoreChecks.swift"),
    ]:
        shutil.copy2(path, sources / path.name)
    if not args.benchmark and not args.model_lifetime and not args.batch_benchmark:
        shutil.copy2(root / "OpenCCman/Services/ConvertTextIntent.swift", sources / "ConvertTextIntent.swift")
        shutil.copy2(root / "Tests/Regression/ShortcutsChecks.swift", sources / "ShortcutsChecks.swift")
        shutil.copy2(root / "Tests/Regression/ConversionHistoryChecks.swift", sources / "ConversionHistoryChecks.swift")
        shutil.copy2(root / "Tests/Regression/FileChecks.swift", sources / "FileChecks.swift")
        shutil.copy2(root / "Tests/Regression/ProviderChecks.swift", sources / "ProviderChecks.swift")
        shutil.copy2(root / "Tests/Regression/WindowNotificationChecks.swift", sources / "WindowNotificationChecks.swift")
        shutil.copy2(root / "Tests/Regression/StreamingFileChecks.swift", sources / "StreamingFileChecks.swift")
        shutil.copy2(root / "Tests/Regression/StreamingPumpChecks.swift", sources / "StreamingPumpChecks.swift")
        shutil.copy2(root / "Tests/Regression/MobileFileJobChecks.swift", sources / "MobileFileJobChecks.swift")
        shutil.copy2(root / "Tests/Regression/MobileCoordinatorChecks.swift", sources / "MobileCoordinatorChecks.swift")
        shutil.copy2(root / "Tests/Regression/LargeFileCoordinatorChecks.swift", sources / "LargeFileCoordinatorChecks.swift")
        shutil.copy2(root / "Tests/Regression/BatchCoordinatorChecks.swift", sources / "BatchCoordinatorChecks.swift")
        shutil.copy2(root / "Tests/Regression/TextActionChecks.swift", sources / "TextActionChecks.swift")
    (package / "Package.swift").write_text('''// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "OpenCCmanCoreChecks",
    platforms: [.macOS(.v12)],
    dependencies: [\n''' + ",\n".join(dependencies) + '''\n],
    targets: [.executableTarget(name: "CoreChecks", dependencies: [
        .product(name: "OpenCC", package: "swiftyopencc"),
        .product(name: "SwiftyUserDefaults", package: "swiftyuserdefaults")
    ])]
)
''')
    subprocess.run(["swift", "run", "-c", "release", "--package-path", str(package), "CoreChecks",
                    *(args.batch_benchmark or [])], check=True, timeout=3600 if args.batch_benchmark else 600)
