class_name GardenState
extends RefCounted
## One position of a match, and the rules that move it on. No screen code, no randomness.
## Mirrors reference/rules.py with the "recommended" rule set; CI checks the two agree.
## Read the arrays freely. Change a position only through apply().

var config: GardenConfig
var kind := PackedByteArray()      ## Garden kind per cell
var owner := PackedInt32Array()    ## 0 or 1, -1 where no plant
var compost := PackedByteArray()   ## 1 = a plant withered here (the plot is still free)
var exempt := PackedByteArray()    ## 1 = planted on compost, skips the next check
var stock := PackedInt32Array()    ## seeds left: stock[player * 6 + plant - 1]
var score := PackedInt32Array()    ## [player 0, player 1]
var season: int = 0                ## 0-based
var ply: int = 0                   ## plantings made this season


static func new_game(p_config: GardenConfig = null) -> GardenState:
	var s := GardenState.new()
	s.config = p_config if p_config != null else GardenConfig.new()
	var n := s.config.cell_count()
	s.kind.resize(n)
	s.owner.resize(n)
	s.owner.fill(-1)
	s.compost.resize(n)
	s.exempt.resize(n)
	for p in s.config.pond_cells:
		s.kind[p] = Garden.POND
	for player in 2:
		for i in 6:
			s.stock.append(s.config.stock[i])
	s.score = PackedInt32Array([s.config.first_bonus, 0])
	return s


func clone() -> GardenState:
	var s := GardenState.new()
	s.config = config
	s.kind = kind.duplicate()
	s.owner = owner.duplicate()
	s.compost = compost.duplicate()
	s.exempt = exempt.duplicate()
	s.stock = stock.duplicate()
	s.score = score.duplicate()
	s.season = season
	s.ply = ply
	return s


# ---- turn order --------------------------------------------------------------

## Who plants at this point of this season.
func player_at(p_season: int, p_ply: int) -> int:
	var row := config.turn_order[p_season % config.turn_order.size()]
	return 0 if row[p_ply] == "A" else 1


func to_move() -> int:
	return player_at(season, ply)


func first_player() -> int:
	return player_at(season, 0)


func is_over() -> bool:
	return season >= config.seasons


## 0 or 1 once the match is over, -1 before. There are no draws: player 0 wins ties.
func winner() -> int:
	if not is_over():
		return -1
	return 1 if score[1] > score[0] else 0


func seeds_left(player: int, plant: int) -> int:
	return stock[player * 6 + plant - 1]


# ---- moves -------------------------------------------------------------------

## A plot can be planted when it is empty (compost counts as empty).
func is_free(cell: int) -> bool:
	return kind[cell] == Garden.EMPTY


## Every legal move for the gardener to move. [Garden.SKIP] if there is no free plot.
func legal_moves() -> PackedInt32Array:
	var out := PackedInt32Array()
	if is_over():
		return out
	var n := config.cell_count()
	var base := to_move() * 6
	for i in 6:
		if stock[base + i] == 0:
			continue
		for c in n:
			if kind[c] == Garden.EMPTY:
				out.append(i * n + c)
	if out.is_empty():
		out.append(Garden.SKIP)
	return out


func is_legal(m: int) -> bool:
	if is_over():
		return false
	var n := config.cell_count()
	if m == Garden.SKIP:
		return legal_moves()[0] == Garden.SKIP
	if m < 0 or m >= 6 * n:
		return false
	@warning_ignore("integer_division")
	var plant_index := m / n
	return stock[to_move() * 6 + plant_index] > 0 and kind[m % n] == Garden.EMPTY


## Plays a move the caller knows is legal. When it was the season's last planting the season
## turns at once; with with_report = true the SeasonReport of that turn is returned, else null.
## Bots should leave with_report off.
func apply(m: int, with_report: bool = false) -> SeasonReport:
	assert(is_legal(m), "illegal move %d" % m)
	if m != Garden.SKIP:
		var n := config.cell_count()
		var player := to_move()
		var c := m % n
		@warning_ignore("integer_division")
		var plant_index := m / n
		stock[player * 6 + plant_index] -= 1
		kind[c] = plant_index + 1
		owner[c] = player
		exempt[c] = compost[c]
		compost[c] = 0
	ply += 1
	if ply < config.plantings_per_season():
		return null
	var report: SeasonReport = null
	if with_report:
		report = SeasonReport.new()
		report.season = season
		report.before = clone()
		report.score_before = score.duplicate()
	_end_season(report)
	ply = 0
	season += 1
	if report != null:
		report.score_after = score.duplicate()
		report.after = clone()
	return report


## What would happen if the season ended now: mint spread, deaths with reasons, points.
## The position itself is not changed. Use it for warnings and the mint preview.
func forecast() -> SeasonReport:
	var s := clone()
	var report := SeasonReport.new()
	report.season = s.season
	report.before = clone()
	report.score_before = score.duplicate()
	s._end_season(report)
	s.ply = 0
	s.season += 1
	report.score_after = s.score.duplicate()
	report.after = s
	return report


## A copy of the position with the season's end applied (mint spread, deaths, points) and no
## report, for computer players that judge thousands of positions. Season and ply stay as they are.
func resolved() -> GardenState:
	var s := clone()
	s._end_season(null)
	return s


# ---- shade -------------------------------------------------------------------

## 1 for every cell next to a sunflower on the board right now.
func shaded_cells(skip: PackedInt32Array = PackedInt32Array()) -> PackedByteArray:
	var shade := PackedByteArray()
	var n := config.cell_count()
	shade.resize(n)
	for c in n:
		if kind[c] == Garden.SUNFLOWER and not skip.has(c):
			for t in config.neighbours(c):
				shade[t] = 1
	return shade


# ---- end of season -----------------------------------------------------------

## Where mint is worth spreading: rival lettuce first (never your own), then most rival plants.
func _mint_value(cell: int, player: int) -> int:
	var v := 0
	var crowd := 0
	for t in config.neighbours(cell):
		var k := kind[t]
		if k == Garden.LETTUCE and exempt[t] == 0:
			v += 1 if owner[t] != player else -1
		if k != Garden.EMPTY and k != Garden.POND and owner[t] == 1 - player:
			crowd += 1
	return v * 10 + crowd


func _spread_mint(report: SeasonReport) -> void:
	var first := first_player()
	var n := config.cell_count()
	for player in [first, 1 - first]:
		var mints := PackedInt32Array()
		for c in n:
			if kind[c] == Garden.MINT and owner[c] == player:
				mints.append(c)
		for m in mints:
			var best := -1
			var best_value := 0
			for t in config.neighbours(m):
				if kind[t] == Garden.EMPTY:
					var v := _mint_value(t, player)
					if best < 0 or v > best_value:
						best = t
						best_value = v
			if best >= 0:
				kind[best] = Garden.MINT
				owner[best] = player
				compost[best] = 0
				exempt[best] = 0
				if report != null:
					report.spreads.append({"from": m, "to": best, "player": player})


func _end_season(report: SeasonReport) -> void:
	_spread_mint(report)
	var n := config.cell_count()
	var shade := shaded_cells()
	# Sunflowers first, all at once: one that withers casts no shade on the others.
	var dead_sunflowers := PackedInt32Array()
	for c in n:
		if kind[c] == Garden.SUNFLOWER and exempt[c] == 0 and shade[c] == 1:
			dead_sunflowers.append(c)
	var later_shade := shade if dead_sunflowers.is_empty() else shaded_cells(dead_sunflowers)
	if report != null:
		report.shade_at_start = shade
		report.shade_after = later_shade
		for c in n:
			if exempt[c] == 1:
				report.protected_cells.append(c)
	# Then every other plant, decided together before anything is removed.
	var dead := PackedInt32Array()
	var reasons := PackedInt32Array()
	for c in n:
		var k := kind[c]
		if k < Garden.ROSE or k > Garden.LETTUCE or exempt[c] == 1:
			continue
		var why := -1
		if k == Garden.FERN:
			if later_shade[c] == 0:
				why = Garden.Reason.NO_SHADE
		elif k == Garden.LETTUCE:
			for t in config.neighbours(c):
				if kind[t] == Garden.MINT:
					why = Garden.Reason.MINT
					break
		else:
			if later_shade[c] == 1:
				why = Garden.Reason.SHADED
			else:
				why = Garden.Reason.NO_HIVE
				for t in config.hive_reach(c):
					if kind[t] == Garden.HIVE:
						why = -1
						break
		if why >= 0:
			dead.append(c)
			reasons.append(why)
	for c in dead_sunflowers:
		if report != null:
			report.withered_sunflowers.append(
				{"cell": c, "player": owner[c], "plant": Garden.SUNFLOWER, "reason": Garden.Reason.SHADED})
		_wither(c)
	for i in dead.size():
		var c := dead[i]
		if report != null:
			report.withered.append(
				{"cell": c, "player": owner[c], "plant": int(kind[c]), "reason": reasons[i]})
		_wither(c)
	for c in n:
		var k := kind[c]
		if k == Garden.EMPTY or k == Garden.POND:
			continue
		exempt[c] = 0
		var p := config.points[k - 1]
		if p > 0:
			score[owner[c]] += p
			if report != null:
				report.scored.append({"cell": c, "player": owner[c], "plant": int(k), "points": p})


func _wither(c: int) -> void:
	kind[c] = Garden.EMPTY
	owner[c] = -1
	compost[c] = 1
	exempt[c] = 0


# ---- saving and authoring ----------------------------------------------------

## One character per cell: "." empty, "*" compost, "~" pond,
## "SMHRFL" player 0's plants, lower case player 1's.
func cells_string() -> String:
	var out := ""
	for c in config.cell_count():
		var k := kind[c]
		if k == Garden.EMPTY:
			out += "*" if compost[c] == 1 else "."
		elif k == Garden.POND:
			out += "~"
		else:
			out += Garden.LETTERS[k] if owner[c] == 0 else Garden.LETTERS[k].to_lower()
	return out


## Full position, for lessons, daily puzzles and saves.
func to_dict() -> Dictionary:
	var protected: Array = []
	for c in config.cell_count():
		if exempt[c] == 1:
			protected.append(c)
	return {
		"config": config.to_dict(), "cells": cells_string(), "protected": protected,
		"stock": Array(stock), "score": Array(score), "season": season, "ply": ply,
	}


## Builds a position from to_dict() output or hand-written data. Only "cells" is required;
## missing stock means the full stock, missing score means a fresh match's score.
static func from_dict(d: Dictionary) -> GardenState:
	var s := new_game(GardenConfig.from_dict(d.get("config", {})))
	var cells: String = d["cells"]
	assert(cells.length() == s.config.cell_count(), "cells string has the wrong length")
	for c in cells.length():
		var ch := cells[c]
		s.kind[c] = Garden.EMPTY
		if ch == "*":
			s.compost[c] = 1
		elif ch == "~":
			s.kind[c] = Garden.POND
		elif ch != ".":
			var k := Garden.LETTERS.find(ch.to_upper())
			assert(k > 0, "unknown plant letter " + ch)
			s.kind[c] = k
			s.owner[c] = 0 if ch == ch.to_upper() else 1
	for c in d.get("protected", []):
		s.exempt[int(c)] = 1
	if d.has("stock"):
		for i in 12:
			s.stock[i] = int(d["stock"][i])
	if d.has("score"):
		s.score = PackedInt32Array([int(d["score"][0]), int(d["score"][1])])
	s.season = int(d.get("season", 0))
	s.ply = int(d.get("ply", 0))
	return s
