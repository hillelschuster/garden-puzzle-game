// Signing in, names, search, invites, blocks, reports and deleting. Google and Apple are stood
// in for by keys made here. With SERVER_URL set, runs against a running server that was given
// the matching public key (ci_test.sh does that).
import { test } from "node:test";
import assert from "node:assert/strict";
import { generateKeyPairSync, createSign, randomBytes } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import worker from "../src/worker.js";
import * as names from "../src/names.js";
import { PRIVACY } from "../src/pages.js";
import { memoryEnv } from "./memory.js";

const live = process.env.SERVER_URL;
const pair = process.env.AUTH_TEST_PRIVATE
  ? { privateKey: readFileSync(process.env.AUTH_TEST_PRIVATE, "utf8") }
  : generateKeyPairSync("rsa", { modulusLength: 2048, privateKeyEncoding: { type: "pkcs8", format: "pem" }, publicKeyEncoding: { type: "spki", format: "jwk" } });
const jwks = pair.publicKey ? JSON.stringify({ keys: [{ ...pair.publicKey, kid: "test", alg: "RS256" }] }) : "";

const env = memoryEnv({
  GOOGLE_CLIENT_ID: "test-google", APPLE_CLIENT_ID: "test-apple", CONTACT: "help@example.org",
  ADMIN_KEY: "test-admin-key-0123456789", AUTH_TEST_KEYS: jwks, ALL_PER_MINUTE: 100000, OPEN_PER_MINUTE: 1000,
});
const base = live ?? "http://local";

async function send(method, path, { token, body, form } = {}) {
  const request = new Request(base + path, {
    method,
    headers: {
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(form ? { "content-type": "application/x-www-form-urlencoded" } : {}),
    },
    body: form ? new URLSearchParams(form).toString() : body === undefined ? undefined : JSON.stringify(body),
  });
  return live ? fetch(request) : worker.fetch(request, env);
}

async function call(method, path, token, body) {
  const answer = await send(method, path, { token, body });
  return { status: answer.status, data: await answer.json() };
}

const part = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

function idToken(claims) {
  const head = part({ alg: "RS256", kid: "test" });
  const body = part({ iss: "https://accounts.google.com", aud: "test-google", exp: Math.floor(Date.now() / 1000) + 600, ...claims });
  const signature = createSign("RSA-SHA256").update(`${head}.${body}`).sign(pair.privateKey).toString("base64url");
  return `${head}.${body}.${signature}`;
}

/** The whole sign-in, with this file playing the browser. */
async function signIn(subject = randomBytes(8).toString("hex"), provider = "google") {
  const started = (await call("POST", "/v1/auth/start", null, { provider })).data;
  const asked = new URL(started.url);
  const claims = { sub: subject, nonce: asked.searchParams.get("nonce") };
  if (provider === "apple") Object.assign(claims, { iss: "https://appleid.apple.com", aud: "test-apple" });
  const page = await send("POST", `/v1/auth/callback/${provider}`, { form: { state: started.flow, id_token: idToken(claims) } });
  const html = await page.text();
  assert.equal(page.status, 200, html);
  const code = /class="digits">(\d{6})</.exec(html)[1];
  const done = await call("POST", "/v1/auth/finish", null, { flow: started.flow, poll: started.poll, code });
  assert.equal(done.status, 201, JSON.stringify(done.data));
  return { token: done.data.token, me: done.data.me, subject };
}

// A short random tail keeps names apart when the tests run again on the same server.
const tail = randomBytes(2).toString("hex");
async function gardener(name) {
  const account = await signIn();
  const named = await call("POST", "/v1/me/name", account.token, { name: `${name} ${tail}` });
  assert.equal(named.status, 200, JSON.stringify(named.data));
  return { ...account, name: named.data.name };
}

test("health says which sign-ins are set up", async () => {
  const { data } = await call("GET", "/v1/health");
  assert.deepEqual([data.sign_in, data.contact], [["google", "apple"], "help@example.org"]);
});

test("nothing is offered until the owner sets it up", { skip: Boolean(live) }, async () => {
  const bare = memoryEnv();
  const request = (path, init) => worker.fetch(new Request(base + path, init), bare);
  assert.deepEqual((await (await request("/v1/health")).json()).sign_in, []);
  assert.equal((await request("/v1/auth/start", { method: "POST", body: '{"provider":"google"}' })).status, 404);
  assert.equal((await request("/v1/admin/reports", { headers: { authorization: "Bearer anything-long-enough" } })).status, 403);
});

test("the browser is sent to the provider with our client and a fresh nonce", async () => {
  const { data } = await call("POST", "/v1/auth/start", null, { provider: "google" });
  const url = new URL(data.url);
  assert.equal(url.host, "accounts.google.com");
  const asked = Object.fromEntries(url.searchParams);
  assert.deepEqual([asked.client_id, asked.response_type, asked.response_mode, asked.scope, asked.state],
    ["test-google", "id_token", "form_post", "openid", data.flow]);
  assert.equal(asked.redirect_uri, `${new URL(base).origin}/v1/auth/callback/google`);
  const apple = new URL((await call("POST", "/v1/auth/start", null, { provider: "apple" })).data.url);
  assert.deepEqual([apple.host, apple.searchParams.get("scope"), apple.searchParams.get("response_type")],
    ["appleid.apple.com", null, "code id_token"]);
});

test("signing in again finds the same gardener", async () => {
  const first = await gardener("Ana");
  const again = await signIn(first.subject);
  assert.equal(again.me.name, first.name);
  assert.notEqual(again.token, first.token);
  assert.equal((await signIn(undefined, "apple")).me.provider, "apple");
});

test("the token is only taken from a form post, and pages show nothing they were sent", async () => {
  const s = (await call("POST", "/v1/auth/start", null, { provider: "google" })).data;
  const got = await send("GET", `/v1/auth/callback/google?state=${s.flow}&id_token=x`);
  assert.equal(got.status, 405);
  const bad = await send("POST", "/v1/auth/callback/google", { form: { state: "<script>", id_token: "<script>" } });
  assert.ok(bad.status >= 400);
  assert.ok(!(await bad.text()).includes("<script>"));
});

test("only a good token from the provider signs anyone in", async () => {
  const start = async () => (await call("POST", "/v1/auth/start", null, { provider: "google" })).data;
  const nonceOf = (s) => new URL(s.url).searchParams.get("nonce");
  const post = (s, token) => send("POST", "/v1/auth/callback/google", { form: { state: s.flow, id_token: token } });
  const bad = [
    (n) => idToken({ sub: "x", nonce: "other" }),
    (n) => idToken({ sub: "x", nonce: n, aud: "someone-else" }),
    (n) => idToken({ sub: "x", nonce: n, iss: "https://evil.example" }),
    (n) => idToken({ sub: "x", nonce: n, exp: 1000 }),
    (n) => idToken({ sub: "x", nonce: n }).slice(0, -6) + "AAAAAA",
    (n) => `${part({ alg: "none" })}.${part({ sub: "x", nonce: n })}.x`,
  ];
  for (const make of bad) {
    const s = await start();
    assert.equal((await post(s, make(nonceOf(s)))).status, 403);
  }
});

test("the six digits are needed, and only a few tries", async () => {
  const s = (await call("POST", "/v1/auth/start", null, { provider: "google" })).data;
  const finish = (code, poll = s.poll) => call("POST", "/v1/auth/finish", null, { flow: s.flow, poll, code });
  assert.equal((await finish("000000")).data.error, "sign_in_not_done");
  const token = idToken({ sub: "y", nonce: new URL(s.url).searchParams.get("nonce") });
  const page = await (await send("POST", "/v1/auth/callback/google", { form: { state: s.flow, id_token: token } })).text();
  const code = /class="digits">(\d{6})</.exec(page)[1];
  assert.equal((await finish(code, "0".repeat(48))).data.error, "sign_in_expired", "the phone that asked, only");
  const wrong = code === "111111" ? "222222" : "111111";
  for (let i = 0; i < 5; i++) assert.equal((await finish(wrong)).data.error, "wrong_code");
  assert.equal((await finish(code)).data.error, "sign_in_expired");
});

test("names are unique, readable and polite", async () => {
  const one = await gardener("Moss");
  const two = await signIn();
  const set = (name) => call("POST", "/v1/me/name", two.token, { name });
  assert.equal((await set(one.name.toUpperCase().replace(" ", "_"))).data.error, "name_taken");
  for (const name of ["ab", "x".repeat(17), "a<b>c", " - ", "semi;colon", "Аdmin"]) {
    assert.equal((await set(name)).data.error, "bad_name", name);
  }
  assert.equal((await set("Admin")).data.error, "rude_name");
  assert.equal(names.check("sh1t head").error, "rude_name");
  for (const name of ["Dickens", "Essex", "Grape", "Cucumber", "Sky Stone", "Therapist Tal", "שושנה"]) {
    assert.ok(names.check(name).name, name);
  }
});

test("find by name, invite, and the invite is gone once answered", async () => {
  const [ana, ben] = [await gardener("Iris"), await gardener("Fern")];
  const found = await call("GET", `/v1/players?q=${encodeURIComponent("fern " + tail.slice(0, 2))}`, ana.token);
  assert.deepEqual(found.data.players, [ben.name]);
  assert.deepEqual((await call("GET", "/v1/players?q=fe", ana.token)).data.players, [], "three letters at least");
  assert.equal((await call("POST", "/v1/invites", ana.token, { to: ben.name, code: "nope" })).status, 400);
  assert.equal((await call("POST", "/v1/invites", ana.token, { to: ben.name, code: "ABC234" })).status, 201);
  assert.equal((await call("POST", "/v1/invites", ana.token, { to: ben.name, code: "XYZ789" })).status, 201);
  const me = (await call("GET", "/v1/me", ben.token)).data;
  assert.deepEqual(me.invites.map((i) => [i.from, i.code]), [[ana.name, "XYZ789"]], "one invite per friend");
  const after = await call("POST", "/v1/invites/answer", ben.token, { id: me.invites[0].id });
  assert.deepEqual(after.data.invites, []);
});

test("hidden gardeners and blocked ones can't be found or invited", async () => {
  const [ana, ben] = [await gardener("Sage"), await gardener("Thyme")];
  const invite = () => call("POST", "/v1/invites", ana.token, { to: ben.name, code: "ABC234" });
  const search = async () => (await call("GET", `/v1/players?q=${encodeURIComponent(ben.name)}`, ana.token)).data.players;

  await call("POST", "/v1/me/findable", ben.token, { findable: false });
  assert.deepEqual(await search(), []);
  assert.equal((await invite()).data.error, "no_such_player");
  await call("POST", "/v1/me/findable", ben.token, { findable: true });

  assert.equal((await invite()).status, 201);
  const blocked = (await call("POST", "/v1/blocks", ben.token, { name: ana.name })).data;
  assert.deepEqual([blocked.invites, blocked.blocked.map((b) => b.name)], [[], [ana.name]]);
  assert.deepEqual(await search(), []);
  assert.equal((await invite()).data.error, "no_such_player");
  const free = await call("POST", "/v1/blocks/remove", ben.token, { id: blocked.blocked[0].id });
  assert.deepEqual(free.data.blocked, []);
  assert.equal((await invite()).status, 201);
});

test("three reports take a name down, and the owner can ban", async () => {
  const target = await gardener("Weed");
  for (let i = 0; i < 3; i++) {
    const reporter = await gardener(`Rep${i}`);
    const answer = await call("POST", "/v1/reports", reporter.token, { name: target.name, reason: "name" });
    assert.equal(answer.status, 201);
  }
  assert.equal((await call("GET", "/v1/me", target.token)).data.name, "");
  assert.equal((await call("GET", "/v1/admin/reports", "wrong-key-wrong-key")).status, 403);
  const admin = "test-admin-key-0123456789";
  const open = (await call("GET", "/v1/admin/reports", admin)).data.reports.filter((r) => r.name === target.name);
  assert.equal(open.length, 3);
  const after = await call("POST", "/v1/admin/act", admin, { id: open[0].id, action: "ban" });
  assert.ok(!after.data.reports.some((r) => r.name === target.name));
  assert.equal((await call("GET", "/v1/me", target.token)).status, 401);
  await assert.rejects(signIn(target.subject), /banned/);
});

test("deleting an account removes everything and frees the name", async () => {
  const [ana, ben] = [await gardener("Poppy"), await gardener("Clover")];
  await call("POST", "/v1/invites", ana.token, { to: ben.name, code: "ABC234" });
  assert.equal((await call("POST", "/v1/me/delete", ana.token, {})).status, 400);
  assert.equal((await call("POST", "/v1/me/delete", ana.token, { confirm: true })).data.deleted, true);
  assert.equal((await call("GET", "/v1/me", ana.token)).status, 401);
  assert.deepEqual((await call("GET", "/v1/me", ben.token)).data.invites, []);
  const other = await signIn();
  assert.equal((await call("POST", "/v1/me/name", other.token, { name: ana.name })).status, 200);
  assert.equal((await signIn(ana.subject)).me.name, "");
});

test("signing out ends that session only", async () => {
  const one = await signIn();
  const two = await signIn(one.subject);
  await call("POST", "/v1/me/signout", one.token, {});
  assert.equal((await call("GET", "/v1/me", one.token)).status, 401);
  assert.equal((await call("GET", "/v1/me", two.token)).status, 200);
});

test("the privacy, help and report pages are served", async () => {
  for (const path of ["/privacy", "/support", "/admin"]) {
    const answer = await send("GET", path);
    assert.equal(answer.status, 200, path);
    assert.match(answer.headers.get("content-security-policy"), /default-src 'none'/);
  }
  assert.match(await (await send("GET", "/privacy")).text(), /help@example\.org/);
});

const draft = new URL("../../store/privacy-policy.md", import.meta.url);
test("the store's privacy policy says what the server's page says", { skip: !existsSync(draft) }, () => {
  const flat = readFileSync(draft, "utf8").replace(/\s+/g, " ");
  for (const [, text] of PRIVACY) assert.ok(flat.includes(text), `missing from store/privacy-policy.md: ${text}`);
});
