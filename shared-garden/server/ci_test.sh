#!/usr/bin/env bash
# Friend matches, checked end to end: the server's tests, the same tests against Cloudflare's
# runtime running locally (nothing is deployed, no account), then two copies of the app
# playing each other through it. Run from shared-garden/ after Godot has imported the project.
set -euo pipefail
WRANGLER=wrangler@4.177.0
PORT=8787
export PARITY_FILE=${PARITY_FILE:-/tmp/fixtures.jsonl}
WORK=$(mktemp -d)
SERVER=

finish() {
  code=$?
  [ -z "$SERVER" ] || kill -- -"$SERVER" 2> /dev/null || true
  if [ $code -ne 0 ]; then
    # Shown on the commit's check run, so the failure can be read without the full log.
    echo "::error title=online::$(cat "$WORK"/*.log 2> /dev/null | grep -E -A3 'SCRIPT ERROR|Parse Error|^FAIL|^not ok|ERROR|error:' | head -30 |
      awk '{printf "%s%%0A", $0}')node $(node --version)"
  fi
  exit $code
}
trap finish EXIT

(cd server && node --test) 2>&1 | tee "$WORK/unit.log"

(cd server && exec setsid env CI=true WRANGLER_SEND_METRICS=false \
  npx --yes "$WRANGLER" dev --ip 127.0.0.1 --port $PORT --persist-to "$WORK/state") > "$WORK/server.log" 2>&1 &
SERVER=$!
for _ in $(seq 90); do
  curl -fs "http://127.0.0.1:$PORT/v1/health" > /dev/null && break
  sleep 2
done
curl -fs "http://127.0.0.1:$PORT/v1/health"; echo

(cd server && SERVER_URL=http://127.0.0.1:$PORT node --test test/api.test.js) 2>&1 | tee "$WORK/api.log"

mkdir -p "$WORK/exchange"
copy() {
  COPY=$1 EXCHANGE="$WORK/exchange" SHARED_GARDEN_SERVER=http://127.0.0.1:$PORT XDG_DATA_HOME="$WORK/$1" \
    timeout 180 godot --headless --path . res://tests/online/copy.tscn > "$WORK/$1.log" 2>&1
}
copy host & HOST=$!
copy guest & GUEST=$!
status=0
wait $HOST || status=1
wait $GUEST || status=1
cat "$WORK/host.log" "$WORK/guest.log"
grep -qE "SCRIPT ERROR|Parse Error" "$WORK/host.log" "$WORK/guest.log" && status=1
[ $status -eq 0 ] &&
  echo "::notice title=online::two copies finished two matches and a resignation. $(grep -h 'finished\|came back' "$WORK/host.log" "$WORK/guest.log" | tr '\n' ' ')"
exit $status
