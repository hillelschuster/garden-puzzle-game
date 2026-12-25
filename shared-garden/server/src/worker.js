// HTTP front of the friend matches.
//   GET  /v1/health
//   POST /v1/matches                 {rules, seat?}          -> a new code; you are the host
//   POST /v1/matches/CODE/join       {rules}
//   GET  /v1/matches/CODE
//   POST /v1/matches/CODE/moves      {game, ply, move}
//   POST /v1/matches/CODE/resign     {game}                  (before anyone joined: cancels)
//   POST /v1/matches/CODE/rematch    {game}
// Every call but health carries "Authorization: Bearer <32 hex characters>", a random key the
// app makes for that match. Answers are the match as this key sees it, or {error}.
import { RULES_VERSION } from "./rules.js";
import * as rooms from "./room.js";
import { newCode, PATTERN as CODE } from "./code.js";

// The Workers runtime only lets this file export the handler and the Durable Object class.

const KEY = /^Bearer ([0-9a-f]{32})$/;
const BODY_LIMIT = 256;
const KEEP_MS = 60 * 24 * 3600 * 1000; // a match nobody touches for 60 days is deleted

const json = (data, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
const refuse = (status, error) => json({ error }, status);

async function hash(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function readBody(request) {
  if (request.method !== "POST") return {};
  const text = await request.text();
  if (text.length > BODY_LIMIT) throw new rooms.Refused(413, "too_large");
  try {
    const data = JSON.parse(text || "{}");
    if (data && typeof data === "object" && !Array.isArray(data)) return data;
  } catch {}
  throw new rooms.Refused(400, "bad_request");
}

export default {
  async fetch(request, env) {
    try {
      const path = new URL(request.url).pathname.split("/").filter(Boolean);
      if (path[0] !== "v1") return refuse(404, "not_found");
      if (path[1] === "health" && path.length === 2) return json({ ok: true, rules: RULES_VERSION });
      if (path[1] !== "matches" || path.length > 4) return refuse(404, "not_found");

      const key = KEY.exec(request.headers.get("authorization") ?? "")?.[1];
      if (!key) return refuse(401, "no_key");
      const body = await readBody(request);
      const action = path.length === 2 ? "create" : path[3] ?? "view";
      const wanted = action === "view" ? "GET" : "POST";
      if (!["create", "view", "join", "moves", "resign", "rematch"].includes(action)) return refuse(404, "not_found");
      if (request.method !== wanted) return refuse(405, "wrong_method");
      if ((action === "create" || action === "join") && body.rules !== RULES_VERSION) return refuse(426, "update_app");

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
    } catch (error) {
      if (error instanceof rooms.Refused) return refuse(error.status, error.code);
      throw error;
    }
  },
};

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
    await this.storage.setAlarm(Date.now() + KEEP_MS);
  }

  async alarm() {
    await this.storage.deleteAll();
  }
}
