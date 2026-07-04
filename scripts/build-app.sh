#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Eyeball.app"
BINARY="$ROOT/.build/release/Eyeball"

cd "$ROOT"
swift build -c release

# Generate the app icon if it is missing or the source changed.
if [ -f "$ROOT/icon/AppIcon.png" ]; then
    if [ ! -f "$ROOT/icon/AppIcon.icns" ] || [ "$ROOT/icon/AppIcon.png" -nt "$ROOT/icon/AppIcon.icns" ]; then
        "$ROOT/scripts/make-icon.sh"
    fi
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BINARY" "$APP/Contents/MacOS/Eyeball"
chmod +x "$APP/Contents/MacOS/Eyeball"

if [ -f "$ROOT/icon/AppIcon.icns" ]; then
    cp "$ROOT/icon/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Eyeball</string>
    <key>CFBundleIdentifier</key>
    <string>com.eyeball.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Eyeball</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

SIGNING_IDENTITY="${DEVELOPER_ID_SIGNING_IDENTITY:--}"

if [ "$SIGNING_IDENTITY" = "-" ]; then
    codesign --force --deep --sign - "$APP"
else
    echo "Developer ID signing will be completed by release-app.sh"
fi

echo "Built $APP"
