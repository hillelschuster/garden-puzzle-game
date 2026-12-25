# Friend-match server

A Cloudflare Worker with one Durable Object per invite code. It checks every planting against
the game's rules and keeps no personal data: no names, accounts or request logs, only hashes of
a random key per gardener per match, the moves and who resigned. A match nobody touches for
60 days is deleted. (Cloudflare itself sees connecting IP addresses, as any host does.)

| Call | Body | Does |
| --- | --- | --- |
| `GET /v1/health` | | `{ok, rules}` |
| `POST /v1/matches` | `{rules, seat?}` | new code, you are the host |
| `POST /v1/matches/CODE/join` | `{rules}` | take the second place |
| `GET /v1/matches/CODE` | | the match as you see it |
| `POST /v1/matches/CODE/moves` | `{game, ply, move}` | one planting; a repeat is harmless |
| `POST /v1/matches/CODE/resign` | `{game}` | resign (before anyone joins: cancel) |
| `POST /v1/matches/CODE/rematch` | `{game}` | starts when both ask, sides swapped |

Calls other than health carry `Authorization: Bearer <32 hex characters>`, a key the app makes.
Only the two keys of a match can read or change it.

## Test

`node --test` checks the rules (the same 3,000 recorded games as the app's engine) and the API.
`ci_test.sh` also runs it in Cloudflare's local runtime and has two copies of the app play
through it; GitHub runs that on every push (from `tools/ci/test.sh`).

## Going live (not done yet)

Needs a free Cloudflare account, made by the owner of the project. Then one of these.

**In the browser, no computer setup.** In the Cloudflare dashboard: Workers & Pages, Create
application, Import a repository, connect GitHub and pick this repository. Keep the name
`shared-garden` (it must match `wrangler.toml`), set the root directory to `shared-garden/server`
and the production branch to `shared-garden` (once friend matches are merged there), then Save and
Deploy. Not tried yet.

**From a computer with Node 22 or newer**, in this folder:

```
npx wrangler@4.177.0 login     # opens the browser to sign in
npx wrangler@4.177.0 deploy    # prints the address
```

Either way the address looks like `https://shared-garden.<account>.workers.dev`. Put it in
`../online/config.gd` (`SERVER_URL`) and build the app again. Then check `<address>/v1/health`.

The free plan stops answering when its daily allowance is used up, rather than charging.

If the rules change, change `engine/`, `reference/` and `src/rules.js` together and raise
`RULES_VERSION` (server) and `OnlineClient.RULES` (app).
