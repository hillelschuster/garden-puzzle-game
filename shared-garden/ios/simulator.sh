#!/usr/bin/env bash
# Builds the app for the iPhone simulator, opens it and takes pictures of the screens into
# build/ios-screens/<device>/. Run from shared-garden/ after SHOTS=1 ios/build.sh.
# The pictures are the sizes App Store Connect asks for.
set -euo pipefail
APP=app.sharedgarden.game
# One device per run: starting a second simulator on the same CI Mac can hang.
DEVICES=("${1:-iPhone 17 Pro}")
STEP=setup
trap 'code=$?; if [ $code -ne 0 ]; then echo "::error title=ios simulator::stopped at $STEP (exit $code)%0A$(grep -E "error:|Undefined|duplicate|ld:" /tmp/xcodebuild.log 2>/dev/null | head -15 | awk "{printf \"%s%%0A\", \$0}")"; fi' EXIT

STEP="building for the simulator"
# Godot's simulator library is x86_64 only, so this runs on an Intel Mac.
xcodebuild -project build/ios/SharedGarden.xcodeproj -scheme SharedGarden -configuration Release \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO -derivedDataPath build/dd build > /tmp/xcodebuild.log 2>&1 || { tail -60 /tmp/xcodebuild.log; false; }
BUILT=build/dd/Build/Products/Release-iphonesimulator/SharedGarden.app
test -d "$BUILT"

why_gone() { # device, folder: one line saying why the app is no longer running
  xcrun simctl spawn "$1" log show --last 30m --style compact \
    --predicate "eventMessage CONTAINS 'sharedgarden' OR process == 'SharedGarden'" > "$2/system.txt" 2>/dev/null || true
  cp "$HOME"/Library/Logs/DiagnosticReports/SharedGarden*.ips "$2/" 2>/dev/null || true
  python3 ios/crash.py > "$2/crash.txt" || true
  { cat "$2/crash.txt"; grep -iE "terminat|kill|exit|crash|jetsam|watchdog|fault|abort|memory" "$2/system.txt" | tail -8 | cut -c24-260; } |
    tr '\n' ';' | sed 's/%/%25/g'
}

for device in "${DEVICES[@]}"; do
  folder="build/ios-screens/$(echo "$device" | tr ' ' '-')"
  mkdir -p "$folder"
  echo "$(date -u +%T) starting $device"
  STEP="starting the $device simulator"
  xcrun simctl boot "$device"
  xcrun simctl bootstatus "$device" -b > /dev/null
  echo "$(date -u +%T) started, installing"
  STEP="installing on $device"
  xcrun simctl install "$device" "$BUILT"
  STEP="first start on $device"
  # No sound: on these slow Macs the simulator's audio service can take so long to answer that
  # iOS aborts the app ("RPC timeout. Apparently deadlocked"). Not something a phone does.
  xcrun simctl launch --stdout=/tmp/app.out --stderr=/tmp/app.err "$device" $APP --audio-driver Dummy
  sleep 30
  xcrun simctl io "$device" screenshot "$folder/first-start.png" > /dev/null
  # (Not piped straight into grep -q: with pipefail its early exit counts as a failure.)
  xcrun simctl spawn "$device" launchctl list > /tmp/processes
  if ! grep -q "$APP" /tmp/processes; then
    echo "::error title=ios simulator::the app stopped after starting:%0A$(cat /tmp/app.out /tmp/app.err 2>/dev/null | tail -12 | tr '\n' ' ')%0A$(why_gone "$device" "$folder")"
    false
  fi
  xcrun simctl terminate "$device" $APP
  STEP="the screen tour on $device"
  xcrun simctl launch --stdout="$PWD/$folder/log.txt" --stderr="$PWD/$folder/errors.txt" "$device" $APP --audio-driver Dummy --shots
  docs="$(xcrun simctl get_app_container "$device" $APP data)/Documents"
  last=""
  deadline=$((SECONDS + 1500))
  while [ $SECONDS -lt $deadline ]; do
    name=$(cat "$docs/shot" 2>/dev/null || true)
    if [ "$name" = done ]; then break; fi
    if [ -n "$name" ] && [ "$name" != "$last" ]; then
      sleep 0.5
      xcrun simctl io "$device" screenshot "$folder/$name.png" > /dev/null
      touch "$docs/ack_$name"
      last=$name
    fi
    sleep 0.3
    # A dead app writes nothing more: don't wait for it.
    xcrun simctl spawn "$device" launchctl list > /tmp/processes 2>/dev/null || true
    grep -q "$APP" /tmp/processes || { sleep 15; break; } # time for the crash report
  done
  if [ "$(cat "$docs/shot" 2>/dev/null)" != done ]; then
    xcrun simctl spawn "$device" launchctl list > /tmp/processes
    running=$(grep -q "$APP" /tmp/processes && echo "still running" || echo stopped)
    echo "::error title=ios simulator::the tour stopped after '$last', app $running:%0A$(cat "$folder/log.txt" "$folder/errors.txt" 2>/dev/null | tail -12 | tr '\n' ' ')%0A$(why_gone "$device" "$folder")"
    false
  fi
  if grep -hE "SCRIPT ERROR|Parse Error" "$folder/log.txt" "$folder/errors.txt"; then
    echo "::error title=ios simulator::script errors:%0A$(grep -hE -A2 'SCRIPT ERROR|Parse Error' "$folder/log.txt" "$folder/errors.txt" | head -20 | awk '{printf "%s%%0A", $0}')"; false
  fi
  engine=$(grep -hE "ERROR|WARNING|share sheet|OpenGL|Godot Engine" "$folder/log.txt" "$folder/errors.txt" | head -15 | awk '{printf "%s%%0A", $0}' || true)
  echo "::notice title=ios $device::$(ls "$folder"/*.png | xargs -n1 basename | tr '\n' ' ')%0A$engine"
  # App Store Connect refuses pictures with an alpha channel, which the simulator's PNGs have.
  for png in "$folder"/*.png; do
    sips -s format jpeg -s formatOptions 95 "$png" --out "${png%.png}.jpg" > /dev/null
    rm "$png"
  done
done
