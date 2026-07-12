# Eyeball

A native macOS disk space visualizer with an interactive sunburst chart. See what's using space on your Mac, drill into folders, and open files in Finder or Quick Look.

Add a screenshot at `docs/screenshot.png` before publishing to GitHub.

## Features

- Scan home folders, Desktop, Documents, Downloads, and mounted volumes
- Interactive sunburst chart with hover tooltips and drill-down navigation
- Sorted file list with multi-select, size, and percentage of parent folder
- Selection total bar showing combined size of selected items
- Move selected files and folders to the Trash
- Breadcrumb navigation with back/forward history
- Reveal in Finder and Quick Look for selected items
- Graceful handling of permission-restricted paths with Full Disk Access guidance

## Requirements

- macOS 14 (Sonoma) or later
- Xcode 15+ or Swift 6.0+ toolchain

## Build and run

```bash
git clone https://github.com/cforcalvin/Eyeball.git
cd Eyeball
swift build
swift run Eyeball
```

Run the test suite:

```bash
swift test
```

Validation status: see [docs/VALIDATION.md](docs/VALIDATION.md) (19 automated tests passing).

### Local `.app` bundle

For daily use outside the terminal:

```bash
./scripts/build-app.sh
open dist/Eyeball.app
```

The script builds a release binary, wraps it in `Eyeball.app`, and ad-hoc signs it for local launch.

### Signed release (Developer ID + notarization)

For a distributable build that opens without Gatekeeper warnings:

1. Install a **Developer ID Application** certificate (Xcode → Settings → Accounts → Manage Certificates).
2. Store notarization credentials once:

```bash
xcrun notarytool store-credentials "Eyeball-notary" \
  --apple-id "YOUR_APPLE_ID" \
  --team-id "GSLU4J8LYR" \
  --password "YOUR_APP_SPECIFIC_PASSWORD"
```

Create the app-specific password at [appleid.apple.com](https://appleid.apple.com/account/manage) → Sign-In and Security → App-Specific Passwords.

3. Build, sign, notarize, and zip:

```bash
./scripts/release-app.sh
```

Output: `dist/Eyeball-1.1.0-macos.zip`

## Keyboard shortcuts

| Shortcut | Action |
|----------|--------|
| `Cmd+[` | Back |
| `Cmd+]` | Forward |
| `Cmd+Up` | Go to parent folder |
| `Cmd+R` | Rescan current location |
| `Space` | Quick Look selected item |
| `Return` | Open selected folder |
| `Cmd+Delete` | Move selection to Trash |

## Full Disk Access

Some protected system paths may be skipped during scans. Eyeball continues with accessible folders and shows a banner when items are skipped. To scan protected locations, grant **Full Disk Access** in System Settings → Privacy & Security → Full Disk Access.

## Architecture

- **EyeballCore** — filesystem scanning, tree model, sunburst layout math
- **Eyeball** — SwiftUI app shell, views, Finder/Quick Look integration

## License

MIT — see [LICENSE](LICENSE).
