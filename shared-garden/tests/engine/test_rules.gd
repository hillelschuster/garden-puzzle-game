extends TestCase
## Small hand-made positions, one per rule, and the data formats other blocks rely on.

const EMPTY_ROWS := "......."


## Seven rows of seven; the pond is at row 2, column 4 (counting from 0).
func _state(rows: Array, extra: Dictionary = {}) -> GardenState:
	var d := {"cells": "".join(rows)}
	d.merge(extra)
	return GardenState.from_dict(d)


func _dead_cells(state: GardenState) -> Dictionary:
	var out := {}
	for dead in state.forecast().all_withered():
		out[dead["cell"]] = dead["reason"]
	return out


func test_each_plant_has_its_reason_to_wither() -> void:
	var state := _state([
		"R......",
		"..F....",
		"....~..",
		"L......",
		"M......",
		".......",
		"......S",
	])
	var dead := _dead_cells(state)
	check_eq(dead.get(0), Garden.Reason.NO_HIVE, "rose without hive")
	check_eq(dead.get(9), Garden.Reason.NO_SHADE, "fern in the sun")
	check_eq(dead.get(21), Garden.Reason.MINT, "lettuce next to mint")
	check(not dead.has(48), "a lone sunflower lives")


func test_a_withered_sunflower_casts_no_shade() -> void:
	# The two sunflowers shade each other, so both wither and the fern loses its shade.
	var state := _state([".......", "SSF....", "....~..", EMPTY_ROWS, EMPTY_ROWS, EMPTY_ROWS, EMPTY_ROWS])
	var dead := _dead_cells(state)
	check_eq(dead.size(), 3, "both sunflowers and the fern")
	check_eq(dead.get(9), Garden.Reason.NO_SHADE, "fern")


func test_compost_protects_for_one_season() -> void:
	var state := _state(["*......", EMPTY_ROWS, "....~..", EMPTY_ROWS, EMPTY_ROWS, EMPTY_ROWS, EMPTY_ROWS])
	state.apply(Garden.move(Garden.ROSE, 0))
	check(_dead_cells(state).is_empty(), "rose on compost skips the check")


func test_turn_order_and_start_score() -> void:
	var state := GardenState.new_game()
	var order := ""
	for ply in 6:
		order += "AB"[state.player_at(0, ply)]
	check_eq(order, "ABBAAB", "season 1")
	check_eq(state.player_at(1, 0), 1, "season 2 is the mirror")
	check_eq(Array(state.score), [1, 0], "first gardener starts with one point")
	check_eq(state.legal_moves().size(), 48 * 6, "48 free plots, 6 seeds")


func test_moves_round_trip() -> void:
	var m := Garden.move(Garden.FERN, 30)
	check_eq(Garden.move_plant(m), Garden.FERN, "plant")
	check_eq(Garden.move_cell(m), 30, "cell")


func test_position_and_record_round_trip() -> void:
	var record := MatchRecord.new()
	var state := GardenState.new_game()
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in 15:
		var moves := state.legal_moves()
		var m := moves[random.randi() % moves.size()]
		state.apply(m)
		record.moves.append(m)
	var copy := GardenState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check_eq(copy.to_dict(), state.to_dict(), "position")
	var loaded := MatchRecord.from_json(record.to_json())
	check_eq(loaded.state_at().to_dict(), state.to_dict(), "record")


func test_report_adds_up() -> void:
	var state := _state([
		"SF.....",
		"...H...",
		"...R~..",
		"L......",
		"M......",
		".......",
		".......",
	])
	state.ply = 5
	var report := state.apply(Garden.move(Garden.FERN, 48), true)
	var points := [report.score_before[0], report.score_before[1]]
	for entry in report.scored:
		points[entry["player"]] += entry["points"]
	check_eq(points, Array(report.score_after), "scored entries explain the score")
	check(report.spreads.size() == 1, "the one mint spreads once")
	check_eq(state.season, 1, "the season turned")


func test_resolved_matches_the_forecast() -> void:
	var state := GardenState.new_game()
	for i in 23:
		state.apply(state.legal_moves()[(i * 7) % state.legal_moves().size()])
		var report := state.forecast()
		var quick := state.resolved()
		check_eq(quick.kind, report.after.kind, "the same bed")
		check_eq(quick.score, report.after.score, "the same points")
