extends TestCase
## The gate: engine/ plays recorded games exactly as reference/rules.py did.
## CI writes the games with reference/gen_fixtures.py and passes the file in PARITY_FILE.


func test_recorded_games_match() -> void:
	var path := OS.get_environment("PARITY_FILE")
	var file := FileAccess.open(path, FileAccess.READ)
	check(file != null, "PARITY_FILE is not set or cannot be read")
	if file == null:
		return
	var games := 0
	while not file.eof_reached() and failures.is_empty():
		var line := file.get_line()
		if line.is_empty():
			continue
		_replay(games, JSON.parse_string(line))
		games += 1
	check(games >= 3000, "only %d games were checked" % games)
	print("parity: %d games checked" % games)


func _replay(game: int, data: Dictionary) -> void:
	var state := GardenState.new_game()
	var snaps: Array = data["snaps"]
	var forecasts: Array = data["forecasts"]
	var next_snap := 0
	var next_forecast := 0
	for i in data["moves"].size():
		var move := int(data["moves"][i])
		var where := "game %d move %d" % [game, i]
		var legal := state.legal_moves()
		var total := 0
		for m in legal:
			total += m
		var turn: Array = data["turns"][i]
		if state.to_move() != int(turn[0]) or legal.size() != int(turn[1]) or total != int(turn[2]):
			check(false, "%s: turn or legal moves differ (%d, %d, %d) vs %s" % [where, state.to_move(), legal.size(), total, turn])
			return
		if not state.is_legal(move):
			check(false, "%s: %d is not legal here" % [where, move])
			return
		var ends_season := state.ply == state.config.plantings_per_season() - 1
		# Every third game goes through the reporting path too; it must not change anything.
		var report := state.apply(move, game % 3 == 0)
		if ends_season and game % 3 == 0:
			check(report != null and report.after.cells_string() == state.cells_string(), where + ": report.after differs")
		if next_forecast < forecasts.size() and int(forecasts[next_forecast]["at"]) == i + 1:
			var expected: Array = forecasts[next_forecast]["withers"].map(func(v): return int(v))
			var actual: Array = []
			var before := state.cells_string()
			for dead in state.forecast().all_withered():
				actual.append(dead["cell"])
			actual.sort()
			if actual != expected:
				check(false, "%s: forecast %s vs %s" % [where, actual, expected])
				return
			check_eq(state.cells_string(), before, where + ": forecast changed the position")
			next_forecast += 1
		if next_snap < snaps.size() and int(snaps[next_snap]["at"]) == i + 1:
			if not _same(state, snaps[next_snap], where):
				return
			next_snap += 1
	check_eq(next_snap, snaps.size(), "game %d: snapshots checked" % game)
	check_eq(state.is_over(), true, "game %d: over" % game)
	check_eq(state.winner(), int(data["winner"]), "game %d: winner" % game)


func _same(state: GardenState, snap: Dictionary, where: String) -> bool:
	var protected: Array = []
	for c in state.config.cell_count():
		if state.exempt[c] == 1:
			protected.append(c)
	var expected_protected: Array = snap["protected"].map(func(v): return int(v))
	var score: Array = snap["score"].map(func(v): return int(v))
	var stock: Array = snap["stock"].map(func(v): return int(v))
	var ok: bool = state.cells_string() == snap["cells"] and protected == expected_protected \
		and Array(state.score) == score and Array(state.stock) == stock
	check(ok, "%s: position differs\n got %s %s %s\nwant %s %s %s" % [
		where, state.cells_string(), state.score, protected, snap["cells"], score, expected_protected])
	return ok
