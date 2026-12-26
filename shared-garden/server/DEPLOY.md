# Putting friend matches live

Done on 26 Dec 2026: the server runs at `https://shared-garden.playroundel.workers.dev` and the app
points at it (see "Going live with friend matches" in `docs/HANDOFF.md`). Sections 1 to 3 below are
for deploying again from GitHub; section 4 (sign-in by name) is still to do.

Everything here is free except Apple's part, and all of it can be done in a phone's browser.
The accounts, their terms and the keys are yours. Never paste a token or key into a chat, an
issue or a file in this repository: it is public.

## 1. Cloudflare (runs the server)

1. Sign up at <https://dash.cloudflare.com/sign-up> and confirm your email.
2. Open **Workers & Pages**. Next to **Your subdomain**, check the word Cloudflare chose. It is
   part of your server's public address and will be visible in this repository, so if it holds
   your name or email, press **Change** first.
3. On the same page, under **Account Details**, copy the **Account ID**.
4. Create an API token from the **Edit Cloudflare Workers** template (dashboard, **Account API
   tokens**, **Create Token**; limit it to your one account). Copy it; it is shown once.

## 2. GitHub (holds the two secrets)

1. In this repository: **Settings**, **Environments**, **New environment**, name it `cloudflare`.
2. In it, tick **Required reviewers**, add yourself and leave "Prevent self-review" unticked.
   Under **Deployment branches and tags** choose **Selected branches** and add `main`.
3. Still in it, **Add environment secret** twice: `CLOUDFLARE_API_TOKEN` (the token) and
   `CLOUDFLARE_ACCOUNT_ID` (the ID).

With this, no other branch and no pull request can read the secrets, and nothing uses them until
you approve that run.

## 3. Deploy

1. Merge the pull request that adds **Deploy game server** to `main` (it is one file). GitHub only
   shows the Run button for workflows on `main`.
2. **Actions**, **Deploy game server**, **Run workflow**, then **Review deployments** and approve.
3. When it is green, its summary shows the address, `https://shared-garden.<subdomain>.workers.dev`.
4. Put that address in `shared-garden/online/config.gd` (`SERVER_URL`), push to `shared-garden`
   and install the new APK. (Or give the address to whoever builds for you.)

Friend matches by code work now. Run the workflow again after any change under `server/`.

## 4. Sign-in and names (optional)

Without this, the app hides sign-in and plays by code. Values go in Cloudflare: **Workers &
Pages**, **shared-garden**, **Settings**, **Variables and Secrets**, **Add**, then **Deploy**.
Deploys keep them. Below, `ADDRESS` is your server's address.

| Name | Type | What |
| --- | --- | --- |
| `CONTACT` | Text | `support@playroundel.com`; shown in the app and on `ADDRESS/support` |
| `ADMIN_KEY` | Secret | A password you make up, 16 characters or more, for reading reports |
| `GOOGLE_CLIENT_ID` | Text | From Google, below |
| `APPLE_CLIENT_ID` | Text | The Services ID from Apple, below |
| `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` | Secret | From Apple, below |

**Google** (free), at <https://console.cloud.google.com>:

1. Make a project. Open **Google Auth Platform**, **Get started**: app name Shared Garden,
   audience **External**, your contact email.
2. **Branding**: privacy policy `ADDRESS/privacy`, home page `ADDRESS/support`, authorised domain
   `<subdomain>.workers.dev`.
3. **Audience**: **Publish app**. The app asks only who you are, not for email or profile.
4. **Clients**, **Create client**, **Web application**. Authorised redirect URI:
   `ADDRESS/v1/auth/callback/google`. Copy the **Client ID**. No client secret is needed.

**Apple** (needs the Apple Developer Program, US$99 a year), in **Certificates, Identifiers &
Profiles**:

1. **Identifiers**: the app ID `app.sharedgarden.game` with **Sign in with Apple** ticked.
2. **Identifiers**: a **Services ID** such as `app.sharedgarden.signin`. Configure Sign in with
   Apple: primary app ID above, domain `shared-garden.<subdomain>.workers.dev`, return URL
   `ADDRESS/v1/auth/callback/apple`. The Services ID is `APPLE_CLIENT_ID`.
3. **Keys**: a key with **Sign in with Apple**. Download the `.p8` file (offered once) and paste
   its whole text as `APPLE_PRIVATE_KEY`; the key's ID is `APPLE_KEY_ID`; your **Team ID** is on
   the membership page. These three let an account deletion also disconnect Apple, which Apple
   requires.

Check `ADDRESS/v1/health`: `sign_in` lists what is on.

## Reports

Open `ADDRESS/admin`, type your `ADMIN_KEY`, and remove a name, ban or dismiss. Look daily once
people you don't know play: Apple expects a report to be acted on within a day. A name that three
players report comes down by itself.

## Before the App Store

- Sign-in opens a web page and ends with six digits typed into the app. On iPhone, Apple expects
  that page inside the app: the iPhone build (`ios/`) provides it, and it needs trying on a phone.
- "Your turn" notices are Android only. iPhone would need Apple's push service.
- The privacy answers in App Store Connect: an identifier and a chosen name, for app
  functionality, linked to the user, no tracking. Declare that players see each other's names.
