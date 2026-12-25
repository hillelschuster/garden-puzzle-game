extends RefCounted
## A finished match as a list of moments to look at: the start, every planting, and the turn of
## every season. Built from the record through the engine; no rule is worked out here.
## Each step: {kind, state, season, done, move}, plus {player, plant, cell} for a planting and
## {report} for a season turn. "done" is the number of plantings made in that season.

const START := &"start"
const PLANT := &"plant"
const SEASON := &"season"


static func build(record: MatchRecord) -> Array[Dictionary]:
	var state := record.start_state()
	var cells := state.config.cell_count()
	var steps: Array[Dictionary] = [
		{"kind": START, "state": state.clone(), "season": state.season, "done": state.ply, "move": 0}]
	for i in record.moves.size():
		var move := record.moves[i]
		if state.is_over() or not state.is_legal(move):
			break  # a damaged record shows as far as it makes sense
		var player := state.to_move()
		var season := state.season
		var report := state.apply(move, true)
		# A season's last planting is shown as it stands before anything resolves.
		var planted: GardenState = report.before if report != null else state.clone()
		steps.append({
			"kind": PLANT, "state": planted, "season": season, "done": planted.ply, "move": i + 1,
			"player": player,
			"plant": 0 if move == Garden.SKIP else Garden.move_plant(move, cells),
			"cell": -1 if move == Garden.SKIP else Garden.move_cell(move, cells),
		})
		if report != null:
			steps.append({
				"kind": SEASON, "state": report.after, "season": season, "done": planted.ply,
				"move": i + 1, "report": report,
			})
	return steps
