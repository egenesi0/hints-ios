#!/usr/bin/env bash
# Generates App/Hints.xcodeproj on a macOS runner with XcodeGen's own release (Intel and Apple silicon).
# Not from Homebrew: it has no ready-made packages for Intel Macs any more and builds from source for minutes.
set -euo pipefail

version=2.49.1
sha256=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b

dir="$(mktemp -d)"
curl -fsSL --retry 5 --retry-all-errors -o "$dir/xcodegen.zip" \
  "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip"
echo "$sha256  $dir/xcodegen.zip" | shasum -a 256 -c -
unzip -q "$dir/xcodegen.zip" -d "$dir"

cd "$(dirname "$0")/../App"
"$dir/xcodegen/bin/xcodegen"
