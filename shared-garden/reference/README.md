# Reference rules

`rules.py` is the Python rules engine the game design was tested with. The game uses the
`RECOMMENDED` settings in `gen_fixtures.py`. CI records games with it and checks that
`engine/` (GDScript) gives the same results move by move.

A rule change goes into `rules.py`, `engine/` and this folder's settings in one commit.

Python tools (for example the daily puzzle maker) may import `rules.py` directly, because
CI keeps the two engines identical. `strong_games.txt` holds games between strong computer
players (moves as `(plant - 1) * 49 + cell`), so the check also covers realistic play.
