# CleanMyMac Clone

A native SwiftUI macOS app that scans for junk files in the style of CleanMyMac, with a dark green gradient UI.

## What it scans

| Category | Locations |
|---|---|
| System Junk | `~/Library/Caches/*`, `/Library/Caches/*`, `~/Library/Logs/*`, `/Library/Logs/*`, `/private/tmp/*`, `/private/var/tmp/*`, `~/Library/Saved Application State/*`, `~/Library/Developer/CoreSimulator/Caches/*` |
| Trash Bins | `~/.Trash/`, `/Volumes/*/.Trashes` |
| Xcode Junk | `DerivedData`, `Archives`, `iOS/watchOS/tvOS DeviceSupport` |
| Mail Attachments | `~/Library/Mail/V*/*/Attachments` |
| Large & Old Files | Any file >100 MB under `$HOME` |

## Safety model

- Everything except Trash Bins is **moved to the Trash** (`FileManager.trashItem`) — fully reversible.
- Trash Bins category empties the *contents* of the trash directories (it never deletes the container).
- A confirmation dialog with a preview of the first 10 paths is shown before any deletion.
- The scanner uses `errorHandler` to skip permission-denied directories silently.
- The large-file scan caps at 250 000 enumerated entries and returns the top 100 by size.

## Build & run — no Xcode required

You only need the Xcode Command Line Tools (~700 MB):

```bash
xcode-select --install     # one-time, skip if already installed
cd ~/MAC/CleanMyMacClone
./build.sh
open CleanMyMacClone.app
```

`build.sh` compiles via `swift build -c release`, wraps the binary into a
proper `CleanMyMacClone.app` bundle with `Info.plist`, and ad-hoc codesigns it
so macOS will let you launch it. Drop the resulting `.app` into `/Applications`
if you want it permanent.

If macOS Gatekeeper grumbles the first time, right-click the app → **Open** →
**Open** in the dialog. Ad-hoc signatures aren't notarized.

## Project layout

```
CleanMyMacClone/
├── Package.swift                       # SwiftPM manifest
├── build.sh                            # builds CleanMyMacClone.app
├── CleanMyMacClone.entitlements        # applied during codesign
├── Sources/CleanMyMacClone/
│   ├── CleanMyMacCloneApp.swift        # @main entry point
│   ├── ContentView.swift               # Root layout (sidebar + main)
│   ├── ScannerViewModel.swift          # @MainActor view model
│   ├── FileScanner.swift               # actor — recursive sizing + scans
│   ├── Models/JunkCategory.swift
│   └── Views/
│       ├── SidebarView.swift
│       ├── HeaderView.swift
│       └── ScanResultCard.swift
```

## Optional: open in Xcode anyway

Because it's a SwiftPM package, you can just `open Package.swift` in Xcode and
hit ⌘R — no project conversion needed.

## Requirements

- macOS 13 Ventura or newer
- Swift 5.9+ (ships with Command Line Tools)

## Notes on the first run

- First scan can take 10–60 seconds because Xcode's `DerivedData` and `iOS DeviceSupport` are typically multiple GB.
- macOS may ask you to grant **Full Disk Access** if you want to clean `/Library/Caches` or `/Library/Logs`. Without it the scan will just skip those (no crash).
- The `Mail Attachments` scan returns nothing if Apple Mail has never indexed mail.
