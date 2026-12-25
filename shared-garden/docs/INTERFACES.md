# Shared Garden: interfaces and ownership

The design (rules, screens, look, "done when" for each block) is the document
"Shared Garden: game basis". This file says how the parts plug into each other.

## Branches

- `shared-garden` is the integration branch. `main` is not used by the build.
- Each block works on `sg/<block>` cut from `shared-garden`. When its tests are green:
  `git pull --rebase origin shared-garden`, then push to `shared-garden` (fast-forward only).
- Change only your own folders. If you need a change in someone else's file, ask for it;
  small additions to `core/` are fine if they break no existing call, and are listed in the commit message.

## Who owns what

| Folder | Block (wave) | Holds |
| --- | --- | --- |
| `engine/`, `core/`, `reference/`, `tests/engine/`, `tools/`, `project.godot`, `export_presets.cfg`, `.github/` | Foundation (0), later Join and test (3) | rules, plumbing, build |
| `board/`, `text/en/board.json`, `tests/board/` | Board (1) | `BoardView`, match screen, result screen, seed tray, forecast |
| `season_turn/`, `text/en/season.json`, `tests/season_turn/` | Season turn (1) | `SeasonAnimator`, `Feedback`, sounds, vibration |
| `art/`, `icon.svg`, `text/en/art.json` | Art (1) | `Palette`, `PlantArt`, `UiTheme`, fonts, icon |
| `neighbours/`, `text/en/neighbours.json`, `tests/neighbours/` | Neighbours (1) | five computer opponents |
| `online/`, `server/`, `notice/`, `text/en/online.json`, `text/en/account.json`, `tests/online/` | Online (1) | invite codes, `friends` and `account` screens, server, Android "your turn" job |
| `lessons/`, `text/en/lessons.json`, `tests/lessons/` | Lessons (2) | First Spring |
| `daily/`, `text/en/daily.json`, `tests/daily/` | Daily Garden (2) | puzzles, streak, share card |
| `shell/`, `text/en/shell.json`, `tests/shell/` | Shell (2) | home, neighbour ladder, almanac, settings |
| `replay/`, `text/en/replay.json`, `tests/replay/` | Replay (2) | replay screen, season clip, `Share` |
| `rewards/`, `text/en/rewards.json`, `tests/rewards/` | Rewards | stars, unlockable looks, the celebration and the `collection` screen. Looks only change drawing; `Looks.dress(seats)` says whose pots wear a trim |
| `store/` | Store package (3) | listing text, pictures, privacy policy |

## The engine (read, don't change)

`engine/` has no screen code. Kinds, reasons and move numbers are in `garden.gd`.

- A **move** is one int, `(plant - 1) * 49 + cell`, or `Garden.SKIP`. Cells are `row * 7 + column`.
  Use `Garden.move / move_plant / move_cell`.
- `GardenState.new_game(config)`, `clone()`, `to_move()`, `legal_moves()`, `is_legal(m)`,
  `apply(m, with_report)`, `forecast()`, `shaded_cells()`, `seeds_left(player, plant)`,
  `is_over()`, `winner()`, and the arrays `kind`, `owner`, `compost`, `exempt`, `score`.
- `apply(m, true)` returns a `SeasonReport` when the planting ended a season: mint spreads,
  withered sunflowers, other withered plants with a reason each, points per plant, the position
  before and after. Nothing outside `engine/` works out rules again.
- `resolved()` is the cheap form for computer players: a copy with the season ended, no report.
- `forecast()` is the same report for "if the season ended now" (includes the mint that would
  spread). Warnings and the mint preview come from it.
- Positions for lessons and puzzles: `GardenState.from_dict({"cells": "<49 characters>", ...})`,
  format in `cells_string()`.
- `GardenConfig` holds the board size, seasons, stock, points and turn order, so a smaller bed
  can be tried later without code changes in the engine.

Bots: `clone()` + `apply(m)` without a report is the cheap path. Each move must take under
2 seconds on a phone, so search on a `Thread`. Python tools can use `reference/rules.py`
(plus `RECOMMENDED` from `gen_fixtures.py`): CI keeps it identical to `engine/`.

## A match

- `MatchRecord`: config, optional start position, two seats, moves, meta. `state_at(n)`,
  `to_json()`, `from_json()`. Everything that stores or sends a match uses it.
- `MatchController` runs it. The screen passes itself as presenter and may define
  `present_planting(player, move, state)` and `present_season(report)`; both may await.
  Signals: `turn_started`, `planted`, `season_turned`, `match_ended`.
- `Gardener` is a seat: `request_move(state)` answered by `move_chosen(move)`, `notify_move`, `cancel`.
  Seats are dictionaries made by `Gardeners.create`: `{"type": "human"}`,
  `{"type": "bot", "id": <neighbours.gd LADDER>}`, `{"type": "remote", ...}` (Online defines the rest).
- Skipped turns (no free plot) are applied by the controller itself.
- Resign, rematch with sides swapped, and undo-before-confirm live in the screens (Online, Board);
  a move reaches the controller only once confirmed.

## Screens and shared services

- `App.goto(screen, params)` and `App.back()`; names and files are in `core/screens.gd`.
  A screen's root may define `open(params)`. `match` takes `{"record"}` or `{"seats"}`;
  `result` and `replay` take `{"record"}`.
- Build interfaces in code. Keep `.tscn` files to a root node and its script.
- `BoardView` (used by match, replay, lessons, daily): `show_state`, `set_warnings`,
  `set_highlight`, `cell_rect(cell)`, signal `cell_tapped(cell)`.
- `SeasonAnimator`: `await play(view, report)`, `skip()`, signal `score_landed`.
- `PlantArt.draw_soil / draw_compost / draw_pond / draw_shade / draw_pot / draw_plant / draw_warning`,
  `Palette.*`, `UiTheme.build()`.
- `Feedback.play(&"plant")`, events listed in `season_turn/feedback.gd`.
- `Save.get_value / set_value(section, key)`: sections `settings` (`sound`, `vibration`,
  `reduced_motion`, `music`), `daily`, `lessons`, `online`, `account`, `rewards`. Finished matches:
  `Save.add_finished_match(record, winner)` (the match screen calls it) and `Save.finished_matches()`.
- `Strings.t("file.key", {"name": value})` reads `text/en/<file>.json`. No words on screen are
  written in code. Another language can be one file, `text/<language>/all.json` with keys
  `file.key`: `python3 shell/make_translation.py he` writes it, ready to translate. A phone set to
  that language then uses it; missing words stay English. (Right-to-left layout is not checked.)
- The almanac reads the Daily Garden's streak from Save section `daily`: `streak` (days in a row),
  `best` (longest), `last_solved` (`"YYYY-MM-DD"`, local date of the last solved puzzle).
- `Share.text / Share.file` (Replay implements; Daily uses).

## Tests and builds

This workspace cannot download Godot or the Android tools, so GitHub builds and tests.

**The repository is public.** Put nothing personal in it: no names, addresses, emails, keys or
notes about people, in files, commit messages or screen pictures.

- Add `tests/<block>/test_*.gd` extending `TestCase`; methods named `test_*` run.
  An error message from any script fails the run.
- Failures show as annotations on the commit's check run:
  `gh api repos/<owner>/<repo>/commits/<sha>/check-runs`, then
  `gh api repos/<owner>/<repo>/check-runs/<id>/annotations`.
- Check syntax before pushing: `pip install gdtoolkit`, then `gdparse <files>`.
- Screen pictures: a commit message with `[screens]` (always on `shared-garden`); they are the
  `screens` artifact. Extra pictures: `tests/<block>/shots.gd`, `static func shots()`.
  Workspaces cannot download artifacts (their network blocks GitHub's file store), so read
  results from the annotations and look at pictures on a machine that can.
- The APK is the `shared-garden-apk` artifact of a run on `shared-garden`. `[smoke]` in the
  commit message also installs and opens it on an emulator.
- Standard GitHub runners cost nothing while the repository is public.

## Things to know early

- Godot has no built-in share sheet or video writer. On Android, `JavaClassWrapper` with
  `Engine.get_singleton("AndroidRuntime")` can start a share intent without a plugin (check that it
  works on a phone before building on it); a season clip is most practical as a GIF made in code.
- The debug signing key lives in the CI cache. If it is ever lost, the old test app must be removed
  from the phone before the new one installs.
- The app id `app.sharedgarden.game` and the name are working choices; both can change until
  the first store upload.
- Only 64-bit ARM phones are built for.
