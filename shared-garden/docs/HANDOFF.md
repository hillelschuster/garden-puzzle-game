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

## State (25 December 2026, before the first join)

| Part | Where | State |
| --- | --- | --- |
| Foundation: engine, interfaces, tests, Android build | `shared-garden` | Done. APK installs and opens on an Android 14 emulator |
| Board and planting, forecast | branch `sg/board`, PR #1 | Built, tests green, not merged |
| Season turn (animation, sounds, vibration) | branch `sg/season-turn`, PR #2 | Built, tests green, not merged |
| Art (pieces, theme, fonts, icon) | branch `sg/art`, PR #3 | Built, tests green, not merged |
| Friend matches (server + app) | branch `sg/online` | In progress, do not merge until its tests are green |
| Neighbours (five computer opponents) | branch `sg/neighbours` when pushed | In progress. Today they move at random |
| Lessons, Daily Garden, Shell, Replay | placeholders | Not started |
| Join and test, Store package | | Not started |

Nobody has tried the app on a real phone, and nobody has looked at the screens yet.

## What remains, in order

1. Merge PRs #1, #2, #3 into `shared-garden`. Then fix: adaptive launcher icons in
   `export_presets.cfg`; the phone's Back button silently drops an unfinished match.
2. Merge Neighbours and Online when green.
3. Build Lessons, Daily Garden, Shell and Replay.
4. Join and test: every screen looked at, fixes, every "Done when" met.
5. Store package.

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

Not in version 1: ranked ladder, matching with strangers, purchases, extra plants or boards, a
desktop edition.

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
- One serif and one sans, one set of controls; no engine-default control on any screen.
- Every planting moves, makes a soft sound and vibrates briefly. Every tap answers at once.
- The season turn is the signature moment: mint creeps, shade falls, plants bloom or droop.
- Garden sounds only (soil, water, bees, a chime at the season turn). Music off by default.
- Rules are shown on the board and taught by playing, not by walls of text.
- English first, all on-screen words in `text/en/*.json` so other languages can follow.
- "Shared Garden" is a working title; the name is not checked against stores or trademarks.

## Build and test

- Godot 4.7.2. GitHub Actions (`.github/workflows/shared-garden.yml`) tests every push that touches
  `shared-garden/`, and builds the APK on the `shared-garden` branch.
- APK: Actions tab, latest "Shared Garden" run on `shared-garden`, artifact `shared-garden-apk`
  (kept 5 days; push again for a fresh one). Unzip on the phone and open the `.apk`.
- Commit message `[screens]`: screen pictures on any branch. `[smoke]`: also install and open the
  APK on an emulator.
- With Godot installed: `cd shared-garden && tools/ci/test.sh`, `tools/ci/screenshots.sh`.
- Without it: `pip install gdtoolkit` then `gdparse <files>` checks syntax; read CI failures from
  the check-run annotations (see INTERFACES.md). `python3 reference/gen_fixtures.py out.jsonl`
  checks the Python rules.

## Known gaps and risks

- Not tried on a real phone: look, sounds, vibration, launcher icon, safe areas.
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
- Friend matches online: make a free Cloudflare account and deploy the server
  (`server/README.md`, once `sg/online` is merged), then put its address in `online/config.gd`.
  Until then friend matches are off in the build.
- Publish on Google Play: developer account with identity check; new personal accounts need 12
  testers who stay in for 14 days before public release, then a review.
- iPhone later: Apple Developer Program.
