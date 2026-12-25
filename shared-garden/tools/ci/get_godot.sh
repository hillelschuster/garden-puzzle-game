#!/usr/bin/env bash
# Puts the Godot editor in ~/godot and, with "templates", the Android export templates.
set -euo pipefail
VERSION=4.7.2
BASE=https://github.com/godotengine/godot/releases/download/$VERSION-stable
DIR=$HOME/godot
TEMPLATES=$HOME/.local/share/godot/export_templates/$VERSION.stable
EDITOR_ZIP=Godot_v$VERSION-stable_linux.x86_64.zip
TEMPLATE_ZIP=Godot_v$VERSION-stable_export_templates.tpz

fetch() { # file name: download it and check it against the release's checksums
  curl -fsSL --retry 3 -o "/tmp/$1" "$BASE/$1"
  [ -f /tmp/SHA512-SUMS.txt ] || curl -fsSL --retry 3 -o /tmp/SHA512-SUMS.txt "$BASE/SHA512-SUMS.txt"
  (cd /tmp && grep -F "  $1" SHA512-SUMS.txt | sha512sum -c -)
}

if [ ! -x "$DIR/godot" ]; then
  fetch "$EDITOR_ZIP"
  mkdir -p "$DIR"
  unzip -q -o "/tmp/$EDITOR_ZIP" -d "$DIR"
  mv "$DIR/Godot_v$VERSION-stable_linux.x86_64" "$DIR/godot"
fi
if [ "${1:-}" = "templates" ] && [ ! -f "$TEMPLATES/android_source.zip" ]; then
  fetch "$TEMPLATE_ZIP"
  mkdir -p "$TEMPLATES"
  unzip -q -o -j "/tmp/$TEMPLATE_ZIP" templates/android_debug.apk templates/android_release.apk templates/android_source.zip templates/version.txt -d "$TEMPLATES"
  rm "/tmp/$TEMPLATE_ZIP"
fi
[ -z "${GITHUB_PATH:-}" ] || echo "$DIR" >> "$GITHUB_PATH"
