#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="Roundtrip"
BUNDLE_ID="com.cadmus.roundtrip"
MIN_SYSTEM_VERSION="13.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"

export SWIFT_MODULECACHE_PATH="$ROOT_DIR/.build/module-cache"
export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/.build/module-cache"

# Swift 6.4's default builder records the deployment target as the linked SDK,
# which puts AppKit into compatibility mode. Keep the two versions independent.
BUILD_ARGS=(--build-system native --scratch-path "$ROOT_DIR/.build/app")
swift build "${BUILD_ARGS[@]}"
BUILD_BINARY="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/$APP_NAME"
SDK_MAJOR="$(xcrun --sdk macosx --show-sdk-version | cut -d. -f1)"
LINKED_MAJOR="$(xcrun vtool -show-build "$BUILD_BINARY" | awk '$1 == "sdk" {print int($2)}')"
if [[ "$LINKED_MAJOR" != "$SDK_MAJOR" ]]; then
    echo "Unexpected linked SDK $LINKED_MAJOR (expected $SDK_MAJOR). Keeping the existing app." >&2
    exit 1
fi

pkill -x "$APP_NAME" >/dev/null 2>&1 || true

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS" "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"

# Icon Composer requires full Xcode 26+. Keep the standalone Swift toolchain usable.
if [[ -x "$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" ]]; then
    xcrun actool "$ROOT_DIR/Assets/$APP_NAME.icon" \
        --compile "$APP_RESOURCES" --platform macosx \
        --minimum-deployment-target "$MIN_SYSTEM_VERSION" --app-icon "$APP_NAME" \
        --output-partial-info-plist "$ROOT_DIR/.build/icon-info.plist"
else
    cp "$ROOT_DIR/Assets/$APP_NAME.icns" "$APP_RESOURCES/"
fi

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIconFile</key>
  <string>$APP_NAME</string>
  <key>CFBundleIconName</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSUIElement</key>
  <true/>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSLocationUsageDescription</key>
  <string>Roundtrip uses your Wi-Fi network name to keep usage totals separate for each network.</string>
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>Roundtrip uses your Wi-Fi network name to keep usage totals separate for each network.</string>
</dict>
</plist>
PLIST

open_app() {
    /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
    run)
        open_app
        ;;
    --debug|debug)
        lldb -- "$APP_BINARY"
        ;;
    --logs|logs)
        open_app
        /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
        ;;
    --telemetry|telemetry)
        open_app
        /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
        ;;
    --verify|verify)
        open_app
        sleep 1
        pgrep -x "$APP_NAME" >/dev/null
        ;;
    *)
        echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
        exit 2
        ;;
esac
