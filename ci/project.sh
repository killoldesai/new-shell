#!/bin/bash
# Makes NewShell.xcodeproj with a fixed XcodeGen. Homebrew takes minutes on Intel Macs.
set -euo pipefail
v=2.49.1 sum=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b dir="$RUNNER_TEMP/xg"
mkdir -p "$dir"
curl -fsSL --retry 3 -o "$dir/x.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/$v/xcodegen.zip"
echo "$sum  $dir/x.zip" | shasum -a 256 -c -
unzip -q "$dir/x.zip" -d "$dir"
"$dir/xcodegen/bin/xcodegen" generate
