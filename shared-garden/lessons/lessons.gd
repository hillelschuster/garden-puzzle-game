extends RefCounted
## The tutorial ("How to play"): one idea per step. Each step is a small position, the seeds
## offered and, for every step but the last, the one square to tap. Every rule answer comes from
## the engine; none is worked out here.

const COUNT := 4
## Every planting is yours and ends the season, so each step shows cause and effect at once.
const CONFIG := {"turn_order": ["A"], "first_bonus": 0}

## plants: cell -> letter (GardenState.cells_string), capitals are yours. "target" is the glowing
## square. A good planting is on the target (if the step has one), lives (unless "sacrifice"),
## withers every "wither" cell, spares every "keep" cell, uses the "plant" asked for and, with
## "compost", goes on a compost plot. "reach" is a rose whose hive range is shown on the bed.
## "key" is the part of the step's idea (lessons.<id>_task) shown in amber; if the words change
## and it is no longer found there, nothing is marked.
const STEPS: Array[Dictionary] = [
	{"id": "goal", "key": "the most points", "lesson": 0, "score": [0, 0],
		"plants": {}, "seeds": [Garden.SUNFLOWER], "target": 24},
	{"id": "fern", "key": "Ferns need shade", "lesson": 0, "score": [1, 0],
		"plants": {24: "S"}, "seeds": [Garden.FERN], "target": 23},
	{"id": "hive", "key": "need a hive", "lesson": 1, "score": [0, 0],
		"plants": {24: "R"}, "seeds": [Garden.HIVE], "target": 22, "reach": 24, "keep": [24]},
	{"id": "rose_shade", "key": "Roses die in shade", "lesson": 1, "score": [3, 0],
		"plants": {24: "R", 22: "H", 26: "r", 27: "h"}, "seeds": [Garden.SUNFLOWER], "target": 33,
		"wither": [26], "keep": [24]},
	{"id": "mint", "key": "kills lettuce", "lesson": 2, "score": [0, 0],
		"plants": {24: "l"}, "seeds": [Garden.MINT], "target": 17, "wither": [24]},
	{"id": "spread", "key": "spreads", "lesson": 2, "score": [0, 0],
		"plants": {24: "l"}, "seeds": [Garden.MINT], "target": 10, "wither": [24]},
	{"id": "duel", "key": "both die", "lesson": 3, "score": [0, 3],
		"plants": {24: "s", 23: "f", 31: "f"}, "seeds": [Garden.SUNFLOWER], "target": 17,
		"wither": [23, 24, 31], "sacrifice": true},
	{"id": "compost", "key": "compost", "lesson": 3, "score": [0, 0],
		"plants": {39: "m"}, "compost_plots": [38], "seeds": [Garden.LETTUCE], "target": 38,
		"compost": true},
	{"id": "turn", "key": "as much as you can", "lesson": 3, "score": [0, 0],
		"plants": {23: "H", 15: "S"}, "seeds": [Garden.ROSE, Garden.FERN, Garden.LETTUCE],
		"plant": Garden.ROSE},
]


static func first_step(lesson: int) -> int:
	for i in STEPS.size():
		if STEPS[i]["lesson"] == lesson:
			return i
	return 0


## The position a step starts from, with one seed of each kind it offers.
static func state_of(step: Dictionary) -> GardenState:
	var config := GardenConfig.from_dict(CONFIG)
	var cells := PackedStringArray()
	for c in config.cell_count():
		cells.append("~" if config.pond_cells.has(c) else ".")
	for c in step.get("compost_plots", []):
		cells[c] = "*"
	var plants: Dictionary = step["plants"]
	for c in plants:
		cells[c] = plants[c]
	var stock: Array = []
	stock.resize(12)
	stock.fill(0)
	for plant in step["seeds"]:
		stock[plant - 1] = 1
	return GardenState.from_dict({"cells": "".join(cells), "config": CONFIG, "stock": stock,
		"score": step["score"], "season": step.get("season", 0)})


## True when this planting (a legal move in `state`) does what the step asks.
static func meets(step: Dictionary, state: GardenState, move: int) -> bool:
	var cell := Garden.move_cell(move)
	if step.has("target") and cell != step["target"]:
		return false
	if step.has("plant") and Garden.move_plant(move) != step["plant"]:
		return false
	if step.get("compost", false) and state.compost[cell] == 0:
		return false
	var dead := BoardText.doomed(state.clone().apply(move, true))
	if dead.has(cell) and not step.get("sacrifice", false):
		return false
	for c in step.get("wither", []):
		if not dead.has(c):
			return false
	for c in step.get("keep", []):
		if dead.has(c):
			return false
	return true


## Every plot where this seed would do what the step asks.
static func good_cells(step: Dictionary, state: GardenState, plant: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if state.seeds_left(0, plant) == 0:
		return out
	for c in state.config.cell_count():
		if state.is_free(c) and meets(step, state, Garden.move(plant, c)):
			out.append(c)
	return out
