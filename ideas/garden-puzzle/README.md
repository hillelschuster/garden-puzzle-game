# Garden plots: a cozy logic puzzle game

**Pitch:** You run a small community garden. Every spring, neighbours apply for plots, and every neighbour has opinions. Give each one a plot so that everybody is happy. Mrs. Levi's tomatoes need full sun, Yossi is allergic to bees, and Miriam's mint spreads into everything next to it.

Platform: Steam (PC, Steam Deck friendly), later possibly Switch and mobile. Price: $7.99.

## Core rules

- The garden is a small grid of plots (3x3 up to about 7x7, sometimes irregular), with fixed features: a tree, a beehive, the water tap, the compost heap, paths, the gate, a fence.
- Each neighbour has a portrait, a plant they want to grow, and one to three rules. Each neighbour gets exactly one plot.
- A puzzle is solved when every neighbour has a plot and every rule holds. Every puzzle has exactly one solution, reachable by logic alone, with no guessing.

## Rule types (the design space)

| Family | Examples |
|---|---|
| Sun and shade | Needs full sun. Wants shade. The tree shades the plots next to it; tall plants (corn, sunflowers) shade the plots next to them too, so placing one person changes the board for others. |
| Features | Must be next to the tap. Won't be next to the compost. Wants a plot on the fence. Allergic to the beehive. |
| People | Wants to be next to a friend. Won't be next to an ex. Must be in the same row as their kid. |
| Spreading plants | Mint and strawberries spread into neighbouring plots, so everyone next to them must be fine with that. |
| Pollination and pests | Squash wants to be within two plots of the hive. Roses and aphid-prone plants must not touch. |
| Late-game twists | Seasons (the board changes between spring and summer), shared plots, a neighbour who only states what they *don't* want, two-phase puzzles. |

New rule types arrive every few puzzles, each introduced by a new character, so the story is told through who moves into the neighbourhood.

## Example puzzle

```
         col 1     col 2     col 3
row A  [ TREE  ] [   .   ] [   .   ]
row B  [   .   ] [   .   ] [ HIVE  ]
```

Four free plots (A2, A3, B1, B2). "Next to" means sharing an edge. The tree shades A2 and B1.

- **Dana** grows tomatoes and needs full sun.
- **Yossi** is allergic to bees and won't be next to the hive.
- **Miriam** grows mint, and her mint spreads. Yossi hates mint, so he won't be next to Miriam.
- **Avi** wants to be next to Dana.

<details><summary>Solution and the logic</summary>

Dana needs sun, so A3 or B2. If Dana takes A3, Avi must take A2 (Dana's only free neighbour), Yossi takes B1 (not next to the hive), and Miriam ends up in B2, right next to Yossi. That breaks Yossi's rule, so Dana takes B2. Dana's free neighbours are A2 and B1, so Avi takes one of them, and Yossi (not next to the hive) takes the other. That leaves A3 for Miriam. A3 touches A2, so Yossi must be in B1 and Avi in A2.

**Answer:** Avi A2, Miriam A3, Yossi B1, Dana B2. `example_check.py` confirms it's the only solution.
</details>

Real puzzles are bigger (6 to 12 neighbours) and mix three or four rule families.

## Modes and content

- About 150 hand-made puzzles in seasons of ~25, each season adding a rule family and a few characters.
- A daily puzzle (generated, then checked by the solver) with a shareable result.
- Hints that point to the next logical step instead of revealing an answer.

## Market case

- **Gap:** generic nonogram and minesweeper clones earn almost nothing, while puzzles with characters and a relatable premise sell well above the Steam puzzle median of about $2,390.
- **Comparable that worked:** a seating-preferences puzzle game (2025, $9.99): about 9,600 reviews, ~97% positive, roughly $1.8M revenue (estimate). [games-stats](https://games-stats.com/steam/game/is-this-seat-taken/)
- **Comparable that didn't:** a plain nonogram game from October 2026: 54 reviews, roughly $2,400 (estimate). [markan.games](https://markan.games/games/4815880-nonogram-detective/)
- **Context:** cozy games are the clearest growth trend on Steam over five years ([PC Gamer](https://www.pcgamer.com/games/life-sim/the-cozy-game-boom-is-the-clearest-trend-on-steam-over-five-years-of-data/)). Steam had about 34,300 releases in 2026, and art quality decides most hits ([genre benchmarks](https://www.immutable.com/insights/steam-genre-revenue-benchmarks), [Steam Q1 2026](https://games-stats.com/blog/Steam_in_Q12026/)).

All revenue figures are third-party estimates, roughly accurate within 2x.

## Build plan (4-6 months, one developer)

1. **Weeks 1-3:** rules engine, a solver that proves one unique, guess-free solution per puzzle, a puzzle editor, and a rough playable build with placeholder art.
2. **Weeks 4-8:** first 40 puzzles, art direction (flat vector characters and icons, readable at a glance), Steam page live to start collecting wishlists.
3. **Months 3-4:** a public demo (about 20 puzzles) for Steam Next Fest; puzzle streamers and a 10-second clip of the premise for social.
4. **Months 5-6:** the full 150 puzzles, daily mode, polish, localisation, launch.

Likely engine: Godot or a web stack wrapped for Steam. Characters can be commissioned or built from a modular vector kit.

## Risks and open questions

- **Clone perception.** It's close to the seating-preferences game. Do the garden-specific mechanics (shade that changes as you place, spreading plants, features on the map) make it feel different enough?
- **Art.** The builder isn't an artist. Is flat vector art enough to compete, and what does a commissioned character set cost?
- **Puzzle authoring.** Can 150 good puzzles be made in the time, and how much can the generator and solver help without the puzzles feeling generated?
- **Discoverability.** Can it reach wishlist numbers that lead to a good launch (commonly cited: 7K-10K+ wishlists)?
- **Name and theme.** Working name only. Is a community garden the strongest premise, or would another relatable setting sell better?
