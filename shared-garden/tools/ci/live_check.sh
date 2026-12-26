#!/usr/bin/env bash
# Two copies of the app play each other through the live server (the address in
# online/config.gd): invite by code, two finished matches with a rematch, a planting made
# without a connection, and a resignation. Run from shared-garden/ after Godot has imported the
# project. Put [live] in a commit message to run it. Leaves only finished matches on the server,
# which delete themselves after 60 days.
set -euo pipefail
SERVER=$(sed -nE 's/^const SERVER_URL := "(.*)"/\1/p' online/config.gd)
[ -n "$SERVER" ] || { echo "::error title=live::no server address in online/config.gd"; exit 1; }
health=$(curl -fsS -m 20 "$SERVER/v1/health") || { echo "::error title=live::$SERVER/v1/health did not answer"; exit 1; }
echo "$health"
WORK=$(mktemp -d)
mkdir -p "$WORK/exchange"
copy() {
  LIVE=1 COPY=$1 EXCHANGE="$WORK/exchange" SHARED_GARDEN_SERVER="$SERVER" XDG_DATA_HOME="$WORK/$1" \
    timeout 480 godot --headless --path . res://tests/online/copy.tscn > "$WORK/$1.log" 2>&1
}
start=$(date +%s)
copy host & HOST=$!
copy guest & GUEST=$!
status=0
wait $HOST || status=1
wait $GUEST || status=1
cat "$WORK/host.log" "$WORK/guest.log"
grep -qE "SCRIPT ERROR|Parse Error|FAIL" "$WORK/host.log" "$WORK/guest.log" && status=1
grep -q "copy host: done" "$WORK/host.log" && grep -q "copy guest: done" "$WORK/guest.log" || status=1
if [ $status -ne 0 ]; then
  echo "::error title=live::$(grep -hE -A3 'SCRIPT ERROR|Parse Error|FAIL' "$WORK"/*.log | head -20 | awk '{printf "%s%%0A", $0}')"
  exit 1
fi
echo "::notice title=live::two copies played two matches, a rematch and a resignation on $SERVER in $(( $(date +%s) - start )) s. $(grep -h 'planted without\|came back' "$WORK/host.log" "$WORK/guest.log" | tr '\n' ' ')"
