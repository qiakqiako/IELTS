#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
build_dir="$project_dir/build"
app="$build_dir/Writing Desk.app"
iconset="$build_dir/WritingDesk.iconset"
target_version=13.0
sdk="${WRITING_DESK_SDK:-}"
if [[ -z "$sdk" ]]; then
    sdk="$(xcrun --sdk macosx26.5 --show-sdk-path 2>/dev/null || xcrun --sdk macosx --show-sdk-path)"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$iconset"

if [[ ! -f "$build_dir/WritingDesk.icns" || "$project_dir/Packaging/Icon.swift" -nt "$build_dir/WritingDesk.icns" ]]; then
    xcrun swift -module-cache-path "$build_dir/cache" "$project_dir/Packaging/Icon.swift" "$build_dir/AppIcon.png"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$build_dir/AppIcon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
        double=$((size * 2))
        sips -z "$double" "$double" "$build_dir/AppIcon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
    python3 - "$iconset" "$build_dir/WritingDesk.icns" <<'PYTHON'
import struct
import sys
from pathlib import Path

iconset = Path(sys.argv[1])
types = [
    (b"icp4", "16x16"),
    (b"ic11", "16x16@2x"),
    (b"icp5", "32x32"),
    (b"ic12", "32x32@2x"),
    (b"ic07", "128x128"),
    (b"ic13", "128x128@2x"),
    (b"ic08", "256x256"),
    (b"ic14", "256x256@2x"),
    (b"ic09", "512x512"),
    (b"ic10", "512x512@2x"),
]
chunks = []
for icon_type, size in types:
    png = (iconset / f"icon_{size}.png").read_bytes()
    chunks.append(struct.pack(">4sI", icon_type, len(png) + 8) + png)
payload = b"".join(chunks)
Path(sys.argv[2]).write_bytes(struct.pack(">4sI", b"icns", len(payload) + 8) + payload)
PYTHON
fi
cp "$build_dir/WritingDesk.icns" "$app/Contents/Resources/WritingDesk.icns"
cp "$project_dir/Packaging/Info.plist" "$app/Contents/Info.plist"

compile_arch() {
    local arch="$1"
    local binary="$build_dir/WritingDesk-$arch"
    xcrun swiftc -O -swift-version 5 -target "$arch-apple-macosx$target_version" \
        -sdk "$sdk" -module-cache-path "$build_dir/cache-$arch" \
        "$project_dir"/Sources/*.swift -o "$binary"
}

if [[ "${1:-}" == "--native" ]]; then
    arch="$(uname -m)"
    compile_arch "$arch"
    cp "$build_dir/WritingDesk-$arch" "$app/Contents/MacOS/WritingDesk"
else
    compile_arch arm64
    compile_arch x86_64
    lipo -create "$build_dir/WritingDesk-arm64" "$build_dir/WritingDesk-x86_64" \
        -output "$app/Contents/MacOS/WritingDesk"
fi

codesign --force --sign - "$app"
codesign --verify --strict "$app"
plutil -lint "$app/Contents/Info.plist"
printf '%s\n' "$app"
