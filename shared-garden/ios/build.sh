#!/usr/bin/env bash
# Makes the Xcode project for iPhone in build/ios/. Run from shared-garden/ on a Mac with Xcode.
#   ios/build.sh              for the simulator and CI checks
# Environment:
#   APPLE_TEAM_ID   the developer team, for a signed build (a placeholder otherwise)
#   BUILD_NUMBER    must grow with every upload to App Store Connect (default 1)
#   SHOTS=1         add the screen tour that CI takes pictures with (never in a release)
# It edits project.godot and export_presets.cfg in place, so use a throwaway checkout
# (CI), or undo with: git checkout project.godot export_presets.cfg
set -euo pipefail
VERSION=4.7.2
APP_VERSION=1.0
BASE=https://github.com/godotengine/godot/releases/download/$VERSION-stable
DIR=$HOME/godot
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$VERSION.stable"

fetch() { # file name: download it and check it against the release's checksums
  curl -fsSL --retry 3 -o "/tmp/$1" "$BASE/$1"
  [ -f /tmp/SHA512-SUMS.txt ] || curl -fsSL --retry 3 -o /tmp/SHA512-SUMS.txt "$BASE/SHA512-SUMS.txt"
  (cd /tmp && grep -F "  $1" SHA512-SUMS.txt | shasum -a 512 -c -)
}

if [ ! -x "$DIR/Godot.app/Contents/MacOS/Godot" ]; then
  fetch "Godot_v$VERSION-stable_macos.universal.zip"
  mkdir -p "$DIR"
  unzip -q -o "/tmp/Godot_v$VERSION-stable_macos.universal.zip" -d "$DIR"
fi
if [ ! -f "$TEMPLATES/ios.zip" ]; then
  fetch "Godot_v$VERSION-stable_export_templates.tpz"
  mkdir -p "$TEMPLATES"
  unzip -q -o -j "/tmp/Godot_v$VERSION-stable_export_templates.tpz" templates/ios.zip templates/version.txt -d "$TEMPLATES"
  rm "/tmp/Godot_v$VERSION-stable_export_templates.tpz"
fi
mkdir -p "$DIR/bin"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$DIR/Godot.app/Contents/MacOS/Godot" > "$DIR/bin/godot"
chmod +x "$DIR/bin/godot"
export PATH="$DIR/bin:$PATH"

# Settings only the iPhone build wants.
setting() { # section, key, value
  python3 - "$1" "$2" "$3" <<'PY'
import re, sys
section, key, value = sys.argv[1:]
text = open("project.godot").read()
if "[%s]" % section not in text:
    text += "\n[%s]\n\n" % section
text = re.sub(r"(?m)^%s=.*\n" % re.escape(key), "", text)
text = text.replace("[%s]\n" % section, "[%s]\n\n%s=%s" % (section, key, value), 1)
open("project.godot", "w").write(text)
PY
}
setting application config/version "\"$APP_VERSION\""
setting application boot_splash/show_image false
setting application boot_splash/bg_color "Color(0.949, 0.918, 0.843, 1)"
setting audio general/ios/session_category 0 # ambient: keeps the player's own music, obeys the silent switch

# The screen tour is an autoload that only wakes when the app is started with --shots.
rm -rf ios_shots
if [ "${SHOTS:-}" = 1 ]; then
  mkdir ios_shots && cp ios/shots.gd ios_shots/
  setting autoload IosShots '"*res://ios_shots/shots.gd"'
fi

if [ "${STRESS:-}" = 1 ]; then
  mkdir -p ios_shots && cp ios/stress.gd ios_shots/
  setting autoload IosStress '"*res://ios_shots/stress.gd"'
fi

ios/native/build.sh

# What the app collects, for Apple's privacy manifest (the same answers as ios/store/privacy-answers.md).
PRIVACY=$(python3 ios/privacy.py)

COUNT=$(grep -cE '^\[preset\.[0-9]+\]' export_presets.cfg)
FILTERS=$(awk '/^\[preset\.0\]/{on=1} /^\[preset\.0\.options\]/{on=0} on && /^(include|exclude)_filter=/' export_presets.cfg)
FILTERS="$FILTERS" PRIVACY="$PRIVACY" N="$COUNT" TEAM_ID="${APPLE_TEAM_ID:-0000000000}" \
BUILD="${BUILD_NUMBER:-1}" APP_VERSION="$APP_VERSION" python3 - <<'PY'
import os
text = open("ios/export_preset.cfg").read()
for mark, name in [("@N@", "N"), ("@FILTERS@", "FILTERS"), ("@PRIVACY@", "PRIVACY"),
                   ("@TEAM_ID@", "TEAM_ID"), ("@BUILD@", "BUILD"), ("@VERSION@", "APP_VERSION")]:
    text = text.replace(mark, os.environ[name])
open("export_presets.cfg", "a").write("\n" + text)
PY

godot --headless --path . --import > /tmp/import.log 2>&1 || true
mkdir -p ios_tmp && cp ios/make_images.gd ios_tmp/ # ios/ is hidden from Godot, so run a copy
godot --headless --path . --script res://ios_tmp/make_images.gd
rm -rf ios_tmp
godot --headless --path . --import >> /tmp/import.log 2>&1 || true
rm -rf build/ios && mkdir -p build/ios
godot --headless --path . --export-release iOS build/ios/SharedGarden.ipa 2>&1 | tee /tmp/export.log
test -d build/ios/SharedGarden.xcodeproj || {
  grep -E "ERROR|error|WARNING" /tmp/export.log | head -20 | awk '{printf "%s%%0A", $0}' | sed 's/^/::error title=ios export::/'; echo; exit 1; }

# Godot writes empty "why we need your camera" texts even when nothing uses the camera.
PLIST=build/ios/SharedGarden/SharedGarden-Info.plist
for key in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
  [ -n "$(/usr/libexec/PlistBuddy -c "Print :$key" "$PLIST" 2>/dev/null || true)" ] ||
    /usr/libexec/PlistBuddy -c "Delete :$key" "$PLIST" 2>/dev/null || true
  find build/ios -name InfoPlist.strings -exec sed -i '' "/^$key = \"\";/d" {} +
done
plutil -lint "$PLIST" build/ios/PrivacyInfo.xcprivacy
