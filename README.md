# Mac CleanUP

A native SwiftUI macOS disk cleaner in the style of CleanMyMac — but **safety-first**.
It deeply scans for reclaimable space and never deletes anything important without you
choosing it. Dark gradient UI, a MacBook hero visual, and a transparent "see exactly
what will be removed" workflow.

## What it scans

| Category | Safety | Locations |
|---|---|---|
| System Junk | Safe | `/Library/Caches/*`, `/Library/Logs/*`, `/private/tmp/*`, `/private/var/tmp/*` |
| User Cache | Safe | `~/Library/Caches/*`, `~/Library/Logs/*`, Saved Application State, HTTPStorages, CrashReporter, DiagnosticReports |
| Browser Caches | Safe | **Cache only** for Safari, Chrome, Brave, Edge, Firefox — never cookies, logins, history or bookmarks |
| Developer Caches | Safe | npm, yarn, pnpm, bun, uv, pip, cargo, Gradle, Maven, Go, CocoaPods, Homebrew, … |
| Xcode Junk | Safe | DerivedData, Archives, iOS/watchOS/tvOS DeviceSupport |
| Trash Bins | Safe | `~/.Trash/`, `/Volumes/*/.Trashes` (emptied permanently) |
| Simulator Runtimes | Review | Deletable iOS/watchOS/tvOS/visionOS runtimes via `simctl` |
| Large & Old Files | Review | Files >100 MB under `$HOME`, with last-opened date + possible-duplicate tagging |
| Installers & Archives | Review | `.dmg / .pkg / .zip / .rar / …` in Downloads & Desktop |
| iOS Backups | Review | `~/Library/Application Support/MobileSync/Backup/*` |
| node_modules | Review | Project dependency folders (sibling `package.json` required) |
| Largest Folders | Review | Biggest folders inside your home directory |
| Applications | Review | Every app with size + last-opened date, full **uninstaller with leftovers** |
| Unused Apps | Review | Apps not opened in 90+ days |
| Cloud Storage | Review | Large local files in iCloud Drive / CloudStorage |
| Launch Agents | Review | User/system launch agents & daemons |
| Login Items | Read-only | Apps that launch on login (managed via System Settings) |

## Safety model

The whole app routes through one module, `Core/SafetyRules.swift`:

- **Never-delete (hard-blocked):** Keychains, Mail, Messages, the Photos library,
  browser logins/cookies/bookmarks, system folders and the app's own bundle. These
  never appear in results, and the `Cleaner` refuses them even if one slipped through
  — defence-in-depth, with unit tests.
- **Protected user data (review-only):** Desktop, Documents, Pictures, Music, Movies
  and connected cloud drives (iCloud, Dropbox, Google Drive, OneDrive). Shown but
  never auto-selected; removed only when you tick an individual file.
- **Reversible by default:** everything moves to the Trash (`FileManager.trashItem`).
  Only the Trash Bins category empties permanently.
- **Dry-run first:** scanning never deletes. Cleaning always shows a confirmation with
  the exact size and item count, and a **before/after storage** summary afterwards.
- **Safe-to-clean / Review-first** labels on every category; only safe caches/logs are
  pre-selected.
- Path matching is component-wise after symlink resolution (so `Documents-old` is never
  mistaken for `Documents`), symlinks are never followed, and permission-denied paths
  are skipped and reported.

## App Uninstaller

Pick an app → see every related file grouped by type (Application, Cache, Preferences,
Support Files, Logs, Containers, Saved State, Launch Agents) with a total removable
size → confirm → everything moves to the Trash together. Leftover matching is precise
(bundle-id based) so it never sweeps up a neighbour's files.

## Permissions

Full Disk Access is **optional**. Without it the app still scans everything it can
reach and tells you what it had to skip. The onboarding screen and an in-app banner
explain how to grant it (System Settings → Privacy & Security → Full Disk Access).

## Build & run — no Xcode required

You only need the Xcode Command Line Tools (~700 MB):

```bash
xcode-select --install     # one-time, skip if already installed
cd ~/MAC/CleanMyMacClone
./build.sh
open "Mac CleanUP.app"
```

`build.sh` compiles via `swift build -c release`, wraps the binary into a proper
`Mac CleanUP.app` bundle with `Info.plist`, and ad-hoc codesigns it. Drop the `.app`
into `/Applications` to keep it. If Gatekeeper grumbles on first launch, right-click
the app → **Open** → **Open**.

## Tests

```bash
swift test
```

34 tests cover the safety rules (protected/never-delete classification, component-wise
path containment), the glob matcher, file-type/duplicate analysis, uninstaller
name-matching, and an end-to-end check that the scanner never returns a credential file.

## Project layout

```
CleanMyMacClone/
├── Package.swift                       # SwiftPM (executable + test target)
├── build.sh                            # builds "Mac CleanUP.app"
├── CleanMyMacClone.entitlements        # applied during codesign (sandbox off)
├── Sources/CleanMyMacClone/
│   ├── CleanMyMacCloneApp.swift        # @main entry point
│   ├── ContentView.swift               # Root layout + sheets (onboarding / summary)
│   ├── ScannerViewModel.swift          # @MainActor view model
│   ├── Core/
│   │   ├── SafetyRules.swift           # the safety centerpiece (protected paths, levels)
│   │   ├── FileScanner.swift           # actor — discovery + recursive sizing
│   │   ├── Cleaner.swift               # actor — the only thing that deletes
│   │   ├── AppUninstaller.swift        # leftover discovery grouped by type
│   │   ├── FileAnalyzer.swift          # file-type / last-used / duplicate helpers
│   │   ├── GlobMatcher.swift           # testable shell-glob resolver
│   │   └── PermissionsHelper.swift     # Full Disk Access detection
│   ├── Models/{JunkCategory,AppSection}.swift
│   └── Views/
│       ├── SidebarView, SectionHeroView, MacBookHeroView
│       ├── ScanResultsView, ScanResultCard, SharedComponents
│       ├── AppUninstallSheet, CleanSummaryView, OnboardingView
│       └── ToolsView, ActivityView
└── Tests/CleanMyMacCloneTests/         # XCTest suites
```

## Requirements

- macOS 13 Ventura or newer
- Swift 5.9+ (ships with Command Line Tools)

## Notes on the first run

- First Smart Scan can take 10–60 seconds because Xcode's `DerivedData`/`DeviceSupport`
  and dev caches are often multiple GB. Scanning is async and never freezes the UI.
- macOS may ask for **Full Disk Access** to reach `/Library/Caches` etc. Without it the
  scan just skips those (no crash) and the summary reports the skip.
