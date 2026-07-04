#!/bin/bash
set -euo pipefail

# Generates AppIcon.icns from icon/AppIcon.png (expects a square source image).

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/icon/AppIcon.png"
ICONSET="$ROOT/icon/AppIcon.iconset"
ICNS="$ROOT/icon/AppIcon.icns"

if [ ! -f "$SRC" ]; then
    echo "error: source icon not found at $SRC" >&2
    exit 1
fi

rm -rf "$ICONSET"
mkdir -p "$ICONSET"

# size:filename pairs required for a macOS iconset
sizes=(
    "16:icon_16x16.png"
    "32:icon_16x16@2x.png"
    "32:icon_32x32.png"
    "64:icon_32x32@2x.png"
    "128:icon_128x128.png"
    "256:icon_128x128@2x.png"
    "256:icon_256x256.png"
    "512:icon_256x256@2x.png"
    "512:icon_512x512.png"
    "1024:icon_512x512@2x.png"
)

for entry in "${sizes[@]}"; do
    px="${entry%%:*}"
    name="${entry##*:}"
    sips -s format png -z "$px" "$px" "$SRC" --out "$ICONSET/$name" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$ICNS"
rm -rf "$ICONSET"

echo "Built $ICNS"
