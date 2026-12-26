#!/bin/bash
# Builds Flux.app with the selected signing identity.
#
#   ./Scripts/build_app.sh [debug|release]
#
# Output: build/Flux.app
set -euo pipefail

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="Flux"
BUNDLE_ID="com.flux.menubar"
OUT_DIR="$ROOT/build"
APP="$OUT_DIR/$APP_NAME.app"
CONTENTS="$APP/Contents"
VENDOR_MRA="$ROOT/Vendor/mediaremote-adapter"
MRA_BUILD_DIR="$OUT_DIR/mediaremote-adapter-build"

echo "▶ Compiling ($CONFIG)…"
swift build -c "$CONFIG" --product "$APP_NAME"
BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)"

echo "▶ Rendering app icon…"
ICONSET="$OUT_DIR/AppIcon.iconset"
swift "$ROOT/Scripts/generate_icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$OUT_DIR/AppIcon.icns"

# Builds the vendored MediaRemoteAdapter.framework from source (see
# Vendor/mediaremote-adapter/PROVENANCE.md) so Now Playing can read/control
# media on macOS 15.4+, where Apple blocks the private MediaRemote framework
# for ordinary app processes. This mirrors upstream's own build recipe
# (a plain out-of-tree CMake build). If `cmake` isn't installed, or the build
# fails for any reason, we skip it with a warning rather than failing the
# whole app build — NowPlayingService falls back to AppleScript at runtime
# when the framework/script aren't bundled, so this is a soft dependency.
MRA_FRAMEWORK=""
if command -v cmake >/dev/null 2>&1; then
  echo "▶ Building MediaRemoteAdapter.framework…"
  if cmake -S "$VENDOR_MRA" -B "$MRA_BUILD_DIR" -DCMAKE_BUILD_TYPE=Release \
        >"$MRA_BUILD_DIR.log" 2>&1 \
     && cmake --build "$MRA_BUILD_DIR" --target MediaRemoteAdapter --config Release \
        >>"$MRA_BUILD_DIR.log" 2>&1; then
    CANDIDATE="$MRA_BUILD_DIR/MediaRemoteAdapter.framework"
    if [ -d "$CANDIDATE" ]; then
      MRA_FRAMEWORK="$CANDIDATE"
    else
      echo "⚠ MediaRemoteAdapter.framework build reported success but the framework is missing — skipping Now Playing adapter"
    fi
  else
    echo "⚠ MediaRemoteAdapter.framework build failed — Now Playing will fall back to AppleScript only. See $MRA_BUILD_DIR.log"
  fi
else
  echo "⚠ cmake not found — skipping MediaRemoteAdapter.framework build (Now Playing will fall back to AppleScript only)"
fi

echo "▶ Assembling bundle…"
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$BIN_PATH/$APP_NAME" "$CONTENTS/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
cp "$VENDOR_MRA/LICENSE" "$CONTENTS/Resources/MediaRemoteAdapter-LICENSE.txt"
cp "$OUT_DIR/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
if [ -d "$ROOT/Resources/Wallpapers" ]; then
  cp -R "$ROOT/Resources/Wallpapers" "$CONTENTS/Resources/Wallpapers"
fi
printf 'APPL????' > "$CONTENTS/PkgInfo"

if [ -n "$MRA_FRAMEWORK" ]; then
  echo "▶ Bundling MediaRemoteAdapter…"
  mkdir -p "$CONTENTS/Frameworks"
  rm -rf "$CONTENTS/Frameworks/MediaRemoteAdapter.framework"
  cp -R "$MRA_FRAMEWORK" "$CONTENTS/Frameworks/MediaRemoteAdapter.framework"
  cp "$VENDOR_MRA/bin/mediaremote-adapter.pl" "$CONTENTS/Resources/mediaremote-adapter.pl"
fi

SIGNING_IDENTITY="${CODESIGN_IDENTITY:--}"
SIGNING_ARGS=(--force --sign "$SIGNING_IDENTITY")
if [ -n "${CODESIGN_KEYCHAIN:-}" ]; then
  SIGNING_ARGS+=(--keychain "$CODESIGN_KEYCHAIN")
fi
if [ "$SIGNING_IDENTITY" = "-" ]; then
  echo "▶ Ad-hoc signing…"
  # Ad-hoc signing permits local launch but does not keep TCC grants attached
  # to changed builds. Reuse a certificate identity to keep permissions
  # across updates.
else
  echo "▶ Signing with ${SIGNING_IDENTITY}…"
fi
#
# Signed inside-out and WITHOUT --deep: the framework is a nested bundle that
# must carry its own valid signature before the outer app is signed, or a
# plain --deep re-sign can silently paper over a broken nested signature.
# Signing the app on its own (no --deep) only touches the app's own
# executable/Info.plist and leaves the framework's signature exactly as it
# was, so if the framework failed to build (and isn't bundled) this step is
# unaffected either way.
if [ -d "$CONTENTS/Frameworks/MediaRemoteAdapter.framework" ]; then
  codesign "${SIGNING_ARGS[@]}" "$CONTENTS/Frameworks/MediaRemoteAdapter.framework"
  codesign --verify --strict --verbose=1 "$CONTENTS/Frameworks/MediaRemoteAdapter.framework"
fi
codesign "${SIGNING_ARGS[@]}" --identifier "$BUNDLE_ID" "$APP"
codesign --verify --strict --verbose=1 "$APP" 2>&1 | sed 's/^/  /'

echo "✓ Built $APP"
