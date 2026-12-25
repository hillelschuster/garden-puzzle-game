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

# A stand-in for Google and Apple: the server is given the public half of a key made here,
# which it only honours on this machine; the tests sign with the private half.
export AUTH_TEST_PRIVATE=$WORK/test-key.pem
jwks=$(node -e '
  const {generateKeyPairSync} = require("crypto"), fs = require("fs");
  const pair = generateKeyPairSync("rsa", {modulusLength: 2048});
  fs.writeFileSync(process.env.AUTH_TEST_PRIVATE, pair.privateKey.export({type: "pkcs8", format: "pem"}));
  console.log(JSON.stringify({keys: [{...pair.publicKey.export({format: "jwk"}), kid: "test", alg: "RS256"}]}));')

(cd server && exec setsid env CI=true WRANGLER_SEND_METRICS=false \
  npx --yes "$WRANGLER" dev --ip 127.0.0.1 --port $PORT --persist-to "$WORK/state" \
  --var OPEN_PER_MINUTE:300 ALL_PER_MINUTE:100000 GOOGLE_CLIENT_ID:test-google APPLE_CLIENT_ID:test-apple \
  CONTACT:help@example.org ADMIN_KEY:test-admin-key-0123456789 "AUTH_TEST_KEYS:$jwks") > "$WORK/server.log" 2>&1 &
SERVER=$!
for _ in $(seq 90); do
  curl -fs "http://127.0.0.1:$PORT/v1/health" > /dev/null && break
  sleep 2
done
curl -fs "http://127.0.0.1:$PORT/v1/health"; echo

(cd server && SERVER_URL=http://127.0.0.1:$PORT node --test test/api.test.js test/accounts.test.js) 2>&1 | tee "$WORK/api.log"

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

# The limit on new codes holds in the real runtime too (last, so it blocks nobody above).
refused=0
for _ in $(seq 400); do
  answer=$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:$PORT/v1/matches" \
    -H "authorization: Bearer $(openssl rand -hex 16)" -d '{"rules":1}')
  [ "$answer" = 429 ] && refused=1 && break
done
[ $refused = 1 ] || { echo "::error title=online::a flood of new codes was not refused"; status=1; }
# The deploy workflow's own tools, from the lock file, building the Worker without sending it.
cp -r server "$WORK/deploy"
(cd "$WORK/deploy" && npm ci --ignore-scripts --no-audit --no-fund &&
  CI=true WRANGLER_SEND_METRICS=false npx --no-install wrangler deploy --dry-run) > "$WORK/dry.log" 2>&1 ||
  { echo "::error title=online::the deploy dry run failed%0A$(tail -15 "$WORK/dry.log" | awk '{printf "%s%%0A", $0}')"; status=1; }

[ $status -eq 0 ] &&
  echo "::notice title=online::two copies finished two matches and a resignation. $(grep -h 'finished\|came back' "$WORK/host.log" "$WORK/guest.log" | tr '\n' ' ')"
exit $status
