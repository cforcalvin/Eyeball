#!/bin/bash
set -euo pipefail

# Builds, Developer ID signs, notarizes, staples, and zips Eyeball.app for distribution.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Eyeball.app"
VERSION="1.0.0"
ZIP="$DIST/Eyeball-${VERSION}-macos.zip"
ENTITLEMENTS="$ROOT/Eyeball.entitlements"
NOTARY_PROFILE="${NOTARY_KEYCHAIN_PROFILE:-Eyeball-notary}"
TEAM_ID="${APPLE_TEAM_ID:-GSLU4J8LYR}"

SIGNING_IDENTITY="${DEVELOPER_ID_SIGNING_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ]; then
    SIGNING_IDENTITY="$(
        security find-identity -v -p codesigning \
            | awk -F'"' '/Developer ID Application/ { print $2; exit }'
    )"
fi

if [ -z "$SIGNING_IDENTITY" ]; then
    echo "error: no Developer ID Application certificate found in Keychain" >&2
    echo "Create one in Xcode → Settings → Accounts → Manage Certificates." >&2
    exit 1
fi

echo "Using signing identity: $SIGNING_IDENTITY"

cd "$ROOT"
DEVELOPER_ID_SIGNING_IDENTITY="$SIGNING_IDENTITY" "$ROOT/scripts/build-app.sh"

echo "Signing with hardened runtime..."
codesign --force --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGNING_IDENTITY" \
    "$APP/Contents/MacOS/Eyeball"

codesign --force --options runtime --timestamp \
    --sign "$SIGNING_IDENTITY" \
    "$APP"

codesign --verify --deep --strict --verbose=2 "$APP"
spctl --assess --type execute --verbose=4 "$APP" || true

echo "Creating archive for notarization..."
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

if [ "${SKIP_NOTARIZATION:-0}" = "1" ]; then
    echo "SKIP_NOTARIZATION=1 — skipping notarization."
    echo "Built signed app: $APP"
    echo "Archive: $ZIP"
    exit 0
fi

if ! xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1; then
    cat >&2 <<EOF
error: notarytool credentials not found for profile "$NOTARY_PROFILE".

Create an app-specific password at https://appleid.apple.com/account/manage
(Sign-In and Security → App-Specific Passwords), then run:

  xcrun notarytool store-credentials "$NOTARY_PROFILE" \\
    --apple-id "YOUR_APPLE_ID" \\
    --team-id "$TEAM_ID" \\
    --password "YOUR_APP_SPECIFIC_PASSWORD"

Then re-run: ./scripts/release-app.sh
EOF
    exit 1
fi

echo "Submitting to Apple notarization (this may take a few minutes)..."
xcrun notarytool submit "$ZIP" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait

echo "Stapling notarization ticket..."
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

echo "Creating final release archive..."
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "Release ready:"
echo "  App:  $APP"
echo "  Zip:  $ZIP"
