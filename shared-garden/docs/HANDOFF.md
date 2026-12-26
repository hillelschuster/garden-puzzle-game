# Shared Garden: handoff

Everything a new developer or agent needs to finish the app. It stands alone: you do not need any
earlier chat or document. Read [INTERFACES.md](INTERFACES.md) next (how the parts plug together
and who owns which folder).

**Keep this file true: update "State" and "What remains" after every merge.**

## Rules for working here

- The repository is **public**. Put nothing personal in it: no names, addresses, emails, keys or
  notes about people, in files, commit messages or screen pictures. The one exception is the public
  support address, `support@playroundel.com`.
- All work goes to the branch `shared-garden`. **Do not merge into `main`.**
- Anything that costs money, opens an account, accepts terms, deploys a server or publishes to a
  store needs the owner's own yes, or is theirs to do (see "Only the owner can do").

## State (26 December 2026, everything joined and reviewed)

| Part | Where | State |
| --- | --- | --- |
| Foundation: engine, interfaces, tests, Android build | `shared-garden` | Done |
| Board and planting, forecast | `shared-garden` (PR #1) | Joined |
| Season turn (animation, sounds, vibration) | `shared-garden` (PR #2) | Joined |
| Art (pieces, theme, fonts, icon) | `shared-garden` (PR #3) | Joined |
| Friend matches (server + app) | `shared-garden` (PR #4) | Live since 26 Dec 2026 (below) |
| Neighbours (five computer opponents) | `shared-garden` (PR #6) | Joined; no phone has timed them |
| Tutorial ("How to play") | `shared-garden` (PR #5) | Joined; no person has timed them |
| Shell (home, ladder, almanac, settings, one-file translation) | `shared-garden` (PR #7) | Joined |
| Daily Garden (365 checked puzzles, streak, share card) | `shared-garden` (PR #9) | Joined; nobody has judged how hard the puzzles are |
| Replay (step through, season clip, share sheet) | `shared-garden` (PR #8) | Joined; share sheet seen on an emulator only |
| Graphics polish (field-guide look, heavier season turn and planting sound) | `shared-garden` (PRs #13, #14, #19: painted icons and light effects) | Joined; sounds never listened to, effects only seen as stills |
| Bug hunt (saving, Back, small phones, neighbours, whole-match tests) | `shared-garden` (PRs #10, #11, #15 to #18) | Joined |
| Online hardening: offline states, limits, rematch and resign, "your turn" notice (Android), optional Google and Apple sign-in, names, search, invites, block, report, delete | `shared-garden` (PR #20) | Joined; all online parts off until the owner sets them up (`server/DEPLOY.md`) |
| Rewards (20 stars, unlockable pot trims and bed frames, Collection screen) | `shared-garden` (PR #22) | Joined; animations only seen as stills |
| New English text and a nine-step tutorial ("How to play") | `shared-garden` (PR #23) | Joined; no new player has tried it. Wording rules: `docs/WRITING.md` |
| iPhone and App Store (build, share sheet, signed upload, store texts) | `shared-garden` | Joined; runs in Apple's simulator in CI, never on a real iPhone, upload never run with real keys |
| Visual upgrade (painted garden, `docs/LOOK.md`) | `shared-garden` (PR #25) | Joined; not tried on a phone |
| Store package | `store/` | Texts, eight screenshots per store, icon, feature graphic, privacy policy draft. Nothing uploaded |
| Join and test | all | Every screen looked at in CI pictures (new look). See "Done when, checked" |

The APK builds, and opens on an Android 14 emulator to the home screen. The join also added: an
unfinished match on this phone is kept when you leave it (home shows "Continue game"), adaptive launcher icon layers, and a Rematch button after friend
matches. The owner tried the Android build on their phone (26 December) and said it looks good.

## iPhone

Everything is in `ios/` (owner steps: `ios/README.md`; App Store texts and checks: `ios/store/`)
and two workflows, `shared-garden-ios*.yml`. Also touched: `replay/share.gd` (iPhone share
sheet), `shell/settings.gd` and `text/en/shell.json` (privacy policy button, licences, "Version"
instead of "Test version").

- When adding data the app sends anywhere, update `ios/privacy.py`, `ios/store/privacy-answers.md`
  and `store/privacy-policy.md` together.
- New non-resource files the game reads go in the Android preset's `include_filter`; the iPhone
  build copies it.
- iPhone screen pictures: branch `sg/ios-screens`. A commit on `shared-garden` or `sg/ios` makes
  new ones.

### Publishing on the App Store (the owner's steps; full detail in `ios/README.md`)

1. Join the Apple Developer Program as an individual ($99 a year).
2. Register the bundle ID `app.sharedgarden.game` with Sign in with Apple, then create the app in
   App Store Connect.
3. Make an App Store Connect API key (Admin) and note the Key ID, Issuer ID and Team ID.
4. In this repository, make an environment `appstore` with yourself as required reviewer, limited
   to tags `ios-*` and branch `main`, and add the secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`,
   `ASC_ISSUER_ID` and `ASC_KEY_P8` there (not as repository secrets).
5. Publish a release with a new tag `ios-1` targeting `shared-garden`, approve the run of "Shared
   Garden iPhone upload", then test through TestFlight on a real iPhone.
6. In App Store Connect add the texts (`ios/store/listing.md`), screenshots, privacy answers, age
   rating and trader status, then submit for review. Nothing in the repository submits.

**Contact:** the privacy policy (dated 26 December 2026), `store/support.md`, the store texts and
Settings give `support@playroundel.com`. The app's Settings button opens the policy.

Before submitting, work through `ios/store/review-check.md`. The main blockers: internet play must
be live or its button hidden, and the app needs a try on a real iPhone.

## The owner's review of the first build (25 December 2026)

The app was tried and liked. Aim for **one polished version, in English**, before showing it again:

- **One painted style** for all plants and icons (the painted look is the one that was liked), a
  little richer, with light and shine effects. It must not look cheap.
- **Every word rewritten**: the tutorial was unclear and read as machine-written. All phrasing plain,
  natural and quick to understand; a new player should understand fast.
- **Reasons to play**: rewards, with shine.

Done when: every screen has been looked at, all art is in the one style, a new player gets through
the lessons without help, and no text reads stiff or generated.

## Done when, checked (26 December 2026)

Checked by CI tests or by looking at CI's screen pictures; no real phone was used.

- Met: rules match the reference; a full same-phone game plays; shade and death warnings are drawn;
  the season turn is under 3.4 s and can be skipped; plants and pots read in grayscale; computer
  opponents run from easy to hard and you choose who starts; two test copies finish a friend match;
  365 daily puzzles are checked and work offline; stats survive a restart; signed-in players can
  find each other (server tests); account deletion is in the app; the privacy policy says what an
  account stores; every screen has been looked at.
- Needs a person or a phone: planting and the lessons without help, in under 3 minutes; each
  opponent moving in under 2 s; two phones finishing a game over a day (needs the server); a clip
  sent from a real share sheet; sounds, vibration and animation feel; whether any text reads stiff
  to a new player.

## What remains, in order

1. A new player goes through the lessons with no help.
2. The owner's steps under "Only the owner can do" (server, store accounts,
   signed release builds).

The table below is what each part was built to.

| Part | Folder | What it holds | Done when |
| --- | --- | --- | --- |
| Rules engine | `engine/` | legal moves, turns, season resolution, scoring; no screen code | matches the reference on thousands of recorded games (done) |
| Board and planting | `board/` | 7x7 bed, seed tray, tap a seed, tap a plot, confirm, undo before confirm | a first-time player plants without reading anything; a full same-phone match plays |
| Forecast | `board/` | shade drawn on plots; plants that would wither today carry a warning | no death comes as a surprise |
| Season turn | `season_turn/` | mint spreads, checks resolve, points fly to each gardener | about 3 seconds, skippable, readable |
| Art | `art/` | six plants, pots, pond, icon | every plant is recognisable by shape alone, also in grayscale on a small phone |
| Neighbours | `neighbours/` | Beginner, Rose Grower, Mint Spreader, Shade Maker, Old Hand | each plays differently, each moves in under 2 s on a phone, the ladder goes from easy to hard, and you choose who goes first |
| Friend match | `online/`, `server/` | invite code, move when you like, rematch with sides swapped, resign | two phones finish a match over a day; two test copies finish one in CI |
| Same phone | `board/` | two players pass the phone | full match with no account |
| Tutorial ("How to play") | `lessons/` | nine short playable steps: goal, shade, hive and rose, mint and lettuce, compost | finished in under 3 minutes; a new player needs no other help |
| Daily Garden | `daily/` | one puzzle a day, the same for everyone ("3 plantings left, win this bed"), streak, spoiler-free share card | a year (365) of puzzles ships inside the app, each solution checked by computer; works with no connection |
| Shell | `shell/` | home, neighbour ladder, new match, Stats (win record, opponents beaten, puzzle streak; `almanac` in code), settings (sound, vibration, reduced motion) | every part here is reachable; playable with sound off and in grayscale; stats survive a restart; all words in `text/en/` |
| Replay | `replay/` | step through a match, export a short (about 10 s) season clip, the phone's share sheet (`Share`) | a clip can be sent from the share sheet |
| Join and test | all | integration and screen-by-screen review | no known crash, every "Done when" met |
| Store package | `store/` | icon, screenshots, description, privacy policy | ready for the owner to upload |

Added to version 1 after this table was written, at the owner's request: much better graphics
(keep the field-guide look), a release ready for Apple's App Store as well as Android, and
multiplayer over the internet with accounts (Google and Apple sign-in) and finding a player by
name. Done when: the iPhone build is made by CI, two signed-in players can find each other and
finish a match, a player can delete their account in the app, and the privacy policy says what an
account stores.

Still not in version 1: ranked ladder, purchases, extra plants or boards, a desktop edition.

## The game

Two gardeners share one bed. Every plant acts on whatever grows beside it, no matter who planted
it. Nothing is captured: you change a rival plant's light or neighbours, and at the end of the
season it lives or withers. No luck, nothing hidden. Higher score after four seasons wins.

The bed is 7x7 with a pond on one plot. Each gardener has the same 14 seeds and plants 12 of them
over the match. A turn is one seed on an empty or compost plot; with no such plot the turn passes.

| Plant | Seeds each | Points per season | Withers when | Effect on the 4 touching plots |
| --- | --- | --- | --- | --- |
| Rose | 2 | 3 | no beehive within 2 steps, or it is shaded | none |
| Lettuce | 2 | 2 | touching mint | none |
| Fern | 2 | 2 | not shaded | none |
| Sunflower | 3 | 1 | shaded by another sunflower | shades them |
| Mint | 3 | 0 | never | spreads each season; kills lettuce |
| Beehive | 2 | 0 | never | feeds roses (within 2 steps) |

- "Touching" means up, down, left or right. Ownership never matters for effects.
- Living plants score at the end of every season.
- Sunflowers are checked first; one that withers casts no shade that season. Then every other
  plant is checked at the same moment.
- A seed planted on compost (where a plant withered) skips its first check.
- Mint spreads by a fixed rule shown in advance: toward a rival's lettuce first, then toward the
  most rival plants. Nobody chooses. Exact order: `reference/rules.py`.
- Planting order per season is `ABBAAB` in seasons 1 and 3 and `BAABBA` in 2 and 4.
- The first gardener (A) starts with 1 point and wins ties, so there are no draws. Against a
  computer you choose your seat; a friend rematch swaps seats.

The numbers live in `engine/garden_config.gd` and are checked against `reference/`. Under these
rules strong computer players win about equally from both seats; do not change a rule without
changing `engine/`, `reference/` and the server together. If real players lose interest, the first
things to try are a 6x6 bed and three seasons, before new content.

## Screens and feel

- On screen the words are "game", "garden", "square", "die", "opponent" (`docs/WRITING.md`); code
  keeps "match", "bed", "plot", "wither", "neighbour".
- Screens: home, match, result, opponents (new match), daily, friends (invite code),
  tutorial, stats, settings, replay, account (sign-in), collection (rewards).
- A turn screen shows both scores, the planting order, the bed, the seed tray and the warnings.
- Look: a real garden painted by hand in soft afternoon light (`docs/LOOK.md`): a wooden bed of
  raised soil plots on warm paper, glazed dark and light pots, shade as a cool blue wash with
  brushed blue lines. Calm and adult.
- No ads, coins, pop-ups or waiting timers. Nothing interrupts a match.
- One serif (EB Garamond) and one sans (Inter), one type scale (`art/type.gd`), one set of controls; no
  engine-default control on any screen.
- Every planting moves, makes a soft sound and vibrates briefly. Every tap answers at once.
- The season turn is the signature moment: mint creeps, shade falls, plants bloom or droop.
- Garden sounds only (soil, water, bees, a chime at the season turn). Music off by default.
- Rules are shown on the board and taught by playing, not by walls of text.
- English first, all on-screen words in `text/en/*.json` so other languages can follow.
- "Shared Garden" is a working title; the name is not checked against stores or trademarks.

## Build and test

- `tests/review/test_screens.gd` fails any screen that does not fit 390x750.
- Godot 4.7.2. GitHub Actions (`.github/workflows/shared-garden.yml`) tests every push that touches
  `shared-garden/`, and builds the APK on the `shared-garden` branch.
- APK: Actions tab, latest "Shared Garden" run on `shared-garden`, artifact `shared-garden-apk`
  (kept 5 days; push again for a fresh one). Unzip on the phone and open the `.apk`.
- Commit message `[screens]`: screen pictures on any branch (other branches get them on
  `screens/<branch>`). `[smoke]`: also install and open the
  APK on an emulator.
- **Looking at the screens:** each build of `shared-garden` puts them on the branch `sg/screens`
  (replaced every time): `git fetch origin sg/screens`, then
  `git archive FETCH_HEAD | tar -x -C <empty folder>`. After a `[smoke]` commit it also holds the
  emulator's picture and log in `smoke/`.
- With Godot installed: `cd shared-garden && tools/ci/test.sh`, `tools/ci/screenshots.sh`.
- Without it: `pip install gdtoolkit` then `gdparse <files>` checks syntax; read CI failures from
  the check-run annotations (see INTERFACES.md). `python3 reference/gen_fixtures.py out.jsonl`
  checks the Python rules.

## Known gaps and risks

- Tried on one Android phone (look: good). Sounds, vibration, launcher icon, safe areas and the
  Back button have not been reported on. Never tried on a real iPhone.
- In one iPhone simulator run (before the last merges) the app stopped by itself after starting,
  with no crash report. Repeat starts did not show it again (`sg/ios-stress`), and the latest
  iPhone run passed. Watch for it on a real iPhone.
- The "your turn" notice is Android only, checks about every 15 minutes, and has been seen on an
  emulator only. Sign-in has been tried only with test keys, never with Google or Apple.
- Godot's renderer needs more shader uniforms than the minimum a phone must offer. The old
  SwiftShader emulator renderer showed a blank screen for that reason (CI uses ANGLE now). Real
  phones usually offer far more, but try an old cheap one before release.
- The share sheet and clip export have no built-in Godot support (see INTERFACES.md).
- The debug signing key lives in the CI cache. If it is lost, the old test app must be removed
  before a new one installs. A store release needs its own upload key, kept by the owner.
- The test APK is a debug Gradle build and much larger than a release build would be.
- Only 64-bit ARM phones are built for. App id `app.sharedgarden.game` can change until the first
  store upload.
- Unproven: that it is fun (needs real testers: do they play a third match, are they back after a
  week?). Mint can cover half the bed; lettuce withers very often; new players may find shade,
  spread and checks a lot at once.

## Only the owner can do

- Say what feels wrong on their own phone as they keep playing.
- Friend matches online and sign-in: the steps in `server/DEPLOY.md` (accounts, terms and keys
  are the owner's).
- To get the deploy button: merge pull request #12 (it targets `main`) after setting up the
  environment in `server/DEPLOY.md`.
- iPhone: the steps under "Publishing on the App Store" above.
- Publish on Google Play: developer account with identity check; new personal accounts need 12
  testers who stay in for 14 days before public release, then a review.

## Leftovers

Temporary branches can be deleted: `sg/store-shots`, `sg/screens-shell`, `sg/screens-daily` and
`screens/*`. Keep `sg/screens` and `sg/ios-screens`.
The merged `sg/*` work branches can go too. CI writes `sg/screens` and `sg/ios-screens`.

## What the server stores (for the store privacy answers)

Playing by code, not linked to any account: hashes of a random key per gardener per match, the
moves, who resigned or asked for a rematch. Deleted after 14 days if nobody joins, else 60 days
untouched.

Signed in, linked to the account: a hash of the Google or Apple account number, which of the two,
the chosen gardener name, whether it can be searched, sign-in sessions (hashed, 180 days unused),
invites with their match code (14 days), blocks, reports (with the reported name), and with Apple a
token kept only to revoke it on deletion. No email, real name or picture. IP addresses are used in
memory for limits and not written down. Name filter, report, block, contact and account deletion
(which revokes the Apple token when the owner's Apple key is set) are built.

iPhone sign-in needs only `GardenNative.open_url` from `ios/` (already called); no Apple
entitlement or native sign-in, because it is a web page and a six-digit number.

## Going live with friend matches

Live since 26 Dec 2026 at `https://shared-garden.playroundel.workers.dev`, on the owner's
Cloudflare account (free plan, SQLite Durable Objects). It was uploaded through the Cloudflare API
as one file bundled from `server/src/` with esbuild, with the bindings and migration of
`server/wrangler.toml` and `CONTACT` set to the support address. `online/config.gd` points at it,
so friend matches by code are on in every build. Sign-in by name stays off until the owner adds
Google (and Apple) keys, step 4 of [../server/DEPLOY.md](../server/DEPLOY.md).

Checks never call the live server (`tools/ci/test.sh` and `screenshots.sh` set
`SHARED_GARDEN_SERVER=off`). A commit with `[live]` in its message runs `tools/ci/live_check.sh`:
two copies play through the live server. After a change under `server/`, deploy again (the
workflow of PR #12 once its environment is set up, or the same API upload) and run `[live]`.

The Android APK is now a Gradle build (`notice/prepare_android.py` adds the "your turn" job). The
debug signing key sits in the Actions cache, which a pull request from a fork could read: a store
release needs its own key, kept by the owner.
