// One friend match ("room"): the host, the friend, and the games they play with one code.
// Pure logic on a plain object, so it can be tested without Cloudflare.
// Nothing about a person is kept: only hashes of two random keys, the moves and who resigned.
import { RULES_VERSION, SKIP, newGame, toMove, isOver, isLegal, mustSkip, apply, playerAt } from "./rules.js";

const HOST = 0, GUEST = 1;

export class Refused extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

/** hostSeat: the player (0 plants first) the host has in the first game. */
export function createRoom(hostKeyHash, hostSeat) {
  return {
    rules: RULES_VERSION, keys: [hostKeyHash, null], hostSeat,
    game: 0, moves: [], resigned: null, offers: [false, false], rev: 1,
  };
}

/** Host or friend, from the hash of the key they sent. */
export function whoIs(room, keyHash) {
  const who = room.keys.indexOf(keyHash);
  if (who < 0) throw new Refused(403, "not_your_match");
  return who;
}

/** The player a person has in the current game: sides swap on every rematch. */
export const seatOf = (room, who) => (room.hostSeat + room.game + who) % 2;

export function join(room, keyHash) {
  if (room.keys[GUEST] === keyHash) return false; // the answer to an earlier join got lost
  if (room.keys[HOST] === keyHash) throw new Refused(409, "own_match");
  if (room.keys[GUEST] !== null) throw new Refused(409, "match_full");
  room.keys[GUEST] = keyHash;
  room.rev += 1;
  return true;
}

export function replay(moves) {
  const state = newGame();
  for (const m of moves) apply(state, m);
  return state;
}

export const isFinished = (room) => room.resigned !== null || isOver(replay(room.moves));

function sameRules(room) {
  if (room.rules !== RULES_VERSION) throw new Refused(426, "update_app");
}

function sameGame(room, game) {
  if (game !== room.game) throw new Refused(409, "old_game");
}

/** Plays planting number `ply` (0-based) of game `game`. Returns false if it was already in. */
export function move(room, who, { game, ply, move: m }) {
  sameRules(room);
  sameGame(room, game);
  if (!Number.isInteger(ply) || !Number.isInteger(m) || ply < 0) throw new Refused(400, "bad_request");
  if (room.keys[GUEST] === null) throw new Refused(409, "friend_not_joined");
  const seat = seatOf(room, who);
  if (ply < room.moves.length) {
    // Sent again because the answer got lost.
    const state = replay(room.moves.slice(0, ply));
    if (room.moves[ply] === m && playerAt(state.season, state.ply) === seat) return false;
    throw new Refused(409, "out_of_step");
  }
  if (room.resigned !== null) throw new Refused(409, "match_over");
  if (ply > room.moves.length) throw new Refused(409, "out_of_step");
  const state = replay(room.moves);
  if (isOver(state)) throw new Refused(409, "match_over");
  if (toMove(state) !== seat) throw new Refused(409, "not_your_turn");
  if (m === SKIP || !isLegal(state, m)) throw new Refused(422, "illegal_move");
  apply(state, m);
  room.moves.push(m);
  // A gardener with no free plot passes by itself, exactly as the app does.
  while (mustSkip(state)) {
    apply(state, SKIP);
    room.moves.push(SKIP);
  }
  room.rev += 1;
  return true;
}

export function resign(room, who, { game }) {
  sameGame(room, game);
  if (isFinished(room)) return false;
  room.resigned = seatOf(room, who);
  room.rev += 1;
  return true;
}

/** The next game starts when both have asked for it, with sides swapped. */
export function rematch(room, who, { game }) {
  if (game === room.game - 1) return false; // already started
  sameGame(room, game);
  if (room.keys[GUEST] === null) throw new Refused(409, "friend_not_joined");
  if (!isFinished(room)) throw new Refused(409, "match_not_over");
  if (room.offers[who]) return false;
  room.offers[who] = true;
  if (room.offers[0] && room.offers[1]) {
    room.rules = RULES_VERSION;
    room.game += 1;
    room.moves = [];
    room.resigned = null;
    room.offers = [false, false];
  }
  room.rev += 1;
  return true;
}

export function view(room, code, who) {
  const status = room.keys[GUEST] === null ? "waiting" : isFinished(room) ? "over" : "playing";
  return {
    // Whose turn it is, so the phone's "your turn" check needs no rules of its own.
    turn: status === "playing" ? toMove(replay(room.moves)) : -1,
    code,
    rules: room.rules,
    game: room.game,
    you: seatOf(room, who),
    status,
    moves: room.moves,
    resigned: room.resigned,
    rematch: { you: room.offers[who], friend: room.offers[1 - who] },
    rev: room.rev,
  };
}
