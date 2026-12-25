#!/usr/bin/env bash
# Installs the emulator APK on an Android emulator, opens it and checks it keeps running.
set -euo pipefail
SDK=${ANDROID_HOME:?}
APP=app.sharedgarden.game
STEP=setup
# Say where it stopped, since only annotations can be read from a workspace.
trap 'code=$?; if [ $code -ne 0 ]; then echo "::error title=smoke::stopped at $STEP (exit $code)%0A$( { grep -iE "error|fatal|panic|kvm|warning" /tmp/emulator.log; tail -8 /tmp/emulator.log; } 2>/dev/null | head -30 | awk "{printf \"%s%%0A\", \$0}")"; fi' EXIT
IMAGE="system-images;android-34;default;x86_64"
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules > /dev/null
sudo udevadm control --reload-rules && sudo udevadm trigger --name-match=kvm
# No licence prompts are answered here: the runner image ships with what it accepted.
"$SDK/cmdline-tools/latest/bin/sdkmanager" "emulator" "platform-tools" "$IMAGE" < /dev/null > /dev/null
# avdmanager and the emulator must agree on where the virtual device lives.
export ANDROID_AVD_HOME=$HOME/.android/avd
mkdir -p "$ANDROID_AVD_HOME"
STEP="creating the virtual phone"
echo no | "$SDK/cmdline-tools/latest/bin/avdmanager" create avd -n smoke -k "$IMAGE" --force > /dev/null
STEP="starting the emulator"
"$SDK/emulator/emulator" -avd smoke -no-window -gpu swangle_indirect -no-audio -no-boot-anim -no-snapshot > /tmp/emulator.log 2>&1 &
ADB=$SDK/platform-tools/adb
timeout 300 "$ADB" wait-for-device
STEP="booting Android"
timeout 300 bash -c "until [ \"\$($ADB shell getprop sys.boot_completed | tr -d '\r')\" = 1 ]; do sleep 3; done"
STEP="installing and opening the app"
"$ADB" install build/shared-garden-emulator.apk
"$ADB" logcat -c
"$ADB" shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null
sleep 40
"$ADB" logcat -d > build/logcat.txt
"$ADB" exec-out screencap -p > build/smoke.png
PID=$("$ADB" shell pidof $APP | tr -d '\r' || true)
if [ -n "${SMOKE_SERVER:-}" ]; then
  STEP="the your-turn notice"
  bash notice/smoke_notice.sh "$ADB"
fi
"$ADB" emu kill > /dev/null 2>&1 || true
if [ -z "$PID" ] || grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" build/logcat.txt; then
  # Say which it was, with the lines that matter (the system's window chatter left out).
  { [ -n "$PID" ] || echo "the app was not running 40 s after opening"
    grep -E "SCRIPT ERROR|FATAL|Fatal signal| godot |AndroidRuntime|DEBUG +:|sharedgarden.*(died|crash|ANR)|lowmemorykiller" build/logcat.txt |
      cut -c1-220 | head -30; } | awk '{printf "%s%%0A", $0}' | sed 's/^/::error title=smoke::/'
  echo
  exit 1
fi
# Only annotations can be read from a workspace, so the engine's own lines go there.
lines=$(grep -E " godot *: " build/logcat.txt | sed -E 's/^.* godot *: //' | head -40 | awk '{printf "%s%%0A", $0}' || true)
echo "::notice title=smoke log::${lines:-no lines from the engine}"
if command -v identify > /dev/null && [ "$(identify -format %k build/smoke.png)" -le 1 ]; then
  echo "::error title=smoke::the screen is one flat colour 40 s after opening"
  exit 1
fi
echo "::notice title=smoke::installed on an Android 14 emulator, opened, still running after 40 s, no script errors"
