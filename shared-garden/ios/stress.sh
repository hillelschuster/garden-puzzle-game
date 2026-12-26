#!/usr/bin/env bash
# Diagnosis only: starts the app over and over in one simulator and says what happened each time.
set -uo pipefail
APP=app.sharedgarden.game
device=$1
runs=${2:-14}
xcodebuild -project build/ios/SharedGarden.xcodeproj -scheme SharedGarden -configuration Release \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO -derivedDataPath build/dd build > /tmp/xcodebuild.log 2>&1 || { tail -40 /tmp/xcodebuild.log; exit 1; }
BUILT=build/dd/Build/Products/Release-iphonesimulator/SharedGarden.app
echo "$(date -u +%T) booting"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
echo "$(date -u +%T) booted"; sysctl -n hw.ncpu; uptime

system_log() {
  echo "----- system log -----"
  xcrun simctl spawn "$device" log show --last "$1" --style compact \
    --predicate "eventMessage CONTAINS[c] 'sharedgarden' OR process == 'SharedGarden'" 2>/dev/null |
    grep -iE "terminat|kill|exit|crash|jetsam|watchdog|fault|abort|memory|assert|transgress|8badf00d|launch|denied|deadline|timeout" |
    cut -c12-420 | tail -60
  echo "----- crash reports -----"
  ls "$HOME"/Library/Logs/DiagnosticReports/ 2>/dev/null
  python3 ios/crash.py
}

summary=""
died=0
for i in $(seq 1 "$runs"); do
  # Every third start is a first start after installing.
  if [ $((i % 3)) = 1 ]; then
    xcrun simctl uninstall "$device" $APP 2>/dev/null
    xcrun simctl install "$device" "$BUILT"
  fi
  docs="$(xcrun simctl get_app_container "$device" $APP data)/Documents"
  rm -f "$docs/boot.txt"
  start=$SECONDS
  pid=$(xcrun simctl launch --stdout=/tmp/app.out --stderr=/tmp/app.err "$device" $APP | awk '{print $NF}')
  launched=$((SECONDS - start))
  echo "== start $i $(date -u +%T): launch returned after ${launched}s, pid $pid, load $(sysctl -n vm.loadavg)"
  outcome=slow
  sampled=0
  while [ $((SECONDS - start)) -lt 300 ]; do
    if ! kill -0 "$pid" 2>/dev/null; then outcome=DIED; break; fi
    if grep -q " home$" "$docs/boot.txt" 2>/dev/null; then outcome=home; break; fi
    if [ "$sampled" = 0 ] && [ $i -le 2 ] && [ $((SECONDS - start)) -ge 10 ]; then
      sampled=1
      sample "$pid" 3 -file /tmp/sample.txt > /dev/null 2>&1
      echo "----- where the main thread is -----"; grep -A45 -m1 "Thread_" /tmp/sample.txt | cut -c1-200
    fi
    sleep 2
  done
  took=$((SECONDS - start))
  if [ $outcome = home ]; then
    sleep 20
    kill -0 "$pid" 2>/dev/null || outcome=DIED_AFTER_HOME
  fi
  echo "outcome: $outcome after ${took}s"
  cat "$docs/boot.txt" 2>/dev/null
  summary="$summary $i:$outcome/${took}s"
  if [ $outcome != home ]; then
    died=$((died + 1))
    echo "stderr:"; tail -20 /tmp/app.err; tail -10 /tmp/app.out
    system_log 6m
  elif [ $i = 1 ]; then
    system_log 3m
  fi
  xcrun simctl terminate "$device" $APP 2>/dev/null
done
echo "::notice title=stress $device::$died bad of $runs:$summary"
