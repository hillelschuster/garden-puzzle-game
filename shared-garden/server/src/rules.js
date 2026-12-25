// The version 1 rules, so the server can check every move.
// Mirrors engine/garden_state.gd and reference/rules.py ("recommended"); test/parity.test.js
// replays the same recorded games the app's engine is checked with.
// Change the rules here, in engine/ and in reference/ together, and raise RULES_VERSION.

export const RULES_VERSION = 1;
export const SKIP = -1;

const SIZE = 7;
const CELLS = SIZE * SIZE;
const EMPTY = 0, SUNFLOWER = 1, MINT = 2, HIVE = 3, ROSE = 4, FERN = 5, LETTUCE = 6, POND = 7;
const LETTERS = ".SMHRFL~";
const POND_CELL = 18;
const STOCK = [3, 3, 2, 2, 2, 2];   // sunflower, mint, hive, rose, fern, lettuce
const POINTS = [1, 0, 0, 3, 2, 2];
const SEASONS = 4;
const TURN_ORDER = ["ABBAAB", "BAABBA"];
const PER_SEASON = 6;
const ROSE_RANGE = 2;
const FIRST_BONUS = 1;              // player 0 starts with this and also wins ties

const ORTH = [];
const NEAR = [];
for (let i = 0; i < CELLS; i++) {
  const r = Math.floor(i / SIZE), c = i % SIZE;
  const orth = [], near = [];
  for (let j = 0; j < CELLS; j++) {
    if (j === i) continue;
    const d = Math.abs(Math.floor(j / SIZE) - r) + Math.abs((j % SIZE) - c);
    if (d === 1) orth.push(j);
    if (d <= ROSE_RANGE) near.push(j);
  }
  ORTH.push(orth);
  NEAR.push(near);
}

export function newGame() {
  const kind = Array(CELLS).fill(EMPTY);
  kind[POND_CELL] = POND;
  return {
    kind,
    owner: Array(CELLS).fill(-1),
    compost: Array(CELLS).fill(false),
    exempt: Array(CELLS).fill(false),
    stock: [STOCK.slice(), STOCK.slice()],
    score: [FIRST_BONUS, 0],
    season: 0,
    ply: 0,
  };
}

export function playerAt(season, ply) {
  return TURN_ORDER[season % TURN_ORDER.length][ply] === "A" ? 0 : 1;
}

export const toMove = (s) => playerAt(s.season, s.ply);
export const isOver = (s) => s.season >= SEASONS;
export const winner = (s) => (!isOver(s) ? -1 : s.score[1] > s.score[0] ? 1 : 0);

export function legalMoves(s) {
  const out = [];
  if (isOver(s)) return out;
  const stock = s.stock[toMove(s)];
  for (let i = 0; i < 6; i++) {
    if (!stock[i]) continue;
    for (let c = 0; c < CELLS; c++) if (s.kind[c] === EMPTY) out.push(i * CELLS + c);
  }
  return out.length ? out : [SKIP];
}

export const mustSkip = (s) => !isOver(s) && legalMoves(s)[0] === SKIP;

export function isLegal(s, m) {
  if (isOver(s) || !Number.isInteger(m)) return false;
  if (m === SKIP) return mustSkip(s);
  if (m < 0 || m >= 6 * CELLS) return false;
  return s.stock[toMove(s)][Math.floor(m / CELLS)] > 0 && s.kind[m % CELLS] === EMPTY;
}

/** Plays a move the caller knows is legal; turns the season after its last planting. */
export function apply(s, m) {
  if (m !== SKIP) {
    const player = toMove(s), c = m % CELLS, i = Math.floor(m / CELLS);
    s.stock[player][i] -= 1;
    s.kind[c] = i + 1;
    s.owner[c] = player;
    s.exempt[c] = s.compost[c];
    s.compost[c] = false;
  }
  s.ply += 1;
  if (s.ply < PER_SEASON) return;
  endSeason(s);
  s.ply = 0;
  s.season += 1;
}

export function cellsString(s) {
  return s.kind.map((k, c) => {
    if (k === EMPTY) return s.compost[c] ? "*" : ".";
    if (k === POND) return "~";
    return s.owner[c] === 0 ? LETTERS[k] : LETTERS[k].toLowerCase();
  }).join("");
}

function shadedCells(s, skip = new Set()) {
  const shade = Array(CELLS).fill(false);
  for (let c = 0; c < CELLS; c++) {
    if (s.kind[c] === SUNFLOWER && !skip.has(c)) for (const t of ORTH[c]) shade[t] = true;
  }
  return shade;
}

function mintValue(s, cell, player) {
  let v = 0, crowd = 0;
  for (const t of ORTH[cell]) {
    const k = s.kind[t];
    if (k === LETTUCE && !s.exempt[t]) v += s.owner[t] !== player ? 1 : -1;
    if (k !== EMPTY && k !== POND && s.owner[t] === 1 - player) crowd += 1;
  }
  return v * 10 + crowd;
}

function spreadMint(s) {
  const first = playerAt(s.season, 0);
  for (const player of [first, 1 - first]) {
    const mints = [];
    for (let c = 0; c < CELLS; c++) if (s.kind[c] === MINT && s.owner[c] === player) mints.push(c);
    for (const m of mints) {
      let best = -1, bestValue = 0;
      for (const t of ORTH[m]) {
        if (s.kind[t] !== EMPTY) continue;
        const v = mintValue(s, t, player);
        if (best < 0 || v > bestValue) { best = t; bestValue = v; }
      }
      if (best >= 0) {
        s.kind[best] = MINT;
        s.owner[best] = player;
        s.compost[best] = false;
        s.exempt[best] = false;
      }
    }
  }
}

function wither(s, c) {
  s.kind[c] = EMPTY;
  s.owner[c] = -1;
  s.compost[c] = true;
  s.exempt[c] = false;
}

function endSeason(s) {
  spreadMint(s);
  const shade = shadedCells(s);
  // Sunflowers first, all at once: one that withers casts no shade on the others.
  const deadSunflowers = new Set();
  for (let c = 0; c < CELLS; c++) {
    if (s.kind[c] === SUNFLOWER && !s.exempt[c] && shade[c]) deadSunflowers.add(c);
  }
  const later = deadSunflowers.size ? shadedCells(s, deadSunflowers) : shade;
  // Then every other plant, decided together before anything is removed.
  const dead = [];
  for (let c = 0; c < CELLS; c++) {
    const k = s.kind[c];
    if (k < ROSE || k > LETTUCE || s.exempt[c]) continue;
    let dies;
    if (k === FERN) dies = !later[c];
    else if (k === LETTUCE) dies = ORTH[c].some((t) => s.kind[t] === MINT);
    else dies = later[c] || !NEAR[c].some((t) => s.kind[t] === HIVE);
    if (dies) dead.push(c);
  }
  for (const c of deadSunflowers) wither(s, c);
  for (const c of dead) wither(s, c);
  for (let c = 0; c < CELLS; c++) {
    const k = s.kind[c];
    if (k === EMPTY || k === POND) continue;
    s.exempt[c] = false;
    if (POINTS[k - 1] > 0) s.score[s.owner[c]] += POINTS[k - 1];
  }
}
