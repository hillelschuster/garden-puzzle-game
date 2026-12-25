// Small things the server's files share.
export const json = (data, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

export const refuse = (status, error) => json({ error }, status);

export const toHex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");

export const randomHex = (bytes) => toHex(crypto.getRandomValues(new Uint8Array(bytes)));

export async function hash(text) {
  return toHex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
}

const MINUTE_MS = 60 * 1000;

/** Fixed windows, in memory only: true once `who` has asked more than `limit` times in one. */
export function over(counts, who, limit, windowMs = MINUTE_MS, now = Date.now()) {
  if (counts.size > 10000) counts.clear();
  let entry = counts.get(who);
  if (!entry || now - entry.start >= windowMs) counts.set(who, (entry = { start: now, count: 0 }));
  entry.count += 1;
  return entry.count > limit;
}
