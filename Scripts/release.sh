#!/usr/bin/env bash
# Build an ad-hoc-signed Typa release (.app, clean .dmg, Sparkle .zip, and signed appcast).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUILD="$ROOT/build/release"
UPDATES="$ROOT/updates"
SITE_APPCAST="$ROOT/landing/public/appcast.xml"
FEED_URL="${TYPA_FEED_URL:-https://typa.dani.et/appcast.xml}"
mkdir -p "$BUILD" "$UPDATES" "$ROOT/landing/public"

VERSION="$(awk '/MARKETING_VERSION = / {gsub(/;/, "", $3); print $3; exit}' Typa.xcodeproj/project.pbxproj)"
BUILD_NUMBER="$(awk '/CURRENT_PROJECT_VERSION = / {gsub(/;/, "", $3); print $3; exit}' Typa.xcodeproj/project.pbxproj)"
ARCHIVE="$BUILD/Typa-$VERSION-$BUILD_NUMBER.xcarchive"
APP="$BUILD/Typa.app"
ZIP="$UPDATES/Typa-$VERSION-$BUILD_NUMBER.zip"
DMG="$BUILD/Typa-$VERSION.dmg"

echo "==> archive (ad-hoc signed, feed: $FEED_URL)"
rm -rf "$ARCHIVE"
xcodebuild archive \
  -project Typa.xcodeproj -scheme Typer -configuration Release \
  -archivePath "$ARCHIVE" \
  INFOPLIST_KEY_SUFeedURL="$FEED_URL" \
  ENABLE_HARDENED_RUNTIME=NO \
  DEVELOPMENT_TEAM="" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY=- \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES

rm -rf "$APP"
cp -R "$ARCHIVE/Products/Applications/Typa.app" "$APP"

if [[ ! -d "$APP/Contents/Frameworks/Sparkle.framework" ]]; then
  echo "ERROR: Sparkle.framework is missing from $APP/Contents/Frameworks/." >&2
  exit 1
fi

BAKED_FEED="$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$APP/Contents/Info.plist" 2>/dev/null || true)"
if [[ "$BAKED_FEED" != "$FEED_URL" ]]; then
  echo "ERROR: Info.plist SUFeedURL is '$BAKED_FEED', expected '$FEED_URL'." >&2
  exit 1
fi

echo "==> verify ad-hoc signature"
codesign --verify --deep --strict "$APP"

echo "==> build Sparkle zip (no __MACOSX)"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "==> build clean DMG (600x360, well-spaced left & right)"
DMG_STAGE="$BUILD/dmg-stage"
RW_DMG="$BUILD/Typa-$VERSION-rw.dmg"
rm -rf "$DMG_STAGE" "$RW_DMG" "$DMG"
mkdir -p "$DMG_STAGE"
cp -R "$APP" "$DMG_STAGE/Typa.app"
ln -s /Applications "$DMG_STAGE/Applications"

hdiutil create \
  -volname "Typa" \
  -srcfolder "$DMG_STAGE" \
  -ov -format UDRW \
  "$RW_DMG" >/dev/null

MOUNT_DIR="/Volumes/Typa"
if [[ -d "$MOUNT_DIR" ]]; then
  hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
fi

DEVICE="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" | awk '/\/Volumes\/Typa/ {print $1; exit}')"
sleep 1

if osascript <<'EOF' 2>/dev/null; then
tell application "Finder"
  tell disk "Typa"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {240, 180, 840, 540}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background color of viewOptions to {65535, 65535, 65535}
    set position of item "Typa.app" of container window to {175, 165}
    set position of item "Applications" of container window to {425, 165}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF
  echo "    Finder layout applied (600x360, icons at 175 / 425)"
else
  echo "    (headless environment: skipped Finder window layout)"
fi

sync
sleep 2
DETACHED=0
for _ in 1 2 3 4 5; do
  if hdiutil detach "$DEVICE" >/dev/null 2>&1; then
    DETACHED=1
    break
  fi
  sleep 2
done
if [[ "$DETACHED" -ne 1 ]]; then
  hdiutil detach "$DEVICE" -force >/dev/null
fi
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -rf "$DMG_STAGE" "$RW_DMG"

GEN="${SPARKLE_BIN:-}/generate_appcast"
if [[ ! -x "$GEN" ]]; then
  GEN="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/artifacts/sparkle/Sparkle/bin/generate_appcast' -type f -print -quit 2>/dev/null || true)"
fi

if [[ "${SKIP_APPCAST:-0}" == "1" ]]; then
  echo "==> skipped appcast generation (SKIP_APPCAST=1)"
elif [[ -x "$GEN" ]]; then
  KEY_ARGS=()
  if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
    KEY_ARGS=(--ed-key-file "$SPARKLE_KEY_FILE")
  fi
  cp "$SITE_APPCAST" "$UPDATES/appcast.xml" 2>/dev/null || true
  echo "==> generate signed appcast"
  if "$GEN" "$UPDATES" \
    --download-url-prefix "${TYPA_DOWNLOAD_PREFIX:-https://typa.dani.et/updates/}" \
    --link "https://typa.dani.et" \
    -o "$SITE_APPCAST" \
    ${KEY_ARGS[@]+"${KEY_ARGS[@]}"}; then
    echo "    signed appcast written to $SITE_APPCAST"
    cp "$SITE_APPCAST" "$UPDATES/appcast.xml"
  else
    echo "WARNING: generate_appcast failed (EdDSA private key missing)." >&2
  fi
else
  echo "WARNING: generate_appcast not found." >&2
fi

SITE_UPDATES="$ROOT/landing/public/updates"
rm -rf "$SITE_UPDATES"
mkdir -p "$SITE_UPDATES"
cp "$ZIP" "$SITE_UPDATES/"
for delta in "$UPDATES"/Typa"${BUILD_NUMBER}"-*.delta; do
  if [[ -f "$delta" ]]; then
    cp "$delta" "$SITE_UPDATES/"
  fi
done

echo
echo "Release artifacts:"
echo "  app:     $APP"
echo "  dmg:     $DMG"
echo "  zip:     $ZIP"
echo "  appcast: $SITE_APPCAST"
echo "  feed:    $FEED_URL"
