// Accounts, gardener names, search, invites, blocks and reports: one Durable Object, with SQLite.
// Playing needs none of this. What is kept about a signed-in gardener: a hash of their number at
// Google or Apple, the name they chose, who they blocked or reported, and their open invites.
// No email, real name or picture.
import { json, refuse, hash, randomHex, over } from "./util.js";
import * as auth from "./auth.js";
import * as names from "./names.js";
import { PATTERN as CODE } from "./code.js";

const DAY = 24 * 3600 * 1000;
const FLOW_MS = 10 * 60 * 1000;
const INVITE_MS = 14 * DAY;
const SESSION_MS = 180 * DAY;
const MAX_SENT = 10, MAX_RECEIVED = 20, MAX_BLOCKS = 500;
const REPORTS_TO_RENAME = 3;
const REASONS = ["name", "behaviour"];

const SCHEMA = `
CREATE TABLE IF NOT EXISTS accounts (id TEXT PRIMARY KEY, identity TEXT NOT NULL UNIQUE, provider TEXT NOT NULL,
  name TEXT, name_key TEXT UNIQUE, findable INTEGER NOT NULL DEFAULT 1, banned INTEGER NOT NULL DEFAULT 0, apple_token TEXT);
CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, account TEXT NOT NULL, used INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS flows (id TEXT PRIMARY KEY, poll TEXT NOT NULL, provider TEXT NOT NULL, nonce TEXT NOT NULL,
  created INTEGER NOT NULL, identity TEXT, apple_token TEXT, code TEXT, tries INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS invites (id TEXT PRIMARY KEY, sender TEXT NOT NULL, receiver TEXT NOT NULL, code TEXT NOT NULL,
  created INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS blocks (blocker TEXT NOT NULL, blocked TEXT NOT NULL, PRIMARY KEY (blocker, blocked));
CREATE TABLE IF NOT EXISTS reports (id TEXT PRIMARY KEY, reporter TEXT NOT NULL, target TEXT NOT NULL, reason TEXT NOT NULL,
  name TEXT NOT NULL, created INTEGER NOT NULL, UNIQUE (reporter, target));
`;

class Refused extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

export class Directory {
  constructor(ctx, env) {
    this.env = env;
    this.sql = ctx.storage.sql;
    this.sql.exec(SCHEMA);
    this.counts = new Map();
    this.swept = 0;
  }

  all(query, ...values) {
    return this.sql.exec(query, ...values).toArray();
  }

  one(query, ...values) {
    return this.all(query, ...values)[0] ?? null;
  }

  async fetch(request) {
    const ask = await request.json();
    try {
      this.sweep();
      return await this.handle(ask);
    } catch (error) {
      if (error instanceof Refused) return refuse(error.status, error.code);
      return refuse(500, "server");
    }
  }

  sweep(now = Date.now()) {
    if (now - this.swept < 60 * 1000) return;
    this.swept = now;
    this.sql.exec("DELETE FROM flows WHERE created < ?", now - FLOW_MS);
    this.sql.exec("DELETE FROM invites WHERE created < ?", now - INVITE_MS);
    this.sql.exec("DELETE FROM sessions WHERE used < ?", now - SESSION_MS);
  }

  limit(what, who, count, windowMs) {
    if (over(this.counts, `${what}:${who}`, count, windowMs)) throw new Refused(429, "slow_down");
  }

  async handle({ route, method, body, token, query, origin, local }) {
    const post = method === "POST";
    switch (route) {
      case "auth/start": return this.start(body, origin);
      case "auth/callback": return this.callback(body, origin, local);
      case "auth/finish": return this.finish(body);
      case "admin/reports": await this.owner(token); return this.reports();
      case "admin/act": await this.owner(token); return this.act(body);
    }
    const me = await this.signedIn(token);
    switch (route) {
      case "me": return this.me(me);
      case "me/name": return this.rename(me, body);
      case "me/findable": return this.findable(me, body);
      case "me/signout":
        this.sql.exec("DELETE FROM sessions WHERE hash = ?", await hash(token));
        return json({});
      case "me/delete": return this.remove(me, body);
      case "players": return this.search(me, query);
      case "invites": return post ? this.invite(me, body) : refuse(405, "wrong_method");
      case "invites/answer": return this.answer(me, body);
      case "blocks": return this.block(me, body);
      case "blocks/remove": return this.unblock(me, body);
      case "reports": return this.report(me, body);
    }
    return refuse(404, "not_found");
  }

  // ---- signing in ------------------------------------------------------------

  start({ provider }, origin) {
    if (!auth.enabled(this.env).includes(provider)) throw new Refused(404, "not_offered");
    const flow = randomHex(24), poll = randomHex(24), nonce = randomHex(16);
    return hash(poll).then((hashed) => {
      this.sql.exec("INSERT INTO flows (id, poll, provider, nonce, created) VALUES (?, ?, ?, ?, ?)",
        flow, hashed, provider, nonce, Date.now());
      const url = auth.authorizeUrl(this.env, provider, `${origin}/v1/auth/callback/${provider}`, flow, nonce);
      return json({ flow, poll, url });
    });
  }

  flow(id) {
    const flow = this.one("SELECT * FROM flows WHERE id = ?", String(id ?? ""));
    if (!flow || flow.created < Date.now() - FLOW_MS) throw new Refused(410, "sign_in_expired");
    return flow;
  }

  /**
   * The provider's answer, posted by the browser. The browser gets six digits to type into the
   * app, so a sign-in link sent to someone else can't sign the sender in as them.
   */
  async callback({ provider, state, id_token, code }, origin, local) {
    const flow = this.flow(state);
    if (flow.provider !== provider || flow.identity) throw new Refused(410, "sign_in_expired");
    const subject = await auth.verifyIdToken(this.env, provider, id_token, flow.nonce, local);
    if (!subject) throw new Refused(403, "sign_in_failed");
    const identity = await hash(`${provider}:${subject}`);
    const appleToken = provider === "apple"
      ? await auth.appleExchange(this.env, code, `${origin}/v1/auth/callback/apple`) : null;
    const digits = String(crypto.getRandomValues(new Uint32Array(1))[0] % 1000000).padStart(6, "0");
    this.sql.exec("UPDATE flows SET identity = ?, apple_token = ?, code = ? WHERE id = ?",
      identity, appleToken, digits, flow.id);
    return json({ digits });
  }

  async finish({ flow: id, poll, code }) {
    const flow = this.flow(id);
    if (flow.poll !== (await hash(String(poll ?? "")))) throw new Refused(410, "sign_in_expired");
    if (!flow.identity) throw new Refused(409, "sign_in_not_done");
    if (String(code ?? "").replace(/\s/g, "") !== flow.code) {
      if (flow.tries >= 4) this.sql.exec("DELETE FROM flows WHERE id = ?", flow.id);
      else this.sql.exec("UPDATE flows SET tries = tries + 1 WHERE id = ?", flow.id);
      throw new Refused(403, "wrong_code");
    }
    this.sql.exec("DELETE FROM flows WHERE id = ?", flow.id);
    let account = this.one("SELECT * FROM accounts WHERE identity = ?", flow.identity);
    if (account?.banned) throw new Refused(403, "banned");
    if (!account) {
      const fresh = randomHex(16);
      this.sql.exec("INSERT INTO accounts (id, identity, provider) VALUES (?, ?, ?)", fresh, flow.identity, flow.provider);
      account = this.one("SELECT * FROM accounts WHERE id = ?", fresh);
    }
    if (flow.apple_token) this.sql.exec("UPDATE accounts SET apple_token = ? WHERE id = ?", flow.apple_token, account.id);
    const token = randomHex(32);
    this.sql.exec("INSERT INTO sessions (hash, account, used) VALUES (?, ?, ?)", await hash(token), account.id, Date.now());
    return json({ token, me: this.profile(account) }, 201);
  }

  async signedIn(token) {
    const session = token && this.one("SELECT * FROM sessions WHERE hash = ?", await hash(token));
    const account = session && this.one("SELECT * FROM accounts WHERE id = ?", session.account);
    if (!account || account.banned || session.used < Date.now() - SESSION_MS) throw new Refused(401, "signed_out");
    if (session.used < Date.now() - DAY) {
      this.sql.exec("UPDATE sessions SET used = ? WHERE hash = ?", Date.now(), session.hash);
    }
    return account;
  }

  // ---- the gardener -----------------------------------------------------------

  profile(account) {
    const invites = this.all(
      `SELECT i.id, i.code, i.created, a.name AS sender FROM invites i JOIN accounts a ON a.id = i.sender
       WHERE i.receiver = ? AND a.name IS NOT NULL ORDER BY i.created DESC`, account.id);
    const blocked = this.all(
      "SELECT a.id, a.name FROM blocks b JOIN accounts a ON a.id = b.blocked WHERE b.blocker = ?", account.id);
    return {
      provider: account.provider,
      name: account.name ?? "",
      findable: Boolean(account.findable),
      invites: invites.map((i) => ({ id: i.id, from: i.sender, code: i.code, at: Math.floor(i.created / 1000) })),
      blocked: blocked.map((b) => ({ id: b.id.slice(0, 8), name: b.name ?? "" })),
    };
  }

  me(account) {
    return json(this.profile(account));
  }

  again(id) {
    return this.me(this.one("SELECT * FROM accounts WHERE id = ?", id));
  }

  rename(account, { name }) {
    const checked = names.check(name);
    if (checked.error) throw new Refused(422, checked.error);
    if (checked.name === account.name) return this.me(account);
    this.limit("name", account.id, 5, DAY);
    const taken = this.one("SELECT id FROM accounts WHERE name_key = ?", checked.key);
    if (taken && taken.id !== account.id) throw new Refused(409, "name_taken");
    this.sql.exec("UPDATE accounts SET name = ?, name_key = ? WHERE id = ?", checked.name, checked.key, account.id);
    return this.again(account.id);
  }

  findable(account, { findable }) {
    this.sql.exec("UPDATE accounts SET findable = ? WHERE id = ?", findable === false ? 0 : 1, account.id);
    return this.again(account.id);
  }

  async remove(account, { confirm }) {
    if (confirm !== true) throw new Refused(400, "bad_request");
    const revoked = await auth.appleRevoke(this.env, account.apple_token);
    for (const [query, count] of [
      ["DELETE FROM sessions WHERE account = ?", 1], ["DELETE FROM invites WHERE sender = ? OR receiver = ?", 2],
      ["DELETE FROM blocks WHERE blocker = ? OR blocked = ?", 2], ["DELETE FROM reports WHERE reporter = ? OR target = ?", 2],
      ["DELETE FROM accounts WHERE id = ?", 1],
    ]) {
      this.sql.exec(query, ...Array(count).fill(account.id));
    }
    return json({ deleted: true, apple_revoked: revoked });
  }

  // ---- other gardeners --------------------------------------------------------

  blockedEitherWay(a, b) {
    return Boolean(this.one(
      "SELECT 1 AS x FROM blocks WHERE (blocker = ? AND blocked = ?) OR (blocker = ? AND blocked = ?)", a, b, b, a));
  }

  /** Someone by their exact name, unless either of you blocked the other. */
  named(me, name) {
    const other = typeof name === "string" &&
      this.one("SELECT * FROM accounts WHERE name_key = ? AND banned = 0", names.keyOf(name));
    if (!other || other.id === me.id || this.blockedEitherWay(me.id, other.id)) throw new Refused(404, "no_such_player");
    return other;
  }

  search(me, query) {
    this.limit("search", me.id, 30);
    const key = names.keyOf(String(query ?? "").slice(0, names.MAX)).replace(/[%_\\]/g, "");
    if (key.length < names.MIN) return json({ players: [] });
    const found = this.all(
      `SELECT id, name FROM accounts WHERE findable = 1 AND banned = 0 AND id != ? AND name_key >= ? AND name_key < ?
       ORDER BY name_key LIMIT 30`, me.id, key, `${key}\uffff`);
    return json({ players: found.filter((p) => !this.blockedEitherWay(me.id, p.id)).slice(0, 10).map((p) => p.name) });
  }

  invite(me, { to, code }) {
    if (!me.name) throw new Refused(409, "no_name");
    if (typeof code !== "string" || !CODE.test(code)) throw new Refused(400, "bad_request");
    this.limit("invite", me.id, 30, 60 * 60 * 1000);
    const other = this.named(me, to);
    if (!other.findable) throw new Refused(404, "no_such_player");
    this.sql.exec("DELETE FROM invites WHERE sender = ? AND receiver = ?", me.id, other.id);
    const sent = this.one("SELECT COUNT(*) AS n FROM invites WHERE sender = ?", me.id).n;
    const received = this.one("SELECT COUNT(*) AS n FROM invites WHERE receiver = ?", other.id).n;
    if (sent >= MAX_SENT || received >= MAX_RECEIVED) throw new Refused(409, "too_many_invites");
    this.sql.exec("INSERT INTO invites (id, sender, receiver, code, created) VALUES (?, ?, ?, ?, ?)",
      randomHex(16), me.id, other.id, code, Date.now());
    return json({ to: other.name }, 201);
  }

  /** Accepted or declined, the invite is done with; the app joins with its code. */
  answer(me, { id }) {
    this.sql.exec("DELETE FROM invites WHERE id = ? AND receiver = ?", String(id ?? ""), me.id);
    return this.me(me);
  }

  block(me, { name }) {
    const other = typeof name === "string" &&
      this.one("SELECT * FROM accounts WHERE name_key = ?", names.keyOf(name));
    if (!other || other.id === me.id) throw new Refused(404, "no_such_player");
    if (this.one("SELECT COUNT(*) AS n FROM blocks WHERE blocker = ?", me.id).n >= MAX_BLOCKS) {
      throw new Refused(409, "too_many_blocks");
    }
    this.sql.exec("INSERT OR IGNORE INTO blocks (blocker, blocked) VALUES (?, ?)", me.id, other.id);
    this.sql.exec("DELETE FROM invites WHERE (sender = ? AND receiver = ?) OR (sender = ? AND receiver = ?)",
      me.id, other.id, other.id, me.id);
    return this.me(me);
  }

  unblock(me, { id }) {
    this.sql.exec("DELETE FROM blocks WHERE blocker = ? AND substr(blocked, 1, 8) = ?", me.id, String(id ?? ""));
    return this.me(me);
  }

  report(me, { name, reason }) {
    if (!REASONS.includes(reason)) throw new Refused(400, "bad_request");
    this.limit("report", me.id, 10, DAY);
    const other = typeof name === "string" && this.one("SELECT * FROM accounts WHERE name_key = ?", names.keyOf(name));
    if (!other || other.id === me.id) throw new Refused(404, "no_such_player");
    this.sql.exec("INSERT OR IGNORE INTO reports (id, reporter, target, reason, name, created) VALUES (?, ?, ?, ?, ?, ?)",
      randomHex(16), me.id, other.id, reason, other.name, Date.now());
    // A name several people object to comes down at once; the owner can look afterwards.
    const count = this.one("SELECT COUNT(*) AS n FROM reports WHERE target = ? AND reason = 'name' AND name = ?",
      other.id, other.name).n;
    if (count >= REPORTS_TO_RENAME) this.unname(other.id);
    return json({ reported: true }, 201);
  }

  unname(id) {
    this.sql.exec("UPDATE accounts SET name = NULL, name_key = NULL WHERE id = ?", id);
    this.sql.exec("DELETE FROM invites WHERE sender = ?", id);
  }

  // ---- the owner -------------------------------------------------------------

  /** ADMIN_KEY is a secret the owner sets in Cloudflare; without one there is no admin. */
  async owner(token) {
    const key = this.env.ADMIN_KEY ?? "";
    if (key.length >= 16 && (await hash(token ?? "")) === (await hash(key))) return;
    this.limit("admin", "all", 30); // only wrong keys count, so guessing can't lock the owner out
    throw new Refused(403, "not_allowed");
  }

  reports() {
    return json({
      reports: this.all(
        `SELECT r.id, r.reason, r.name, r.created, a.name AS now, a.banned FROM reports r
         JOIN accounts a ON a.id = r.target ORDER BY r.created DESC LIMIT 200`),
    });
  }

  act({ id, action }) {
    const report = this.one("SELECT * FROM reports WHERE id = ?", String(id ?? ""));
    if (!report) throw new Refused(404, "not_found");
    if (action === "rename") this.unname(report.target);
    else if (action === "ban") {
      this.unname(report.target);
      this.sql.exec("UPDATE accounts SET banned = 1 WHERE id = ?", report.target);
      this.sql.exec("DELETE FROM sessions WHERE account = ?", report.target);
    } else if (action !== "dismiss") throw new Refused(400, "bad_request");
    this.sql.exec("DELETE FROM reports WHERE target = ?", report.target);
    return this.reports();
  }
}
