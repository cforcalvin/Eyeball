# Eyeball v1 Validation Report

## Automated checks (passed)

| Check | Result |
|-------|--------|
| `swift build` | Pass |
| `swift test` | Pass (19 tests) |
| `./scripts/build-app.sh` | Pass — `dist/Eyeball.app` built and ad-hoc signed |

### Test coverage

- Byte formatting and percentages
- DiskNode sort, lookup, breadcrumbs, path removal / size recompute
- Sunburst layout angles, hit testing, **Other** bucket for deep trees
- FileScanner temp-directory scan (nested folders, file sizes)
- Package/bundle size calculator
- Volume discovery (Home, Downloads, volumes)

## Fixes applied during validation

1. **Bundle size accuracy** — `PackageSizeCalculator` walks package contents for accurate `.app`/bundle sizes
2. **File list double-click** — `Table` `primaryAction` opens directories (also Return key via ContentView)
3. **Keyboard shortcuts** — moved to window-level shortcuts in `ContentView` (Cmd+[, ], Up, R, Space, Return)
4. **Scan cancel race** — scan generation token ignores stale `.completed` events; rescan cancel restores prior view
5. **Rescan UX** — previous chart stays visible (dimmed) with progress bar at bottom during rescan
6. **Other bucket** — deep tree content collapsed into synthetic "Other" segments at max ring depth
7. **Tooltip %** — uses immediate parent size via `SunburstSegment.parentSize`
8. **Integration tests** — FileScanner and VolumeDiscovery automated tests added

## Manual QA checklist (recommended before GitHub publish)

Run `open dist/Eyeball.app` and verify:

### Scanning
- [ ] Volume picker shows Home, Desktop, Documents, Downloads, volumes
- [ ] Choose Folder works
- [ ] Downloads scan completes with progress
- [ ] Cancel mid-scan works; rescan cancel keeps prior results
- [ ] FDA banner appears when paths are skipped

### Sunburst and list
- [ ] Hover tooltip and segment highlight
- [ ] Click directory to drill; click file to select only
- [ ] Center hub goes up / opens picker at root
- [ ] List selection syncs with chart; double-click/Return opens folders

### Finder
- [ ] Reveal in Finder selects correct item
- [ ] Quick Look opens for files

## Remaining polish (optional)

- Add `docs/screenshot.png` for README
- Add app icon to `scripts/build-app.sh` Resources bundle
- Add SPDX headers to remaining source files if desired
