// The few web pages the server shows: the end of a sign-in, the privacy policy, a contact page
// (the app stores ask for both) and the owner's list of reports.

const escape = (text) => String(text).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

const NO_STORE = { "content-type": "text/html; charset=utf-8", "cache-control": "no-store", "referrer-policy": "no-referrer" };

function page(title, body, status = 200, script = "") {
  const nonce = [...crypto.getRandomValues(new Uint8Array(12))].map((b) => b.toString(16)).join("");
  const csp = `default-src 'none'; style-src 'unsafe-inline'; connect-src 'self'; script-src 'nonce-${nonce}'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`;
  return new Response(`<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>${escape(title)}</title>
<style>body{font:17px/1.5 system-ui,sans-serif;background:#f2ead7;color:#2f3a2c;max-width:34em;margin:0 auto;padding:24px}
h1{font:600 26px/1.3 Georgia,serif}h2{font:600 19px/1.3 Georgia,serif}.digits{font:700 44px/1 monospace;letter-spacing:8px}
button,input{font:inherit;padding:8px 12px;margin:4px 4px 4px 0}li{margin:12px 0}</style></head>
<body><h1>${escape(title)}</h1>${body}${script ? `<script nonce="${nonce}">${script}</script>` : ""}</body></html>`,
  { status, headers: { ...NO_STORE, "content-security-policy": csp } });
}

export const signedIn = (digits) => page("Almost there",
  `<p>Type this number into Shared Garden:</p><p class="digits">${escape(digits)}</p>
<p>Type it only into your own app. Never send it to anyone: whoever has it could use your account.</p>`);

export const signInFailed = (status) => page("Sign-in didn't finish",
  "<p>Go back to Shared Garden and try again.</p>", status);

/** The same words as store/privacy-policy.md (a test keeps them alike). */
export const PRIVACY = [
  ["", "Shared Garden has no ads and no analytics, and does not ask for your email, real name, location, contacts or photos. You can play without an account."],
  ["What stays on your phone", "Your settings, lesson progress, puzzle streak, match history and unfinished match are stored only on your phone. Uninstalling the app deletes them."],
  ["What you choose to share", "When you share a result or a clip, the app hands it to your phone's share sheet. It goes only where you send it."],
  ["Friend matches", "If you play a friend online, the app sends our match server a random key your phone makes for that match (the server keeps only a hash of it), the match code, your plantings, and whether someone resigned or asked for a rematch. A code nobody joins is deleted after 14 days, and a match nobody touches for 60 days."],
  ["Accounts, only if you sign in", "You can sign in with Google or Apple to be found by a name. We ask them only to confirm who you are. The server keeps a hash of the account number they give us, the gardener name you choose, the players you blocked or reported, and invites not yet answered (deleted after 14 days). With Apple it may also keep a token used only to disconnect Apple when you delete your account. Other players see your gardener name and nothing else."],
  ["Deleting your account", "In the app, open Your gardener and choose Delete account. This removes your name, sign-ins, invites, blocks and reports at once. If an account was banned for abuse, we keep the hash of its account number so it stays banned."],
  ["Limits against abuse", "The server uses your internet address for a moment to limit how often it can be called. It is held in memory and not written down. The server runs on Cloudflare, which, like any web host, sees the internet address your phone connects from."],
  ["Your turn notices", "If you switch them on, your phone asks the match server now and then whether it is your turn. No notification service of ours or anyone else's is used."],
  ["Children", "Shared Garden is not directed at children under 13, and accounts are not meant for them."],
];

const contactLine = (contact) => contact
  ? `<p>Contact: ${escape(contact)}</p>`
  : "<p>Contact: not set yet.</p>";

export const privacy = (contact) => page("Shared Garden: privacy policy",
  PRIVACY.map(([title, text]) => `${title ? `<h2>${escape(title)}</h2>` : ""}<p>${escape(text)}</p>`).join("") +
  `<h2>Contact</h2>${contactLine(contact)}`);

export const support = (contact) => page("Shared Garden: help",
  `<p>Questions, problems, or a player or name you want to report: write to us. Reports made in the app are
looked at within a day.</p>${contactLine(contact)}<p>To delete your account, open the app, then Your gardener,
then Delete account. If you no longer have the app, write to us.</p><p><a href="/privacy">Privacy policy</a></p>`);

export const admin = () => page("Reports", `<p><input id="key" type="password" placeholder="Admin key" autocomplete="off">
<button id="load">Show reports</button></p><p id="said"></p><ul id="list"></ul>`, 200, `
const list = document.getElementById("list"), said = document.getElementById("said"), key = document.getElementById("key");
async function call(path, body) {
  const answer = await fetch(path, { method: body ? "POST" : "GET", headers: { authorization: "Bearer " + key.value },
    body: body ? JSON.stringify(body) : undefined });
  if (!answer.ok) { said.textContent = "Refused (" + answer.status + ")"; list.textContent = ""; return; }
  show((await answer.json()).reports);
}
function show(reports) {
  said.textContent = reports.length ? "" : "No open reports.";
  list.textContent = "";
  for (const r of reports) {
    const li = document.createElement("li");
    li.textContent = r.name + " (now " + (r.now || "no name") + "): " + r.reason + ", " + new Date(r.created).toISOString().slice(0, 10) + " ";
    for (const [action, label] of [["rename", "Remove name"], ["ban", "Ban"], ["dismiss", "Dismiss"]]) {
      const b = document.createElement("button");
      b.textContent = label;
      b.onclick = () => call("/v1/admin/act", { id: r.id, action });
      li.append(b);
    }
    list.append(li);
  }
}
document.getElementById("load").onclick = () => call("/v1/admin/reports");
`);
