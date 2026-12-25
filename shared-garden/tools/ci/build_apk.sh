#!/usr/bin/env bash
# Builds an installable debug APK. Run from shared-garden/.
#   build_apk.sh ["Android" | "Android emulator"]
set -euo pipefail
PRESET=${1:-Android}
OUT=$([ "$PRESET" = Android ] && echo build/shared-garden.apk || echo build/shared-garden-emulator.apk)

# One debug key, kept in the CI cache, so a new build installs over the old one.
KEY=$HOME/.android-debug/debug.keystore
if [ ! -f "$KEY" ]; then
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -alias androiddebugkey -storepass android -keypass android \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=$KEY
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android

SDK=${ANDROID_HOME:?}
mkdir -p "$HOME/.config/godot"
for f in editor_settings-4.tres editor_settings-4.7.tres; do
  cat > "$HOME/.config/godot/$f" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "${JAVA_HOME:?}"
export/android/android_sdk_path = "$SDK"
SETTINGS
done

sed -i "s/^version\/code=.*/version\/code=${GITHUB_RUN_NUMBER:-1}/" export_presets.cfg
# The "your turn" notice is a little Java (notice/), so the APK is a Gradle build. The emulator
# build of a smoke test may also be pointed at a test server on the build machine.
CLEARTEXT=
if [ "$PRESET" != Android ] && [ -n "${SMOKE_SERVER:-}" ]; then
  sed -i "s|^const SERVER_URL := .*|const SERVER_URL := \"$SMOKE_SERVER\"|" online/config.gd
  CLEARTEXT=--cleartext
fi
python3 notice/prepare_android.py $CLEARTEXT
mkdir -p build
godot --headless --path . --import > /dev/null 2>&1 || true
godot --headless --path . --export-debug "$PRESET" "$OUT" 2>&1 | tee /tmp/export.log
test -s "$OUT" || { grep -E "ERROR|error" /tmp/export.log | head -20 | awk '{printf "%s%%0A", $0}' | sed 's/^/::error title=export::/'; exit 1; }

TOOLS=$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)
"$TOOLS/apksigner" verify "$OUT"
BADGING=$("$TOOLS/aapt2" dump badging "$OUT" | grep -E "^package|^sdkVersion|^targetSdkVersion|^native-code|uses-permission")
echo "$BADGING"
unzip -l "$OUT" | grep -qE "assets/text/en/common.json" || { echo "::error title=export::the text files are not in the APK"; exit 1; }
echo "::notice title=apk $PRESET::$(du -h "$OUT" | cut -f1) $(echo "$BADGING" | tr '\n' ' ')"
