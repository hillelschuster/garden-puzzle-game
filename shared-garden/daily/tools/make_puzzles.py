"""Makes the Daily Garden puzzles and writes daily/puzzles.gd.

    python3 daily/tools/make_puzzles.py        (from shared-garden/; needs gcc, about 10 minutes)

make_puzzles.c searches for candidates. This script picks a varied year of them, then checks
every one again, exhaustively, with the reference rules (reference/rules.py):
every way of planting the three seeds is tried, the stored solution must win by exactly one
point, the number of winning ways must match, and planting nothing must not win.
tests/daily/test_daily.gd replays every solution in the game's own engine.
"""
import itertools
import os
import random
import subprocess
import sys
import tempfile
from collections import Counter
from dataclasses import replace
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "reference"))
import gen_fixtures as G  # noqa: E402
import rules as R  # noqa: E402

DAYS = 365
PER_HAND = 34     # no set of three seeds comes up more often than this
EASY_START = 7    # the first week gets the puzzles with the fewest empty plots
JOBS = os.cpu_count() or 1
# The rival has finished planting: the three plantings left are all yours.
RULES = replace(G.RECOMMENDED, turn_order=("AAA",), plantings_per_season=3, first_player_bonus=0,
                ties_to_first=False)
OUT = os.path.join(HERE, "..", "puzzles.gd")


def search(wanted):
    with tempfile.TemporaryDirectory() as folder:
        binary = os.path.join(folder, "make_puzzles")
        subprocess.run(["gcc", "-O3", "-Wall", "-o", binary, os.path.join(HERE, "make_puzzles.c")], check=True)
        each = wanted // JOBS + 1
        runs = [subprocess.Popen([binary, str(i + 1), str(JOBS), str(each)], stdout=subprocess.PIPE, text=True)
                for i in range(JOBS)]
        lines = [run.communicate()[0].split() for run in runs]
    # Interleaved in seed order, so the result does not depend on which process finished first.
    return [line for group in itertools.zip_longest(*lines) for line in group if line]


def choose(lines):
    hands, beds, out = Counter(), set(), []
    for line in lines:
        cells, _, hand = line.split("|")[:3]
        if len(out) < DAYS and cells not in beds and hands[hand] < PER_HAND:
            beds.add(cells)
            hands[hand] += 1
            out.append(line)
    assert len(out) == DAYS, f"only {len(out)} puzzles; search for more"
    random.Random(2026).shuffle(out)

    def effort(line):  # empty plots for each winning way
        parts = line.split("|")
        return (parts[0].count(".") + parts[0].count("*")) / int(parts[5])

    easy = sorted(out, key=effort)[:EASY_START]
    return easy + [line for line in out if line not in easy]


def parse(line):
    cells, protected, hand, score, solution, winners = line.split("|")
    s = R.State.new(RULES)
    s.kind = [R.EMPTY] * R.CELLS
    s.owner = [-1] * R.CELLS
    for c, ch in enumerate(cells):
        if ch == "*":
            s.compost[c] = True
        elif ch == "~":
            s.kind[c] = R.POND
        elif ch != ".":
            s.kind[c] = next(k for k, name in R.NAMES.items() if name == ch.upper())
            s.owner[c] = 0 if ch.isupper() else 1
    for c in filter(None, protected.split(",")):
        s.exempt[int(c)] = True
    s.stock = [[int(n) for n in hand], [0] * 6]
    s.score = [int(n) for n in score.split(",")]
    s.season = 3
    return s, [G.move_of(int(m)) for m in solution.split(",")], int(winners)


def margin_after(s, moves):
    t = s.copy()
    for move in moves:
        t.play(move)
    assert t.game_over()
    return t.score[0] - t.score[1]


def check(line):
    """Returns None if the puzzle is right, else what is wrong with it."""
    s, solution, winners = parse(line)
    if sum(s.stock[0]) != 3 or len(solution) != 3:
        return "not three seeds"
    idle = s.copy()
    R.end_of_season(idle)
    if idle.score[0] >= idle.score[1]:
        return "planting nothing already wins"
    if margin_after(s, solution) != 1:
        return "the stored solution does not win by one"
    free = [c for c in range(R.CELLS) if s.kind[c] == R.EMPTY]
    seeds = [plant for i, plant in enumerate(R.PLANTS) for _ in range(s.stock[0][i])]
    found = 0
    for cells in itertools.combinations(free, 3):
        for hand in set(itertools.permutations(seeds)):
            margin = margin_after(s, list(zip(hand, cells)))
            if margin > 1:
                return "a better planting exists"
            found += margin == 1
    return None if found == winners else f"{found} winning ways, stored {winners}"


def main():
    lines = choose(search(1000))
    with Pool(JOBS) as pool:
        wrong = [(line, why) for line, why in zip(lines, pool.map(check, lines, chunksize=1)) if why]
    assert not wrong, wrong[:3]
    with open(OUT, "w") as f:
        f.write("extends RefCounted\n")
        f.write("## One puzzle a day for a year. Made by daily/tools/make_puzzles.py; do not edit by hand.\n")
        f.write("## cells | protected plots | your seeds | your score, neighbour's | one solution | winning ways\n\n")
        f.write("const LINES: Array[String] = [\n")
        for line in lines:
            f.write(f'\t"{line}",\n')
        f.write("]\n")
    print(f"{len(lines)} puzzles written, all checked with the reference rules")
    print("winning ways", sorted(Counter(int(l.split("|")[5]) for l in lines).items()))
    print("seeds (sunflower mint hive rose fern lettuce)", Counter(l.split("|")[2] for l in lines).most_common(8))


if __name__ == "__main__":
    main()
