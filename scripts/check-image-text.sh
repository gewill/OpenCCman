#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
swiftc -O OpenCCman/Services/ImageTextRecognizer.swift Tests/Regression/ImageTextChecks.swift -o "$scratch/check"
"$scratch/check" docs/release/store-assets-2.0-20260926/ios/zh-Hans/01-workspace.png
