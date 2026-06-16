#!/usr/bin/env bash
# Build CleanMyMacClone.app from the command line — no Xcode required.
# Requires only Xcode Command Line Tools (xcode-select --install).

set -euo pipefail

# APP_NAME = internal SPM target / binary name (must match Package.swift) — keep as-is.
# DISPLAY_NAME = user-facing macOS name: drives CFBundleName/DisplayName AND the .app filename.
APP_NAME="CleanMyMacClone"
DISPLAY_NAME="Mac CleanUP"
BUNDLE_ID="local.cleanmymacclone"
VERSION="1.0"

cd "$(dirname "$0")"

# ── prerequisites ────────────────────────────────────────────────────────────
if ! command -v swift >/dev/null 2>&1; then
    cat <<EOF
ERROR: swift compiler not found.

Install the Xcode Command Line Tools (about 700 MB, no full Xcode needed):

    xcode-select --install

Then re-run ./build.sh
EOF
    exit 1
fi

echo "→ Swift toolchain: $(swift --version | head -n1)"

# ── app icon (regenerate if missing) ─────────────────────────────────────────
if [[ ! -f AppIcon.icns ]]; then
    echo "→ Generating app icon…"
    swift tools/make-icon.swift
    iconutil -c icns AppIcon.iconset -o AppIcon.icns
fi

# ── compile ──────────────────────────────────────────────────────────────────
echo "→ Building release binary…"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
EXEC_SRC="$BIN_DIR/$APP_NAME"

if [[ ! -x "$EXEC_SRC" ]]; then
    echo "ERROR: expected binary not found at $EXEC_SRC"
    exit 1
fi

# ── assemble .app bundle ─────────────────────────────────────────────────────
# Bundle is named after DISPLAY_NAME (what Finder/Dock show); the executable
# inside Contents/MacOS keeps APP_NAME (matches CFBundleExecutable + the SPM binary).
APP="$DISPLAY_NAME.app"
echo "→ Wrapping into $APP …"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$EXEC_SRC" "$APP/Contents/MacOS/$APP_NAME"

if [[ -f AppIcon.icns ]]; then
    cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$DISPLAY_NAME</string>
    <key>CFBundleDisplayName</key><string>$DISPLAY_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIconName</key><string>AppIcon</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
</dict>
</plist>
EOF

cat > "$APP/Contents/PkgInfo" <<EOF
APPL????
EOF

# ── codesign ─────────────────────────────────────────────────────────────────
echo "→ Ad-hoc codesigning…"
ENTITLEMENTS="$PWD/CleanMyMacClone.entitlements"
if [[ -f "$ENTITLEMENTS" ]]; then
    codesign --force --deep --sign - --entitlements "$ENTITLEMENTS" "$APP" 2>/dev/null \
        || codesign --force --deep --sign - "$APP"
else
    codesign --force --deep --sign - "$APP"
fi

echo ""
echo "✓ Built: $PWD/$APP"
echo ""
echo "Run it:"
echo "    open \"$PWD/$APP\""
echo ""
echo "Install to /Applications:"
echo "    cp -R \"$PWD/$APP\" /Applications/"
