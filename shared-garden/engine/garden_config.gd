class_name GardenConfig
extends RefCounted
## The numbers of a match. Defaults are the version 1 rules
## (rule set "recommended" in reference/rules.py). Treat as read-only once a match starts.

var size: int = 7
var pond_cells: Array[int] = [18]                 ## row 2, column 4 (counting from 0)
var stock: Array[int] = [3, 3, 2, 2, 2, 2]        ## seeds per gardener, order = Garden.PLANTS
var points: Array[int] = [1, 0, 0, 3, 2, 2]       ## points per season, order = Garden.PLANTS
var seasons: int = 4
var turn_order: Array[String] = ["ABBAAB", "BAABBA"]  ## per season, repeating. A = player 0
var rose_range: int = 2                           ## Manhattan distance from rose to hive
var first_bonus: int = 1                          ## player 0 starts with this and also wins ties

var _orth: Array[PackedInt32Array] = []
var _near: Array[PackedInt32Array] = []
var _tables_key := Vector2i(-1, -1)


func cell_count() -> int:
	return size * size


func plantings_per_season() -> int:
	return turn_order[0].length()


## Cells sharing a side, in the order up, left, right, down.
func neighbours(cell: int) -> PackedInt32Array:
	_build_tables()
	return _orth[cell]


## Cells within rose_range steps of cell (not counting itself).
func hive_reach(cell: int) -> PackedInt32Array:
	_build_tables()
	return _near[cell]


func _build_tables() -> void:
	var key := Vector2i(size, rose_range)
	if _tables_key == key:
		return
	_orth.clear()
	_near.clear()
	for i in cell_count():
		@warning_ignore("integer_division")
		var r := i / size
		var c := i % size
		var orth := PackedInt32Array()
		var near := PackedInt32Array()
		for j in cell_count():
			if j == i:
				continue
			@warning_ignore("integer_division")
			var d := absi(j / size - r) + absi(j % size - c)
			if d == 1:
				orth.append(j)
			if d <= rose_range:
				near.append(j)
		_orth.append(orth)
		_near.append(near)
	_tables_key = key


func to_dict() -> Dictionary:
	return {
		"size": size, "pond_cells": pond_cells.duplicate(), "stock": stock.duplicate(),
		"points": points.duplicate(), "seasons": seasons, "turn_order": turn_order.duplicate(),
		"rose_range": rose_range, "first_bonus": first_bonus,
	}


static func from_dict(d: Dictionary) -> GardenConfig:
	var c := GardenConfig.new()
	c.size = int(d.get("size", c.size))
	c.seasons = int(d.get("seasons", c.seasons))
	c.rose_range = int(d.get("rose_range", c.rose_range))
	c.first_bonus = int(d.get("first_bonus", c.first_bonus))
	if d.has("pond_cells"):
		c.pond_cells.assign(d["pond_cells"].map(func(v): return int(v)))
	if d.has("stock"):
		c.stock.assign(d["stock"].map(func(v): return int(v)))
	if d.has("points"):
		c.points.assign(d["points"].map(func(v): return int(v)))
	if d.has("turn_order"):
		c.turn_order.assign(d["turn_order"])
	return c
