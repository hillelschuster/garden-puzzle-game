// The HTTP surface. With SERVER_URL set it runs against a running server (CI starts the real
// Cloudflare runtime locally); otherwise against the Worker with an in-memory store.
import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "../src/worker.js";
import { memoryEnv } from "./memory.js";
import { ALPHABET, newCode } from "../src/code.js";
import * as rules from "../src/rules.js";

const env = memoryEnv();
const base = process.env.SERVER_URL ?? "http://local";

// Each test is its own internet address, so one test's calls don't count against the next.
let address = 0;
const nextAddress = () => `10.0.${(address >> 8) & 255}.${address++ & 255}`;

async function call(method, path, key, body, ip = "10.9.9.9") {
  const headers = { ...(key ? { authorization: `Bearer ${key}` } : {}), ...(process.env.SERVER_URL ? {} : { "cf-connecting-ip": ip }) };
  const request = new Request(base + path, {
    method,
    headers,
    body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
  });
  const answer = await (process.env.SERVER_URL ? fetch(request) : worker.fetch(request, env));
  return { status: answer.status, data: await answer.json() };
}

const newKey = () => [...crypto.getRandomValues(new Uint8Array(16))].map((b) => b.toString(16).padStart(2, "0")).join("");

async function pair(seat = 0) {
  const host = newKey(), guest = newKey();
  const ip = nextAddress();
  const made = await call("POST", "/v1/matches", host, { rules: 1, seat }, ip);
  assert.equal(made.status, 201);
  const code = made.data.code;
  const joined = await call("POST", `/v1/matches/${code}/join`, guest, { rules: 1 }, ip);
  assert.equal(joined.status, 200);
  return { host, guest, code, url: `/v1/matches/${code}`, keys: [seat ? guest : host, seat ? host : guest] };
}

async function playOut({ keys, url }, game, pick = (legal) => legal[Math.floor(legal.length / 2)]) {
  let view = (await call("GET", url, keys[0])).data;
  while (view.status === "playing") {
    const state = rules.newGame();
    for (const m of view.moves) rules.apply(state, m);
    const answer = await call("POST", `${url}/moves`, keys[rules.toMove(state)],
      { game, ply: view.moves.length, move: pick(rules.legalMoves(state)) });
    assert.equal(answer.status, 200, JSON.stringify(answer.data));
    view = answer.data;
  }
  return view;
}

test("codes are easy to read out", () => {
  for (let i = 0; i < 200; i++) assert.match(newCode(), new RegExp(`^[${ALPHABET}]{6}$`));
});

test("health", async () => {
  const { data } = await call("GET", "/v1/health");
  assert.deepEqual([data.ok, data.rules], [true, 1]);
});

test("invite, join, play a whole match, rematch with sides swapped", async () => {
  const match = await pair(0);
  const view = await playOut(match, 0);
  assert.equal(view.status, "over");
  assert.equal(view.moves.length, 24);

  const first = await call("POST", `${match.url}/rematch`, match.host, { game: 0 });
  assert.deepEqual([first.data.game, first.data.rematch.you], [0, true]);
  const seen = await call("GET", match.url, match.guest);
  assert.deepEqual(seen.data.rematch, { you: false, friend: true });
  const second = await call("POST", `${match.url}/rematch`, match.guest, { game: 0 });
  assert.deepEqual([second.data.game, second.data.status, second.data.moves.length], [1, "playing", 0]);
  assert.equal(second.data.you, 0, "the friend plants first now");
  assert.equal((await call("GET", match.url, match.host)).data.you, 1);
  // Asked again after it started (a lost answer): nothing changes.
  assert.equal((await call("POST", `${match.url}/rematch`, match.host, { game: 0 })).data.game, 1);
  const again = await playOut({ url: match.url, keys: [match.guest, match.host] }, 1);
  assert.equal(again.status, "over");
});

test("wrong moves are refused and a repeat is harmless", async () => {
  const { keys, url } = await pair(1);
  const move = (player, body) => call("POST", `${url}/moves`, keys[player], body);
  assert.equal((await move(1, { game: 0, ply: 0, move: 0 })).data.error, "not_your_turn");
  assert.equal((await move(0, { game: 0, ply: 0, move: 18 })).data.error, "illegal_move"); // pond
  assert.equal((await move(0, { game: 0, ply: 0, move: -1 })).data.error, "illegal_move");
  assert.equal((await move(0, { game: 0, ply: 0, move: 999 })).data.error, "illegal_move");
  assert.equal((await move(0, { game: 0, ply: 0, move: "3" })).data.error, "bad_request");
  assert.equal((await move(0, { game: 1, ply: 0, move: 3 })).data.error, "old_game");
  assert.equal((await move(0, { game: 0, ply: 1, move: 3 })).data.error, "out_of_step");
  assert.equal((await move(0, { game: 0, ply: 0, move: 3 })).status, 200);
  const repeat = await move(0, { game: 0, ply: 0, move: 3 });
  assert.deepEqual([repeat.status, repeat.data.moves], [200, [3]]);
  assert.equal((await move(0, { game: 0, ply: 0, move: 4 })).data.error, "out_of_step");
  assert.equal((await move(1, { game: 0, ply: 1, move: 3 })).data.error, "illegal_move"); // taken
});

test("resign ends the match", async () => {
  const match = await pair(0);
  const gone = await call("POST", `${match.url}/resign`, match.guest, { game: 0 });
  assert.deepEqual([gone.data.status, gone.data.resigned], ["over", 1]);
  const late = await call("POST", `${match.url}/moves`, match.host, { game: 0, ply: 0, move: 3 });
  assert.equal(late.data.error, "match_over");
});

test("cancel before anyone joins", async () => {
  const host = newKey();
  const { code } = (await call("POST", "/v1/matches", host, { rules: 1 })).data;
  assert.equal((await call("POST", `/v1/matches/${code}/resign`, host, { game: 0 })).data.status, "cancelled");
  assert.equal((await call("POST", `/v1/matches/${code}/join`, newKey(), { rules: 1 })).status, 404);
});

test("only the two keys get in", async () => {
  const match = await pair(0);
  assert.equal((await call("GET", match.url, newKey())).status, 403);
  assert.equal((await call("GET", match.url)).status, 401);
  assert.equal((await call("POST", `${match.url}/join`, newKey(), { rules: 1 })).data.error, "match_full");
  assert.equal((await call("POST", `${match.url}/join`, match.guest, { rules: 1 })).status, 200, "joining twice");
  assert.equal((await call("POST", `${match.url}/join`, match.host, { rules: 1 })).data.error, "own_match");
  assert.equal((await call("GET", `/v1/matches/${match.code.toLowerCase()}`, match.host)).status, 200, "small letters");
});

test("bad requests", async () => {
  const key = newKey();
  assert.equal((await call("POST", "/v1/matches", key, { rules: 99 })).status, 426);
  assert.equal((await call("POST", "/v1/matches", key, "not json")).status, 400);
  assert.equal((await call("POST", "/v1/matches", key, { rules: 1, pad: "x".repeat(400) })).status, 413);
  assert.equal((await call("GET", "/v1/matches/ABCDEF", key)).status, 404);
  assert.equal((await call("GET", "/v1/matches/no", key)).status, 404);
  assert.equal((await call("GET", "/elsewhere", key)).status, 404);
});

test("the answer says whose turn it is", async () => {
  const match = await pair(0);
  const before = (await call("GET", match.url, match.host)).data;
  assert.equal(before.turn, 0);
  const after = await call("POST", `${match.url}/moves`, match.keys[0], { game: 0, ply: 0, move: 3 });
  assert.equal(after.data.turn, 1);
  const gone = await call("POST", `${match.url}/resign`, match.guest, { game: 0 });
  assert.equal(gone.data.turn, -1);
});

// The limits are tried with the in-memory store; ci_test.sh also floods the real runtime.
const memory = { skip: Boolean(process.env.SERVER_URL) };

test("one address can't open codes without end", memory, async () => {
  const ip = "192.0.2.7";
  for (let i = 0; i < 20; i++) assert.equal((await call("POST", "/v1/matches", newKey(), { rules: 1 }, ip)).status, 201);
  const flood = await call("POST", "/v1/matches", newKey(), { rules: 1 }, ip);
  assert.deepEqual([flood.status, flood.data.error], [429, "slow_down"]);
  assert.equal((await call("POST", "/v1/matches/ABCDEF/join", newKey(), { rules: 1 }, ip)).status, 429, "joins count too");
  assert.equal((await call("POST", "/v1/matches", newKey(), { rules: 1 }, "192.0.2.8")).status, 201, "others go on");
});

test("a home IPv6 line counts as one address", memory, async () => {
  for (let i = 0; i < 20; i++) {
    assert.equal((await call("POST", "/v1/matches", newKey(), { rules: 1 }, `2001:db8:1:2::${i + 1}`)).status, 201);
  }
  assert.equal((await call("POST", "/v1/matches", newKey(), { rules: 1 }, "2001:0db8:0001:0002:ffff::1")).status, 429);
  assert.equal((await call("POST", "/v1/matches", newKey(), { rules: 1 }, "2001:db8:1:3::1")).status, 201);
});

test("no address can call without end", memory, async () => {
  const match = await pair(0);
  let refused = 0;
  for (let i = 0; i < 320; i++) {
    if ((await call("GET", match.url, match.host, undefined, "192.0.2.99")).status === 429) refused++;
  }
  assert.equal(refused, 20);
});

test("a code nobody joins is kept for less time", memory, async () => {
  const day = 24 * 3600 * 1000;
  const host = newKey();
  const { code } = (await call("POST", "/v1/matches", host, { rules: 1 }, nextAddress())).data;
  assert.ok(Math.abs(env.alarms.get(code) - Date.now() - 14 * day) < day);
  await call("POST", `/v1/matches/${code}/join`, newKey(), { rules: 1 }, nextAddress());
  assert.ok(Math.abs(env.alarms.get(code) - Date.now() - 60 * day) < day);
});

test("a long body is refused without being read through", memory, async () => {
  let sent = 0;
  const endless = new ReadableStream({ pull(c) { sent += 1; c.enqueue(new Uint8Array(100).fill(120)); } });
  const request = new Request(base + "/v1/matches", {
    method: "POST", duplex: "half", body: endless,
    headers: { authorization: `Bearer ${newKey()}`, "cf-connecting-ip": nextAddress() },
  });
  assert.equal((await worker.fetch(request, env)).status, 413);
  assert.ok(sent < 10, `read ${sent} chunks`);
});
