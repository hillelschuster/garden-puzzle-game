"""Shared Bed: reference rules engine (pure logic, no UI, no randomness).

This file is the readable "spec" of the game. It has no dependencies, so it can be
translated line by line to Swift/Kotlin/C#/TypeScript for the phone app.
The fast C core (fastbed.c) implements exactly the same rules and is
cross-checked against this file by test_engine.py.

Board: 7x7 cells, index = row * 7 + col. One pond cell (off centre) that nobody can use.
Two players (0 and 1) share the bed. Both own the same stock for the whole game.
A season is 6 plantings (3 each). Turn order: ABABAB | BABABA | ABABAB | BABABA,
so the last planting of a season alternates and each player plants 12 times.
End of season: mint spreads, then every plant is checked at the same time
(simultaneously), failed plants wither to compost, living plants score.
"""

from dataclasses import dataclass, field

SIZE = 7
CELLS = SIZE * SIZE

EMPTY, SUNFLOWER, MINT, HIVE, ROSE, FERN, LETTUCE, POND = range(8)
NAMES = {EMPTY: ".", SUNFLOWER: "S", MINT: "M", HIVE: "H", ROSE: "R",
         FERN: "F", LETTUCE: "L", POND: "~"}
PLANTS = [SUNFLOWER, MINT, HIVE, ROSE, FERN, LETTUCE]
PLANT_NAMES = {SUNFLOWER: "sunflower", MINT: "mint", HIVE: "hive",
               ROSE: "rose", FERN: "fern", LETTUCE: "lettuce"}


@dataclass(frozen=True)
class Rules:
    """Every rule that the simulation can vary. Defaults = the rules as written."""
    pond: tuple = (2 * SIZE + 4,)            # row 2, col 4
    stock: tuple = (3, 3, 2, 2, 2, 2)         # sunflower, mint, hive, rose, fern, lettuce
    points: tuple = (1, 0, 0, 3, 2, 2)        # same order; mint and hive score nothing
    seasons: int = 4
    plantings_per_season: int = 6
    shade_diagonal: bool = False              # does a sunflower shade the 4 diagonal cells too?
    mint_spread: str = "all"                  # "all": every mint spreads; "one": one mint per player; "none"
    rose_range: int = 2                       # rose needs a hive within this Manhattan distance
    rose_needs_sun: bool = False              # fix candidate: a shaded rose withers
    sunflowers_shade_sunflowers: bool = True  # False = fix candidate: sunflowers never kill each other
    hive_feeds: int = 0                       # fix candidate: 0 = unlimited, else max roses one hive feeds
    lettuce_hates_hive: bool = True
    last_planting_far: bool = False           # fix candidate: last planting of a season may not touch an enemy plant
    turn_order: tuple = ("ABABAB", "BABABA")  # who plants each planting, per season, repeating
    living_shade: bool = False                # fix candidate: sunflowers are checked first; withered ones cast no shade
    first_player_bonus: int = 0               # fix candidate: player A starts with this many points
    ties_to_first: bool = False               # fix candidate: player A wins a tie


def _neighbours():
    orth, diag, near2 = [], [], []
    for i in range(CELLS):
        r, c = divmod(i, SIZE)
        o, d, n = [], [], []
        for rr in range(SIZE):
            for cc in range(SIZE):
                j = rr * SIZE + cc
                if j == i:
                    continue
                dist = abs(rr - r) + abs(cc - c)
                if dist == 1:
                    o.append(j)
                if abs(rr - r) == 1 and abs(cc - c) == 1:
                    d.append(j)
                n.append((dist, j))
        orth.append(tuple(o))
        diag.append(tuple(d))
        near2.append(tuple(sorted(n)))
    return orth, diag, near2


ORTH, DIAG, BY_DIST = _neighbours()


@dataclass
class State:
    rules: Rules
    kind: list = field(default_factory=lambda: [EMPTY] * CELLS)
    owner: list = field(default_factory=lambda: [-1] * CELLS)
    compost: list = field(default_factory=lambda: [False] * CELLS)
    exempt: list = field(default_factory=lambda: [False] * CELLS)
    stock: list = None                     # stock[player][plant_index]
    score: list = field(default_factory=lambda: [0, 0])
    season: int = 0
    ply: int = 0                           # plantings made this season

    @staticmethod
    def new(rules=Rules()):
        s = State(rules=rules)
        for p in rules.pond:
            s.kind[p] = POND
        s.stock = [list(rules.stock), list(rules.stock)]
        s.score = [rules.first_player_bonus, 0]
        return s

    def copy(self):
        return State(self.rules, self.kind[:], self.owner[:], self.compost[:], self.exempt[:],
                     [self.stock[0][:], self.stock[1][:]], self.score[:], self.season, self.ply)

    # ---- turn order -------------------------------------------------------
    def first_player(self, season=None):
        season = self.season if season is None else season
        order = self.rules.turn_order
        return 0 if order[season % len(order)][0] == "A" else 1

    def to_move(self):
        order = self.rules.turn_order
        return 0 if order[self.season % len(order)][self.ply] == "A" else 1

    def is_last_planting(self):
        return self.ply == self.rules.plantings_per_season - 1

    def game_over(self):
        return self.season >= self.rules.seasons

    # ---- moves ------------------------------------------------------------
    def legal_moves(self):
        """List of (plant, cell). A planting goes on any empty or compost cell."""
        p = self.to_move()
        far = self.rules.last_planting_far and self.is_last_planting()
        moves = []
        for idx, plant in enumerate(PLANTS):
            if self.stock[p][idx] == 0:
                continue
            for c in range(CELLS):
                if self.kind[c] != EMPTY:
                    continue
                if far and any(self.kind[n] not in (EMPTY, POND) and self.owner[n] == 1 - p
                               for n in ORTH[c]):
                    continue
                moves.append((plant, c))
        if not moves and far:  # if the restriction leaves nothing, it is ignored
            moves = [(plant, c) for idx, plant in enumerate(PLANTS) if self.stock[p][idx]
                     for c in range(CELLS) if self.kind[c] == EMPTY]
        return moves or [None]   # None = no empty cell left: the planting is skipped

    def play(self, move):
        """Apply a planting (None = skip). Runs the end of season automatically when it is due."""
        if move is not None:
            plant, c = move
            p = self.to_move()
            assert self.kind[c] == EMPTY and self.stock[p][PLANTS.index(plant)] > 0
            self.stock[p][PLANTS.index(plant)] -= 1
            self.kind[c] = plant
            self.owner[c] = p
            self.exempt[c] = self.compost[c]     # a seed planted on compost skips the next check
            self.compost[c] = False
        self.ply += 1
        if self.ply == self.rules.plantings_per_season:
            end_of_season(self)
            self.ply = 0
            self.season += 1

    def __str__(self):
        rows = []
        for r in range(SIZE):
            row = []
            for c in range(SIZE):
                i = r * SIZE + c
                k = self.kind[i]
                ch = NAMES[k]
                if k not in (EMPTY, POND):
                    ch = ch if self.owner[i] == 0 else ch.lower()
                elif k == EMPTY and self.compost[i]:
                    ch = "*"
                row.append(ch)
            rows.append(" ".join(row))
        return "\n".join(rows) + f"\nscore {self.score}  season {self.season}  ply {self.ply}"


# ---- end of season ---------------------------------------------------------

def mint_target_value(s, cell, p):
    """Default choice for where a player's mint spreads (the rules let the owner choose).
    Prefer killing enemy lettuce, avoid killing own lettuce, then crowd enemy plants."""
    v = 0
    crowd = 0
    for n in ORTH[cell]:
        k = s.kind[n]
        if k == LETTUCE and not s.exempt[n]:
            v += 1 if s.owner[n] != p else -1
        if k not in (EMPTY, POND) and s.owner[n] == 1 - p:
            crowd += 1
    return v * 10 + crowd


def mint_spread(s):
    rules = s.rules
    if rules.mint_spread == "none":
        return
    first = s.first_player()
    for p in (first, 1 - first):
        mints = [c for c in range(CELLS) if s.kind[c] == MINT and s.owner[c] == p]
        if rules.mint_spread == "all":
            for m in mints:
                best, bv = -1, None
                for t in ORTH[m]:
                    if s.kind[t] == EMPTY:
                        v = mint_target_value(s, t, p)
                        if bv is None or v > bv:
                            best, bv = t, v
                if best >= 0:
                    _place_mint(s, best, p)
        else:  # "one"
            best, bv = -1, None
            for m in mints:
                for t in ORTH[m]:
                    if s.kind[t] == EMPTY:
                        v = mint_target_value(s, t, p)
                        if bv is None or v > bv or (v == bv and t < best):
                            best, bv = t, v
            if best >= 0:
                _place_mint(s, best, p)


def _place_mint(s, c, p):
    s.kind[c] = MINT
    s.owner[c] = p
    s.compost[c] = False
    s.exempt[c] = False


def shaded_cells(s, skip=()):
    shade = [False] * CELLS
    for c in range(CELLS):
        if s.kind[c] == SUNFLOWER and c not in skip:
            for n in ORTH[c]:
                shade[n] = True
            if s.rules.shade_diagonal:
                for n in DIAG[c]:
                    shade[n] = True
    return shade


def check_plants(s):
    """Return the list of cells whose plant withers this season (all decided at once)."""
    r = s.rules
    shade = shaded_cells(s)
    sun_shade = shade
    if r.living_shade:  # sunflowers that wither this season cast no shade on the other plants
        dying = {c for c in range(CELLS) if s.kind[c] == SUNFLOWER and not s.exempt[c]
                 and r.sunflowers_shade_sunflowers and shade[c]}
        shade = shaded_cells(s, dying)
    dead = []
    hive_load = {}
    roses = []
    for c in range(CELLS):
        k = s.kind[c]
        if k in (EMPTY, POND, MINT, HIVE):
            continue
        if s.exempt[c]:
            continue
        ok = True
        if k == SUNFLOWER:
            if r.sunflowers_shade_sunflowers:
                ok = not sun_shade[c]
            else:
                ok = True  # only non-sunflowers are affected by shade
        elif k == FERN:
            ok = shade[c]
        elif k == LETTUCE:
            bad = (MINT, HIVE) if r.lettuce_hates_hive else (MINT,)
            ok = not any(s.kind[n] in bad for n in ORTH[c])
        elif k == ROSE:
            roses.append(c)
            continue
        if not ok:
            dead.append(c)
    # Roses: need a hive in range (and, if the fix is on, sun). With hive_feeds,
    # each hive feeds a limited number of roses, nearest roses first, lowest index on ties.
    alive_roses = []
    for c in roses:
        if r.rose_needs_sun and shade[c]:
            dead.append(c)
            continue
        hives = [j for d, j in BY_DIST[c] if d <= r.rose_range and s.kind[j] == HIVE]
        if not hives:
            dead.append(c)
        else:
            alive_roses.append((c, hives))
    if r.hive_feeds:
        pairs = sorted((abs(c // SIZE - h // SIZE) + abs(c % SIZE - h % SIZE), c, h)
                       for c, hs in alive_roses for h in hs)
        fed = set()
        for d, c, h in pairs:
            if c in fed or hive_load.get(h, 0) >= r.hive_feeds:
                continue
            fed.add(c)
            hive_load[h] = hive_load.get(h, 0) + 1
        dead.extend(c for c, _ in alive_roses if c not in fed)
    return dead


def end_of_season(s):
    mint_spread(s)
    dead = set(check_plants(s))
    for c in range(CELLS):
        k = s.kind[c]
        if k in (EMPTY, POND):
            continue
        if c in dead:
            s.kind[c] = EMPTY
            s.owner[c] = -1
            s.compost[c] = True
            s.exempt[c] = False
            continue
        s.exempt[c] = False
        pts = s.rules.points[PLANTS.index(k)]
        s.score[s.owner[c]] += pts


def winner(s):
    if s.score[0] > s.score[1]:
        return 0
    if s.score[1] > s.score[0]:
        return 1
    return 0 if s.rules.ties_to_first else -1
