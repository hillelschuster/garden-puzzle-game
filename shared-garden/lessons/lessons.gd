extends RefCounted
## The four lessons of First Spring: each step is a small position, the seeds offered and what a
## good planting does there. Every rule answer comes from the engine; none is worked out here.

const COUNT := 4
## Every planting is yours and ends the season, so each step shows a whole season turn.
const CONFIG := {"turn_order": ["A"], "first_bonus": 0}

## plants: cell -> letter (GardenState.cells_string), capitals are yours. A good planting:
## lives (unless "sacrifice"), withers every "wither" cell, spares every "keep" cell, uses the
## "plant" asked for and, with "compost", goes on a compost plot.
const STEPS: Array[Dictionary] = [
	{"id": "shade_fern", "lesson": 0, "season": 0, "score": [0, 0],
		"plants": {24: "S"}, "seeds": [Garden.FERN]},
	{"id": "shade_sun", "lesson": 0, "season": 0, "score": [3, 0],
		"plants": {24: "s", 23: "f", 31: "f"}, "seeds": [Garden.SUNFLOWER],
		"wither": [23, 31], "sacrifice": true},
	{"id": "hive", "lesson": 1, "season": 0, "score": [0, 0],
		"plants": {24: "R"}, "seeds": [Garden.HIVE], "keep": [24]},
	{"id": "rose_shade", "lesson": 1, "season": 0, "score": [3, 0],
		"plants": {24: "R", 23: "H", 12: "r", 13: "h"}, "seeds": [Garden.SUNFLOWER],
		"wither": [12], "keep": [24]},
	{"id": "mint", "lesson": 2, "season": 0, "score": [0, 0],
		"plants": {24: "l"}, "seeds": [Garden.MINT], "wither": [24]},
	{"id": "lettuce", "lesson": 2, "season": 0, "score": [0, 0],
		"plants": {16: "m", 32: "m"}, "seeds": [Garden.LETTUCE]},
	{"id": "score", "lesson": 3, "season": 0, "score": [0, 0],
		"plants": {23: "H", 15: "S"}, "seeds": [Garden.ROSE, Garden.FERN, Garden.LETTUCE],
		"plant": Garden.ROSE},
	{"id": "compost", "lesson": 3, "season": 1, "score": [4, 3],
		"plants": {23: "H", 15: "S", 24: "R", 39: "m"}, "compost_plots": [38],
		"seeds": [Garden.LETTUCE], "compost": true},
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
		"score": step["score"], "season": step["season"]})


## True when this planting (a legal move in `state`) does what the step asks.
static func meets(step: Dictionary, state: GardenState, move: int) -> bool:
	var cell := Garden.move_cell(move)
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
