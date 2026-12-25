// HTTP front of the friend matches and accounts.
//   GET  /v1/health                                 which sign-ins are set up
//   POST /v1/matches                 {rules, seat?}  -> a new code; you are the host
//   POST /v1/matches/CODE/join       {rules}
//   GET  /v1/matches/CODE
//   POST /v1/matches/CODE/moves      {game, ply, move}
//   POST /v1/matches/CODE/resign     {game}          (before anyone joined: cancels)
//   POST /v1/matches/CODE/rematch    {game}
// Every match call carries "Authorization: Bearer <32 hex characters>", a random key the app
// makes for that match. Answers are the match as this key sees it, or {error}.
//
// Accounts are optional (finding friends by name); see directory.js. Their calls, after
// auth/start and auth/finish, carry "Authorization: Bearer <session, 64 hex characters>".
//   POST auth/start {provider}   auth/finish {flow, poll, code}   (auth/callback/… is the browser's)
//   GET  me   POST me/name {name}   me/findable {findable}   me/signout   me/delete {confirm}
//   GET  players?q=   POST invites {to, code}   invites/answer {id}
//   POST blocks {name}   blocks/remove {id}   reports {name, reason}
//   GET  admin/reports   POST admin/act {id, action}        (Bearer ADMIN_KEY)
import { RULES_VERSION } from "./rules.js";
import * as rooms from "./room.js";
import * as auth from "./auth.js";
import * as pages from "./pages.js";
import { newCode, PATTERN as CODE } from "./code.js";
import { json, refuse, hash, over } from "./util.js";

// The Workers runtime only lets this file export the handler and Durable Object classes.
export { Directory } from "./directory.js";

const KEY = /^Bearer ([0-9a-f]{32})$/;
const TOKEN = /^Bearer (.{16,200})$/;
const BODY_LIMIT = 256;
const FORM_LIMIT = 16 * 1024; // a signed token from Google or Apple
const DAY_MS = 24 * 3600 * 1000;
const KEEP_MS = 60 * DAY_MS; // a match nobody touches for 60 days is deleted
const KEEP_UNJOINED_MS = 14 * DAY_MS; // and a code nobody ever joined after 14

// Limits for one internet address in one minute. They are generous for people (a match on screen
// asks at most 20 times a minute) and stop a script from filling the server or guessing codes.
const ALL_PER_MINUTE = 300; // any call; counted in this Worker's memory, so it is approximate
const OPEN_PER_MINUTE = 20; // new codes, joins and sign-ins; counted exactly, by the Gate below

const ACCOUNT_ROUTES = ["auth/start", "auth/finish", "me", "me/name", "me/findable", "me/signout", "me/delete",
  "players", "invites", "invites/answer", "blocks", "blocks/remove", "reports", "admin/reports", "admin/act"];
const GETS = ["me", "players", "admin/reports"];

/** The address the limits count by. A home IPv6 line has 2^64 addresses, so those count as one. */
function caller(request) {
  const ip = request.headers.get("cf-connecting-ip") ?? "local";
  if (!ip.includes(":")) return ip;
  const [head, tail] = ip.split("::");
  const left = head ? head.split(":") : [];
  if (tail !== undefined) {
    const right = tail ? tail.split(":") : [];
    while (left.length + right.length < 8) left.push("0");
    left.push(...right);
  }
  return left.slice(0, 4).map((part) => parseInt(part, 16).toString(16)).join(":");
}

const calls = new Map();

/** Reads at most `limit` bytes, however much is sent. */
async function readText(request, limit) {
  if (Number(request.headers.get("content-length") ?? 0) > limit) throw new rooms.Refused(413, "too_large");
  if (!request.body) return "";
  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let text = "", size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return text + decoder.decode();
    size += value.byteLength;
    if (size > limit) {
      await reader.cancel();
      throw new rooms.Refused(413, "too_large");
    }
    text += decoder.decode(value, { stream: true });
  }
}

async function readBody(request) {
  if (request.method !== "POST") return {};
  const text = await readText(request, BODY_LIMIT);
  try {
    const data = JSON.parse(text || "{}");
    if (data && typeof data === "object" && !Array.isArray(data)) return data;
  } catch {}
  throw new rooms.Refused(400, "bad_request");
}

/** New codes, joins and sign-ins are counted exactly, per address. */
async function gated(request, env) {
  const gate = env.GATES.get(env.GATES.idFromName(await hash(caller(request))));
  const limit = Number(env.OPEN_PER_MINUTE ?? OPEN_PER_MINUTE);
  return (await gate.fetch("https://gate/", { method: "POST", body: String(limit) })).status === 429;
}

const isLocal = (url) => ["127.0.0.1", "localhost", "local", "10.0.2.2"].includes(url.hostname);

function directory(env, ask) {
  const object = env.DIRECTORY.get(env.DIRECTORY.idFromName("directory"));
  return object.fetch("https://directory/", { method: "POST", body: JSON.stringify(ask) });
}

/** The browser's return from Google or Apple: a form post (or a query) with the signed token. */
async function signInReturn(request, env, url, provider) {
  if (!auth.enabled(env).includes(provider)) return refuse(404, "not_offered");
  // A form post only, so the token is never part of an address.
  if (request.method !== "POST") return refuse(405, "wrong_method");
  const form = new URLSearchParams(await readText(request, FORM_LIMIT));
  const body = { provider, state: form.get("state"), id_token: form.get("id_token"), code: form.get("code") };
  if (!body.id_token) return pages.signInFailed(400);
  const answer = await directory(env, { route: "auth/callback", body, origin: url.origin, local: isLocal(url) });
  if (answer.status !== 200) return pages.signInFailed(answer.status);
  return pages.signedIn((await answer.json()).digits);
}

async function account(request, env, url, route) {
  if (!ACCOUNT_ROUTES.includes(route)) return refuse(404, "not_found");
  if (request.method !== (GETS.includes(route) ? "GET" : "POST")) return refuse(405, "wrong_method");
  const body = await readBody(request);
  if (route.startsWith("auth/") && (await gated(request, env))) return refuse(429, "slow_down");
  const token = TOKEN.exec(request.headers.get("authorization") ?? "")?.[1];
  if (!route.startsWith("auth/") && !token) return refuse(401, "signed_out");
  return directory(env, { route, method: request.method, body, token, query: url.searchParams.get("q"), origin: url.origin });
}

async function match(request, env, path) {
  const key = KEY.exec(request.headers.get("authorization") ?? "")?.[1];
  if (!key) return refuse(401, "no_key");
  const body = await readBody(request);
  const action = path.length === 2 ? "create" : path[3] ?? "view";
  const wanted = action === "view" ? "GET" : "POST";
  if (!["create", "view", "join", "moves", "resign", "rematch"].includes(action)) return refuse(404, "not_found");
  if (request.method !== wanted) return refuse(405, "wrong_method");
  if ((action === "create" || action === "join") && body.rules !== RULES_VERSION) return refuse(426, "update_app");
  if ((action === "create" || action === "join") && (await gated(request, env))) return refuse(429, "slow_down");

  const call = (code) => {
    const room = env.ROOMS.get(env.ROOMS.idFromName(code));
    return room.fetch("https://room/", { method: "POST", body: JSON.stringify({ action, code, key, body }) });
  };
  if (action === "create") {
    for (let attempt = 0; attempt < 5; attempt++) {
      const answer = await call(newCode());
      if (answer.status !== 409) return answer; // 409: that code is taken, draw another
    }
    return refuse(503, "try_again");
  }
  const code = path[2].toUpperCase();
  if (!CODE.test(code)) return refuse(404, "no_such_match");
  return await call(code);
}

export default {
  async fetch(request, env) {
    try {
      if (over(calls, caller(request), Number(env.ALL_PER_MINUTE ?? ALL_PER_MINUTE))) return refuse(429, "slow_down");
      const url = new URL(request.url);
      const path = url.pathname.split("/").filter(Boolean);
      if (request.method === "GET" && path.length === 1) {
        if (path[0] === "privacy") return pages.privacy(env.CONTACT);
        if (path[0] === "support") return pages.support(env.CONTACT);
        if (path[0] === "admin") return pages.admin();
      }
      if (path[0] !== "v1") return refuse(404, "not_found");
      if (path[1] === "health" && path.length === 2) {
        return json({ ok: true, rules: RULES_VERSION, sign_in: auth.enabled(env), contact: env.CONTACT ?? "" });
      }
      if (path[1] === "matches") return path.length > 4 ? refuse(404, "not_found") : await match(request, env, path);
      if (path[1] === "auth" && path[2] === "callback" && path.length === 4) {
        return await signInReturn(request, env, url, path[3]);
      }
      return await account(request, env, url, path.slice(1).join("/"));
    } catch (error) {
      if (error instanceof rooms.Refused) return refuse(error.status, error.code);
      return refuse(500, "server"); // the details stay here: they are nobody else's business
    }
  },
};

/** Durable Object: counts the new codes, joins and sign-ins of one address. It stores nothing. */
export class Gate {
  constructor() {
    this.counts = new Map();
  }

  async fetch(request) {
    const limit = Number(await request.text());
    return new Response(null, { status: over(this.counts, "", limit) ? 429 : 204 });
  }
}

/** Durable Object: holds one room. Requests to one code run one at a time. */
export class Room {
  constructor(ctx) {
    this.storage = ctx.storage;
  }

  async fetch(request) {
    const { action, code, key, body } = await request.json();
    const keyHash = await hash(`${code}:${key}`);
    try {
      let room = await this.storage.get("room");
      if (action === "create") {
        if (room) return refuse(409, "code_taken");
        const seat = body.seat === 0 || body.seat === 1 ? body.seat : crypto.getRandomValues(new Uint8Array(1))[0] & 1;
        room = rooms.createRoom(keyHash, seat);
        await this.save(room);
        return json(rooms.view(room, code, 0), 201);
      }
      if (!room) return refuse(404, "no_such_match");
      let changed = false;
      if (action === "join") changed = rooms.join(room, keyHash);
      const who = rooms.whoIs(room, keyHash);
      if (action === "moves") changed = rooms.move(room, who, body);
      if (action === "rematch") changed = rooms.rematch(room, who, body);
      if (action === "resign") {
        if (room.keys[1] === null) { // nobody joined yet: take the code back
          await this.storage.deleteAlarm();
          await this.storage.deleteAll();
          return json({ code, status: "cancelled" });
        }
        changed = rooms.resign(room, who, body);
      }
      if (changed) await this.save(room);
      return json(rooms.view(room, code, who));
    } catch (error) {
      if (error instanceof rooms.Refused) return refuse(error.status, error.code);
      throw error;
    }
  }

  async save(room) {
    await this.storage.put("room", room);
    await this.storage.setAlarm(Date.now() + (room.keys[1] === null ? KEEP_UNJOINED_MS : KEEP_MS));
  }

  async alarm() {
    await this.storage.deleteAll();
  }
}
