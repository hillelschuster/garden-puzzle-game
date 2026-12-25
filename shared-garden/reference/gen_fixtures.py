"""Records games with the reference rules so the GDScript engine can be checked against them.

    python3 gen_fixtures.py OUT.jsonl [--games 3000] [--seed 1]

One JSON object per line. CI runs this and tests/engine/test_parity.gd replays the file.
"""
import argparse
import collections
import json
import os
import random
import sys
from dataclasses import replace

import rules as R

HERE = os.path.dirname(os.path.abspath(__file__))

# Rule set "recommended": the version 1 rules.
RECOMMENDED = replace(R.Rules(), rose_needs_sun=True, living_shade=True, lettuce_hates_hive=False,
                      turn_order=("ABBAAB", "BAABBA"), first_player_bonus=1, ties_to_first=True)


def move_code(m):
    return -1 if m is None else R.PLANTS.index(m[0]) * R.CELLS + m[1]


def move_of(code):
    return None if code < 0 else (R.PLANTS[code // R.CELLS], code % R.CELLS)


def cells_string(s):
    out = []
    for c in range(R.CELLS):
        k = s.kind[c]
        if k == R.EMPTY:
            out.append("*" if s.compost[c] else ".")
        elif k == R.POND:
            out.append("~")
        else:
            out.append(R.NAMES[k] if s.owner[c] == 0 else R.NAMES[k].lower())
    return "".join(out)


def snapshot(s, at):
    return {"at": at, "cells": cells_string(s), "score": list(s.score),
            "protected": [c for c in range(R.CELLS) if s.exempt[c]],
            "stock": s.stock[0] + s.stock[1]}


def forecast_dead(s):
    t = s.copy()
    R.mint_spread(t)
    return sorted(R.check_plants(t))


def count_events(s, stats):
    """Counts what the season about to resolve exercises."""
    t = s.copy()
    compost_plots = [c for c in range(R.CELLS) if t.kind[c] == R.EMPTY and t.compost[c]]
    R.mint_spread(t)
    stats["mint onto compost"] += sum(1 for c in compost_plots if t.kind[c] == R.MINT)
    for c in R.check_plants(t):
        stats["withered " + R.PLANT_NAMES[t.kind[c]]] += 1
    dying = {c for c in range(R.CELLS) if t.kind[c] == R.SUNFLOWER and not t.exempt[c]
             and R.shaded_cells(t)[c]}
    if dying:
        lifted = R.shaded_cells(t, dying)
        full = R.shaded_cells(t)
        stats["shade lifted by a withered sunflower"] += sum(
            1 for c in range(R.CELLS) if full[c] and not lifted[c] and t.kind[c] in (R.ROSE, R.FERN))
    stats["protected by compost"] += sum(t.exempt)


def choose(s, rng, style, legal):
    if legal == [None]:
        return None
    if style == "uniform":
        return rng.choice(legal)
    if style == "mint":
        # Fill the bed: all mint early, where it has room, so turns end up with no free plot.
        roomy = max(sum(s.kind[n] == R.EMPTY for n in R.ORTH[m[1]]) for m in legal)
        legal = [m for m in legal if sum(s.kind[n] == R.EMPTY for n in R.ORTH[m[1]]) == roomy]
        mint = [m for m in legal if m[0] == R.MINT]
        return rng.choice(mint or legal)
    occupied = [c for c in range(R.CELLS) if s.kind[c] not in (R.EMPTY, R.POND)]
    if occupied and rng.random() < 0.85:
        near = [m for m in legal if any(abs(m[1] // 7 - o // 7) + abs(m[1] % 7 - o % 7) <= 1 for o in occupied)]
        legal = near or legal
    if style == "compost":
        on_compost = [m for m in legal if s.compost[m[1]]]
        if on_compost and rng.random() < 0.6:
            return rng.choice(on_compost)
    return rng.choice(legal)


def record(rng, style, stats, script=None):
    s = R.State.new(RECOMMENDED)
    moves, turns, snaps, forecasts = [], [], [], []
    while not s.game_over():
        legal = s.legal_moves()
        codes = [move_code(m) for m in legal]
        m = move_of(script[len(moves)]) if script else choose(s, rng, style, legal)
        assert m in legal
        turns.append([s.to_move(), len(codes), sum(codes)])
        moves.append(move_code(m))
        stats["skipped turns"] += m is None
        last = s.ply == s.rules.plantings_per_season - 1
        if last:
            t = s.copy()
            if m is not None:
                p = t.to_move()
                t.stock[p][R.PLANTS.index(m[0])] -= 1
                t.kind[m[1]], t.owner[m[1]] = m[0], p
                t.exempt[m[1]], t.compost[m[1]] = t.compost[m[1]], False
            count_events(t, stats)
        s.play(m)
        if s.ply == 3 and not s.game_over():
            snaps.append(snapshot(s, len(moves)))
            forecasts.append({"at": len(moves), "withers": forecast_dead(s)})
        if last:
            snaps.append(snapshot(s, len(moves)))
    stats["ties"] += s.score[0] == s.score[1]
    return {"moves": moves, "turns": turns, "snaps": snaps, "forecasts": forecasts, "winner": R.winner(s)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--games", type=int, default=3000)
    ap.add_argument("--seed", type=int, default=1)
    a = ap.parse_args()
    rng = random.Random(a.seed)
    stats = collections.Counter()
    with open(os.path.join(HERE, "strong_games.txt")) as f:
        scripts = [[int(x) for x in line.split()] for line in f if line.strip()]
    styles = ["uniform", "near", "compost", "mint"]
    with open(a.out, "w") as out:
        for script in scripts:
            out.write(json.dumps(record(rng, "strong", stats, script), separators=(",", ":")) + "\n")
        for g in range(a.games - len(scripts)):
            out.write(json.dumps(record(rng, styles[g % 4], stats), separators=(",", ":")) + "\n")
    print(f"{a.games} games ({len(scripts)} between strong computer players) -> {a.out}")
    for k, v in sorted(stats.items()):
        print(f"  {k}: {v}")
    # A check that never meets a rule proves nothing about it.
    needed = ["withered sunflower", "withered rose", "withered fern", "withered lettuce", "protected by compost",
              "shade lifted by a withered sunflower", "mint onto compost", "skipped turns", "ties"]
    missing = [k for k in needed if not stats[k]]
    if missing:
        sys.exit(f"recorded games never exercise: {', '.join(missing)}")


if __name__ == "__main__":
    main()
