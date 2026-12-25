# Shared Garden: handoff

Everything a new developer or agent needs to finish the app. It stands alone: you do not need any
earlier chat or document. Read [INTERFACES.md](INTERFACES.md) next (how the parts plug together
and who owns which folder).

**Keep this file true: update "State" and "What remains" after every merge.**

## Rules for working here

- The repository is **public**. Put nothing personal in it: no names, addresses, emails, keys or
  notes about people, in files, commit messages or screen pictures.
- All work goes to the branch `shared-garden`. **Do not merge into `main`.**
- Anything that costs money, opens an account, accepts terms, deploys a server or publishes to a
  store needs the owner's own yes, or is theirs to do (see "Only the owner can do").

## State (25 December 2026, after joining the look and the bug fixes)

| Part | Where | State |
| --- | --- | --- |
| Foundation: engine, interfaces, tests, Android build | `shared-garden` | Done |
| Board and planting, forecast | `shared-garden` (PR #1) | Joined |
| Season turn (animation, sounds, vibration) | `shared-garden` (PR #2) | Joined |
| Art (pieces, theme, fonts, icon) | `shared-garden` (PR #3) | Joined |
| Friend matches (server + app) | `shared-garden` (PR #4) | Joined; switched off until the server is live (below) |
| Neighbours (five computer opponents) | `shared-garden` (PR #6) | Joined; no phone has timed them |
| Lessons (First Spring) | `shared-garden` (PR #5) | Joined; no person has timed them |
| Shell (home, ladder, almanac, settings, one-file translation) | `shared-garden` (PR #7) | Joined |
| Daily Garden (365 checked puzzles, streak, share card) | `shared-garden` (PR #9) | Joined; nobody has judged how hard the puzzles are |
| Replay (step through, season clip, share sheet) | `shared-garden` (PR #8) | Joined; share sheet seen on an emulator only |
| Graphics polish (field-guide look, heavier season turn and planting sound) | `shared-garden` (PRs #13, #14) | Joined; sounds never listened to |
| Bug hunt (saving, Back, small phones, neighbours, whole-match tests) | `shared-garden` (PRs #10, #11, #15, #16, #17) | Joined |
| Added to the scope: iPhone and App Store, sign-in (Google and Apple) with player search by name | their own `sg/*` branches and pull requests | Being built elsewhere; join each when green. A missing branch means build it |
| Store package | `store/` | Draft: texts, privacy policy, icon, feature graphic. Screenshots to add |
| Join and test | | Not started |

The APK builds, and opens on an Android 14 emulator to the home screen. The join also added: an
unfinished match on this phone is kept when you leave it (home shows "Continue match"), adaptive launcher icon layers, and a Rematch button after friend
matches. Nobody has tried the app on a real phone.

## iPhone (branch `sg/ios`, to be joined)

Everything is in `ios/` (owner steps: `ios/README.md`; App Store texts and checks: `ios/store/`)
and two workflows, `shared-garden-ios*.yml`. Also touched: `replay/share.gd` (iPhone share
sheet), `shell/settings.gd` and `text/en/shell.json` (privacy policy button, licences, "Version"
instead of "Test version").

- When adding data the app sends anywhere, update `ios/privacy.py`, `ios/store/privacy-answers.md`
  and `store/privacy-policy.md` together.
- New non-resource files the game reads go in the Android preset's `include_filter`; the iPhone
  build copies it.
- After `sg/online-hardening` is joined too: in `online/account_screen.gd` the sign-in page
  should open with `Share.web_page(url)` rather than `OS.shell_open(url)` (Apple expects sign-in
  pages to open inside the app).
- iPhone screen pictures: branch `sg/ios-screens`. A commit on `shared-garden` or `sg/ios` makes
  new ones.

## What remains, in order

1. Merge the pull requests for the added scope as they turn green, then check the screens.
2. Join and test: every screen looked at, fixes, every "Done when" met.
3. Finish the store package (`store/README.md`).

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
| Lessons ("First Spring") | `lessons/` | four short playable lessons: shade; hive and rose; mint and lettuce; season scoring | finished in under 3 minutes; a new player needs no other help |
| Daily Garden | `daily/` | one puzzle a day, the same for everyone ("3 plantings left, win this bed"), streak, spoiler-free share card | a year (365) of puzzles ships inside the app, each solution checked by computer; works with no connection |
| Shell | `shell/` | home, neighbour ladder, new match, almanac (win record, neighbours beaten, puzzle streak), settings (sound, vibration, reduced motion) | every part here is reachable; playable with sound off and in grayscale; almanac survives a restart; all words in `text/en/` |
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

- Screens: home, match, result, neighbour ladder (new match), daily, friends (invite code),
  lessons, almanac, settings, replay.
- A turn screen shows both scores, the planting order, the bed, the seed tray and the warnings.
- Look: a printed field guide. A few flat inks on warm paper, bold plant shapes, shade as blue
  lines over the soil, dark and light pots to show who planted what. Calm and adult.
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
- Commit message `[screens]`: screen pictures on any branch. `[smoke]`: also install and open the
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

- Not tried on a real phone: look, sounds, vibration, launcher icon, safe areas, Back button.
- No "your turn" notification in friend matches: a player sees the friend's move on opening the app.
- Godot's renderer needs more shader uniforms than the minimum a phone must offer. The old
  SwiftShader emulator renderer showed a blank screen for that reason (CI uses ANGLE now). Real
  phones usually offer far more, but try an old cheap one before release.
- The share sheet and clip export have no built-in Godot support (see INTERFACES.md).
- The debug signing key lives in the CI cache. If it is lost, the old test app must be removed
  before a new one installs. A store release needs its own upload key, kept by the owner.
- Only 64-bit ARM phones are built for. App id `app.sharedgarden.game` can change until the first
  store upload.
- Unproven: that it is fun (needs real testers: do they play a third match, are they back after a
  week?). Mint can cover half the bed; lettuce withers very often; new players may find shade,
  spread and checks a lot at once.

## Only the owner can do

- Try the APK on their Android phone and say what feels wrong.
- Friend matches online: put the server live (steps below).
- Sign-in: create the Google and Apple developer credentials the sign-in pull request asks for
  (accounts and their terms are the owner's).
- iPhone: join the Apple Developer Program ($99 a year), then the steps in `ios/README.md`.
- Publish on Google Play: developer account with identity check; new personal accounts need 12
  testers who stay in for 14 days before public release, then a review.

## Leftovers

The branch `sg/screens-shell` was a temporary set of screen pictures and can be deleted.

## Going live with friend matches

The server is written and tested in CI, never deployed. It needs a free Cloudflare account made
by the owner (accepting Cloudflare's terms is theirs). Then one of these:

- **In the browser:** Cloudflare dashboard, Workers & Pages, Create application, Import a
  repository, connect GitHub and pick this repository. Keep the name `shared-garden` (it must match
  `server/wrangler.toml`), set the root directory to `shared-garden/server` and the production
  branch to `shared-garden`, then Save and Deploy. Not tried yet.
- **From a computer with Node 22 or newer**, in `shared-garden/server/`:
  `npx wrangler@4.177.0 login`, then `npx wrangler@4.177.0 deploy`.

Then:

1. The address looks like `https://shared-garden.<account>.workers.dev`. Open `<address>/v1/health`;
   it should answer `ok`.
2. Put the address in `shared-garden/online/config.gd` (`SERVER_URL`), push to `shared-garden`, and
   install the new APK on two phones.
3. Play one match across both, including a rematch.

The store's privacy policy must mention the server. It keeps no names or accounts (details in
`server/README.md`).
