# Friend-match server

A Cloudflare Worker with Durable Objects: one per invite code, one for accounts, one per internet
address for limits. It checks every planting against the game's rules. Playing by code needs no
account; the server then keeps only hashes of a random key per gardener per match, the moves and
who resigned. A code nobody joins is deleted after 14 days, a match nobody touches after 60.
(Cloudflare itself sees connecting IP addresses, as any host does.)

Signing in (Google or Apple) is optional and switched on by the owner: a gardener name, search,
invites, block, report and account deletion. See `src/directory.js`.

**Putting it live: [DEPLOY.md](DEPLOY.md).**

## Matches

| Call | Body | Does |
| --- | --- | --- |
| `GET /v1/health` | | `{ok, rules, sign_in, contact}` |
| `POST /v1/matches` | `{rules, seat?}` | new code, you are the host |
| `POST /v1/matches/CODE/join` | `{rules}` | take the second place |
| `GET /v1/matches/CODE` | | the match as you see it, and whose turn it is |
| `POST /v1/matches/CODE/moves` | `{game, ply, move}` | one planting; a repeat is harmless |
| `POST /v1/matches/CODE/resign` | `{game}` | resign (before anyone joins: cancel) |
| `POST /v1/matches/CODE/rematch` | `{game}` | starts when both ask, sides swapped |

Match calls carry `Authorization: Bearer <32 hex characters>`, a key the app makes. Only the two
keys of a match can read or change it. Account calls are listed at the top of `src/worker.js`.

## Limits

Per address and minute: 300 calls of any kind, 20 new codes, joins or sign-ins. Bodies are capped.
Searches, renames, invites and reports are limited per account. The free plan stops answering when
its daily allowance is used up, rather than charging.

## Test

`node --test` checks the rules (the same 3,000 recorded games as the app's engine), the API, the
limits and the accounts, with keys made on the spot standing in for Google and Apple.
`ci_test.sh` runs it again in Cloudflare's local runtime, has two copies of the app play, sign in
and invite each other through it, and does a dry run of the deploy. GitHub runs that on every push.

If the rules change, change `engine/`, `reference/` and `src/rules.js` together and raise
`RULES_VERSION` (server) and `OnlineClient.RULES` (app).
