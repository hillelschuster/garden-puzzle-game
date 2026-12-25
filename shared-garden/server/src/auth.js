// Signing in with Google or Apple, in the phone's browser. Only the public client IDs are needed:
// the provider posts a signed ID token back to the server, and the signature is checked here.
// Nothing but the account's number at the provider is read; no email, name or picture is asked for.
// Apple also asks apps to revoke its tokens when an account is deleted; that part needs the
// owner's Apple key, kept as a Worker secret.

export const PROVIDERS = {
  google: {
    authorize: "https://accounts.google.com/o/oauth2/v2/auth",
    keys: "https://www.googleapis.com/oauth2/v3/certs",
    issuers: ["https://accounts.google.com", "accounts.google.com"],
    client: "GOOGLE_CLIENT_ID",
    params: { response_type: "id_token", scope: "openid", prompt: "select_account" },
  },
  apple: {
    authorize: "https://appleid.apple.com/auth/authorize",
    keys: "https://appleid.apple.com/auth/keys",
    issuers: ["https://appleid.apple.com"],
    client: "APPLE_CLIENT_ID",
    params: { response_type: "code id_token" },
  },
};

/** The providers the owner has set up. */
export const enabled = (env) => Object.keys(PROVIDERS).filter((name) => Boolean(env[PROVIDERS[name].client]));

export function authorizeUrl(env, provider, redirectUri, state, nonce) {
  const p = PROVIDERS[provider];
  const url = new URL(p.authorize);
  const all = { ...p.params, client_id: env[p.client], redirect_uri: redirectUri, response_mode: "form_post", state, nonce };
  for (const [key, value] of Object.entries(all)) url.searchParams.set(key, value);
  return url.toString();
}

const base64url = (text) =>
  Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const decodePart = (text) => JSON.parse(new TextDecoder().decode(base64url(text)));
const encodePart = (value) => {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : new Uint8Array(value);
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

const cache = new Map(); // provider -> {at, keys}

/**
 * The provider's public keys. AUTH_TEST_KEYS stands in for them in tests, and only for a
 * server running on the tester's own machine.
 */
async function keysOf(env, provider, local, kid) {
  if (local && env.AUTH_TEST_KEYS) return JSON.parse(env.AUTH_TEST_KEYS).keys;
  const known = cache.get(provider);
  const fresh = known && Date.now() - known.at < 3600 * 1000;
  if (fresh && known.keys.some((k) => k.kid === kid)) return known.keys;
  if (known && Date.now() - known.at < 60 * 1000) return known.keys; // don't ask again at once
  const answer = await fetch(PROVIDERS[provider].keys);
  if (!answer.ok) throw new Error("no keys");
  const keys = (await answer.json()).keys;
  cache.set(provider, { at: Date.now(), keys });
  return keys;
}

/** The account's number at the provider, or null if the token isn't a good one for us. */
export async function verifyIdToken(env, provider, token, nonce, local = false) {
  try {
    const [head, body, signature, extra] = String(token).split(".");
    if (!signature || extra !== undefined) return null;
    const header = decodePart(head);
    if (header.alg !== "RS256") return null;
    const jwk = (await keysOf(env, provider, local, header.kid)).find((k) => k.kid === header.kid);
    if (!jwk) return null;
    const key = await crypto.subtle.importKey("jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
    const signed = new TextEncoder().encode(`${head}.${body}`);
    if (!(await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, base64url(signature), signed))) return null;
    const claims = decodePart(body);
    const p = PROVIDERS[provider];
    const now = Date.now() / 1000;
    if (!p.issuers.includes(claims.iss) || claims.aud !== env[p.client]) return null;
    if (!(claims.exp > now - 60) || claims.nonce !== nonce) return null;
    return typeof claims.sub === "string" && claims.sub ? claims.sub : null;
  } catch {
    return null;
  }
}

const appleKeys = (env) => Boolean(env.APPLE_TEAM_ID && env.APPLE_KEY_ID && env.APPLE_PRIVATE_KEY);

async function appleClientSecret(env) {
  const pem = env.APPLE_PRIVATE_KEY.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const key = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const now = Math.floor(Date.now() / 1000);
  const head = encodePart(JSON.stringify({ alg: "ES256", kid: env.APPLE_KEY_ID }));
  const body = encodePart(JSON.stringify({
    iss: env.APPLE_TEAM_ID, iat: now, exp: now + 300, aud: "https://appleid.apple.com", sub: env.APPLE_CLIENT_ID,
  }));
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${head}.${body}`));
  return `${head}.${body}.${encodePart(signature)}`;
}

async function applePost(env, path, fields) {
  const form = new URLSearchParams({ client_id: env.APPLE_CLIENT_ID, client_secret: await appleClientSecret(env), ...fields });
  return fetch(`https://appleid.apple.com/auth/${path}`, {
    method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: form.toString(),
  });
}

/** The token that can later be revoked, or null (no key set up, or Apple refused). */
export async function appleExchange(env, code, redirectUri) {
  if (!appleKeys(env) || !code) return null;
  try {
    const answer = await applePost(env, "token", { code, grant_type: "authorization_code", redirect_uri: redirectUri });
    return answer.ok ? ((await answer.json()).refresh_token ?? null) : null;
  } catch {
    return null;
  }
}

export async function appleRevoke(env, token) {
  if (!appleKeys(env) || !token) return false;
  try {
    return (await applePost(env, "revoke", { token, token_type_hint: "refresh_token" })).ok;
  } catch {
    return false;
  }
}
