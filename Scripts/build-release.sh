#!/bin/sh
# Universal release build + zip. The build is signed ad hoc ("Sign to Run Locally"). If
# MACCYPLUS_SIGN_IDENTITY names a keychain identity, the bundle is re-signed with it afterwards
# (the maintainer does this so macOS keeps the Accessibility grant across updates).
set -e
cd "$(dirname "$0")/.."
# Relay for Report a Bug + usage data: release builds only, never committed, so forks and source builds post nowhere.
case "${FEEDBACK_ENDPOINT:-}" in
  "" | https://*) ;;
  *) echo "FEEDBACK_ENDPOINT must start with https://" >&2; exit 1 ;;
esac
echo "FeedbackEndpoint: ${FEEDBACK_ENDPOINT:-none (reports open GitHub in the browser, no usage data)}"
xcodebuild build -project Maccy.xcodeproj -scheme Maccy -configuration Release \
  -derivedDataPath build ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO FEEDBACK_ENDPOINT="${FEEDBACK_ENDPOINT:-}" \
  ENABLE_CODE_COVERAGE=NO CLANG_COVERAGE_MAPPING=NO # coverage maps carry the build folder's paths
APP=build/Build/Products/Release/MaccyPlus.app
if [ -n "${MACCYPLUS_SIGN_IDENTITY:-}" ]; then
  ENT=$(mktemp)
  codesign -d --entitlements :- "$APP" > "$ENT" 2>/dev/null
  # Debug and local symbols carry the build folder's paths too. Breaks the signature, so only where one follows.
  strip -S -x "$APP/Contents/MacOS/MaccyPlus"
  # Inside-out: Sparkle's helpers, then the framework, then the app.
  for f in "$APP"/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices/*.xpc \
           "$APP"/Contents/Frameworks/Sparkle.framework/Versions/B/Updater.app \
           "$APP"/Contents/Frameworks/Sparkle.framework/Versions/B/Autoupdate \
           "$APP"/Contents/Frameworks/Sparkle.framework; do
    codesign --force --options runtime --preserve-metadata=identifier,entitlements,flags \
      -s "$MACCYPLUS_SIGN_IDENTITY" "$f"
  done
  codesign --force --options runtime --entitlements "$ENT" -s "$MACCYPLUS_SIGN_IDENTITY" "$APP"
  rm -f "$ENT"
  codesign --verify --deep --strict "$APP"
fi
rm -f build/MaccyPlus.zip
ditto -c -k --keepParent "$APP" build/MaccyPlus.zip
echo build/MaccyPlus.zip
VER=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
Scripts/appcast-notes.sh "$VER" > build/appcast-description.xml
echo "appcast description: build/appcast-description.xml"
# EdDSA signature + length for the appcast <enclosure> (needs the maintainer's Sparkle key in the keychain).
SIGN_UPDATE=build/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update
# Only the key whose public half the app ships (SUPublicEDKey); copies refuse any other.
if [ "$("${SIGN_UPDATE%/*}/generate_keys" -p 2>/dev/null)" = "$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$APP/Contents/Info.plist")" ]; then
  echo "appcast enclosure: $("$SIGN_UPDATE" build/MaccyPlus.zip)"
else
  echo "Sparkle signing key not in the keychain: sign build/MaccyPlus.zip before publishing the appcast"
fi
