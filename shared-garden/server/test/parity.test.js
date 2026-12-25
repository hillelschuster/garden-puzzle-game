// The server's rules play recorded games exactly as reference/rules.py did.
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import * as rules from "../src/rules.js";

const here = dirname(fileURLToPath(import.meta.url));

function fixtures() {
  if (process.env.PARITY_FILE && existsSync(process.env.PARITY_FILE)) return process.env.PARITY_FILE;
  const out = join(tmpdir(), "shared-garden-fixtures.jsonl");
  execFileSync("python3", [join(here, "../../reference/gen_fixtures.py"), out], { stdio: "ignore" });
  return out;
}

test("recorded games match the reference rules", () => {
  const lines = readFileSync(fixtures(), "utf8").split("\n").filter(Boolean);
  assert.ok(lines.length >= 3000, `only ${lines.length} games`);
  lines.forEach((line, game) => {
    const data = JSON.parse(line);
    const state = rules.newGame();
    let snap = 0;
    data.moves.forEach((move, i) => {
      const where = `game ${game} move ${i}`;
      const legal = rules.legalMoves(state);
      assert.deepEqual([rules.toMove(state), legal.length, legal.reduce((a, b) => a + b, 0)], data.turns[i], where);
      assert.ok(rules.isLegal(state, move), where);
      rules.apply(state, move);
      const want = data.snaps[snap];
      if (want && want.at === i + 1) {
        const protectedCells = state.exempt.flatMap((x, c) => (x ? [c] : []));
        assert.equal(rules.cellsString(state), want.cells, where);
        assert.deepEqual(state.score, want.score, where);
        assert.deepEqual(state.stock.flat(), want.stock, where);
        assert.deepEqual(protectedCells, want.protected, where);
        snap += 1;
      }
    });
    assert.equal(snap, data.snaps.length, `game ${game}: snapshots`);
    assert.ok(rules.isOver(state));
    assert.equal(rules.winner(state), data.winner, `game ${game}: winner`);
  });
});
