#!/usr/bin/env bash
# The "your turn" notice end to end on the emulator: a match against a friend who is this
# script, the app closed to the home screen, the friend plants, the job runs, a notification
# appears. Run from shared-garden/ by tools/ci/smoke.sh with the app installed.
set -euo pipefail
ADB=$1
APP=app.sharedgarden.game
PORT=8787
S=http://127.0.0.1:$PORT
WORK=$(mktemp -d)

(cd server && exec setsid env CI=true WRANGLER_SEND_METRICS=false \
  npx --yes wrangler@4.177.0 dev --ip 127.0.0.1 --port $PORT --persist-to "$WORK/state") > "$WORK/server.log" 2>&1 &
SERVER=$!
finish() {
  code=$?
  kill -- -"$SERVER" 2> /dev/null || true
  if [ $code -ne 0 ]; then
    said=$( { "$ADB" logcat -d | grep -E "TurnCheck|JavaClass|SecurityException| E godot|AndroidRuntime" | grep -v -E "WindowManager|cached shader|shader_gles3" | head -20; "$ADB" shell run-as $APP ls files;
      tail -5 "$WORK/server.log"; } 2>&1 | head -40 | awk '{printf "%s%%0A", $0}' || true)
    echo "::error title=notice::stopped at ${STEP:-setup}%0A$said"
  fi
  exit $code
}
trap finish EXIT

STEP="starting the test server"
for _ in $(seq 90); do
  curl -fs $S/v1/health > /dev/null && break
  sleep 2
done

STEP="making a match"
friend=$(openssl rand -hex 16)
phone=$(openssl rand -hex 16)
code=$(curl -fs -X POST $S/v1/matches -H "authorization: Bearer $friend" -d '{"rules":1,"seat":0}' | jq -r .code)
rev=$(curl -fs -X POST $S/v1/matches/$code/join -H "authorization: Bearer $phone" -d '{"rules":1}' | jq -r .rev)
cat > "$WORK/save.cfg" <<SAVE
[online]

notify=true
matches={
"$code": {"key": "$phone", "view": {"code": "$code", "game": 0, "you": 1, "status": "playing", "moves": [], "resigned": -1, "you_rematch": false, "friend_rematch": false, "rev": $rev}, "seen_game": 0, "seen": 0, "recorded": -1, "outbox": [], "created": 0, "changed": 0}
}
SAVE

STEP="giving the app the match"
"$ADB" shell am force-stop $APP
"$ADB" shell "run-as $APP sh -c 'cat > files/save.cfg'" < "$WORK/save.cfg"
"$ADB" shell pm grant $APP android.permission.POST_NOTIFICATIONS
"$ADB" logcat -c
"$ADB" shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null
sleep 30

STEP="leaving the app, which should have written what to ask about"
"$ADB" shell input keyevent KEYCODE_HOME
sleep 10
# (Read whole before searching: with pipefail, grep -q closing a long pipe early counts as failure.)
told=$("$ADB" shell run-as $APP cat files/turn_notice.json)
grep -q "$code" <<< "$told"
STEP="checking that the app asked for the job"
jobs=$("$ADB" shell dumpsys jobscheduler)
grep -q "app.sharedgarden.turns.TurnCheck" <<< "$jobs"

STEP="the friend planting"
curl -fs -X POST $S/v1/matches/$code/moves -H "authorization: Bearer $friend" -d '{"game":0,"ply":0,"move":3}' > /dev/null

STEP="running the job and waiting for the notification"
"$ADB" shell cmd jobscheduler run -f $APP 4101
found=
for _ in $(seq 20); do
  shown=$("$ADB" shell dumpsys notification --noredact)
  grep -q "Your turn in match $code" <<< "$shown" && found=1 && break
  sleep 3
done
[ -n "$found" ]
"$ADB" shell cmd statusbar expand-notifications
sleep 5
"$ADB" exec-out screencap -p > build/notice.png
"$ADB" shell cmd statusbar collapse
echo "::notice title=notice::with the app closed, the friend planted and the phone showed \"Your turn in match $code\""
