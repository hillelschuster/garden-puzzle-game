# Neighbours

The five computer opponents, easiest first. `neighbours.gd` holds how each one plays,
`brain.gd` the search, `bot_gardener.gd` the seat (it thinks on a thread).

| Neighbour | Reads ahead | Style |
| --- | --- | --- |
| Beginner | 1 planting | own plants only, often plants anywhere |
| Rose Grower | 1 | hives and roses |
| Mint Spreader | 1 | mint early |
| Shade Maker | 2 | sunflowers that shade the rival |
| Old Hand | 3 | keeps its plants out of reach |

Every move has a time limit of 1.5 seconds, so a slow phone gets a slightly weaker Old Hand
rather than a long wait.

`tests/neighbours/test_ladder.gd` plays each neighbour against the one below. Every build plays
12 matches per pair; a commit message with `[ladder]` plays 200 and prints the result as a
notice on the test run.

Shell screens: names and one line each are in `text/en/neighbours.json`
(`neighbours.<id>`, `neighbours.<id>_about`).
