extends TestCase
## The daily puzzle: every shipped puzzle replayed in the game's engine, the streak, and the
## screen as a person uses it.

const Puzzle := preload("res://daily/daily_puzzle.gd")
const Progress := preload("res://daily/daily_progress.gd")

const DAY := 30000  ## a day far from today, so these tests leave real results alone

var _host: Control


func test_a_year_of_puzzles_each_solved_by_the_engine() -> void:
	check_eq(Puzzle.count(), 365, "a year of puzzles")
	var beds := {}
	for number in range(1, Puzzle.count() + 1):
		var start := Puzzle.start(number)
		beds[start.cells_string()] = true
		var seeds := 0
		for plant in Garden.PLANTS:
			seeds += start.seeds_left(0, plant)
		check_eq(seeds, 3, "three seeds in puzzle %d" % number)
		check(not Puzzle.is_won(_after_nothing(start)), "puzzle %d is not won by doing nothing" % number)
		var state := start.clone()
		for move in Puzzle.solution(number):
			check(state.is_legal(move), "puzzle %d: the solution is legal" % number)
			if not state.is_legal(move):
				return
			state.apply(move)
		check(Puzzle.is_won(state), "puzzle %d: the solution wins" % number)
		check_eq(state.score[0] - state.score[1], 1, "puzzle %d: by one point" % number)
		if not failures.is_empty():
			return
	check_eq(beds.size(), 365, "no bed comes twice")


## The generator counts winning ways with its own code. Count a few again here, trying every
## way there is, so the engine and the generator are known to agree on what wins.
func test_the_winning_ways_are_counted_right() -> void:
	var smallest: Array = []
	for number in range(1, Puzzle.count() + 1):
		var free := Puzzle.start(number).cells_string().count(".") + Puzzle.start(number).cells_string().count("*")
		smallest.append([free, number])
	smallest.sort()
	for entry in smallest.slice(0, 3):
		var number: int = entry[1]
		var found := {}
		var best := [-1000]
		_try_all(Puzzle.start(number), [], found, best)
		check_eq(best[0], 1, "puzzle %d: nothing beats a one point win" % number)
		check_eq(found.size(), Puzzle.winning_ways(number), "puzzle %d: winning ways" % number)


func test_the_day_picks_the_puzzle() -> void:
	var first := Puzzle.day_of(Puzzle.FIRST_DAY)
	check_eq(Puzzle.number_of(first), 1, "the first day")
	check_eq(Puzzle.number_of(first + 9), 10, "nine days on")
	check_eq(Puzzle.number_of(first - 100), 1, "a clock set back")
	check_eq(Puzzle.line(366), Puzzle.line(1), "the year comes round")
	check_eq(Puzzle.day_of({"year": 2027, "month": 1, "day": 1}) - first, 7, "days are calendar days")


func test_the_streak_counts_days_in_a_row() -> void:
	var solved := {"solved": true}
	var all := {"10": solved, "11": solved, "12": solved, "14": solved, "15": {"solved": false}}
	check_eq(Progress.streak(all, 12), 3, "three in a row")
	check_eq(Progress.streak(all, 13), 3, "still alive the next day")
	check_eq(Progress.streak(all, 14), 1, "a missed day starts again")
	check_eq(Progress.streak(all, 15), 1, "today unsolved keeps yesterday's")
	check_eq(Progress.streak(all, 16), 0, "and then it is gone")
	check_eq(Progress.streak({}, 16), 0, "nothing yet")
	check_eq(Progress.date_of(Puzzle.day_of({"year": 2027, "month": 3, "day": 5})), "2027-03-05",
		"the date the almanac reads")


func test_a_puzzle_is_solved_by_tapping() -> void:
	var kept := _keep_save()
	Save.set_value("daily", "results", {})
	Save.set_value("daily", "streak", 0)
	Save.set_value("daily", "best", 0)
	Save.set_value("daily", "last_solved", "")
	var screen: Node = await _open({"today": DAY})
	var solution := Puzzle.solution(screen.number)
	check(screen.primary.disabled, "the year cannot end with seeds in hand")

	# A try that fails: seeds on the first plots that do not win.
	var wrong := _losing_moves(Puzzle.start(screen.number))
	for move in wrong:
		_plant(screen, move)
	check_eq(screen.placed.size(), 3, "three planted")
	screen.view.cell_tapped.emit(Garden.move_cell(wrong[2]))
	check_eq(screen.placed.size(), 2, "tapping a new seed takes it back")
	_plant(screen, wrong[2])
	screen.secondary.pressed.emit()
	check_eq(screen.placed.size(), 2, "undo takes the last one back")
	_plant(screen, wrong[2])
	await _end(screen)
	check(not screen.is_solved(), "not solved")
	check_eq(screen.tries(), 1, "one try")
	check_eq(screen.primary.text, Strings.t("daily.retry"), "try again is offered")
	screen.primary.pressed.emit()
	check(screen.is_planting() and screen.placed.is_empty(), "an empty hand again")

	for move in solution:
		_plant(screen, move)
	await _end(screen)
	check(screen.is_solved(), "solved")
	check_eq(screen.tries(), 2, "on the second try")
	check(screen.card.visible, "the share card shows")
	check_eq(int(Save.get_value("daily", "streak", 0)), 1, "the almanac is told the streak")
	check_eq(int(Save.get_value("daily", "best", 0)), 1, "and the best one")
	check_eq(str(Save.get_value("daily", "last_solved", "")), Progress.date_of(DAY), "and the date")
	screen.primary.pressed.emit()
	check_eq(screen.last_shared, "Shared Garden puzzle #%d\n🍂🌹 solved on try 2\nStreak: 1 day" % screen.number,
		"the shared text gives nothing away")

	_close()
	var again: Node = await _open({"today": DAY})
	check(again.is_solved() and not again.is_planting(), "a solved day stays solved")
	_close()
	var next: Node = await _open({"today": DAY + 1})
	check(next.is_planting(), "the next day is a new puzzle")
	check_eq(next.streak_label.text, Strings.t("daily.streak_one"), "and shows the streak")
	for move in Puzzle.solution(next.number):
		_plant(next, move)
	await _end(next)
	check_eq(int(Save.get_value("daily", "streak", 0)), 2, "two days in a row")
	check_eq(int(Save.get_value("daily", "best", 0)), 2, "the best grows with it")
	_close()
	_restore_save(kept)


func test_the_screen_fits_a_phone() -> void:
	for height in [844.0, 790.0]:
		for params in [{"planted": 3}, {"finished": 6}]:
			params["today"] = DAY
			var screen: Node = await _open(params, height)
			var need: Vector2 = screen.get_node("Layout").get_combined_minimum_size()
			check(need.y <= height - 14.0 and need.x <= 374.0, "%s needs %s of 390 x %d" % [params, need, height])
			_close()


## The marks under the puzzle's name follow the plantings; a solved day shows its light and a
## line with the score in place of the entry.
func test_the_marks_follow_the_plantings() -> void:
	var planting: Node = await _open({"today": DAY, "planted": 2})
	check_eq(planting.marks.planted.size(), 2, "two pots among the marks")
	check(planting.marks.active and not planting.marks.solved, "a seed still waits")
	check(not planting.wash.visible, "no light while planting")
	check(not planting.outcome.visible, "the entry tells about the seeds")
	_close()
	var solved: Node = await _open({"today": DAY, "finished": 2})
	check_eq(solved.marks.planted.size(), 3, "three pots once solved")
	check(solved.marks.solved and not solved.marks.active, "standing in the light")
	check(solved.wash.visible, "warm light over the bed")
	check(solved.outcome.visible and not solved.entry.visible, "the score under the card")
	check(solved.outcome.text.contains(str(solved.header.score[0])), "with your points: " + solved.outcome.text)
	solved.view.cell_tapped.emit(24)
	check(solved.entry.visible, "a tapped plot is told about")
	_close()


func _keep_save() -> Dictionary:
	return {"results": Progress.results(), "streak": Save.get_value("daily", "streak", 0),
		"best": Save.get_value("daily", "best", 0),
		"last_solved": Save.get_value("daily", "last_solved", "")}


func _restore_save(kept: Dictionary) -> void:
	for key in kept:
		Save.set_value("daily", key, kept[key])


func _after_nothing(start: GardenState) -> GardenState:
	var report := start.forecast()
	return report.after


## Every set of three plantings from this position: `found` gets the sets that score best.
func _try_all(state: GardenState, moves: Array, found: Dictionary, best: Array) -> void:
	for move in state.legal_moves():
		# Plots in rising order, so each set is tried once.
		if not moves.is_empty() and Garden.move_cell(move) <= Garden.move_cell(moves[-1]):
			continue
		var next := state.clone()
		next.apply(move)
		if moves.size() < 2:
			_try_all(next, moves + [move], found, best)
			continue
		var margin: int = next.score[0] - next.score[1]
		if margin > best[0]:
			best[0] = margin
			found.clear()
		if margin == best[0]:
			found[moves + [move]] = true


func _losing_moves(start: GardenState) -> Array[int]:
	var state := start.clone()
	var out: Array[int] = []
	for i in 3:
		var moves := state.legal_moves()
		var pick := moves[0]
		for move in moves:
			var trial := state.clone()
			trial.apply(move)
			if i < 2 or not Puzzle.is_won(trial):
				pick = move
				break
		out.append(pick)
		if i < 2:
			state.apply(pick)
	return out


func _plant(screen: Node, move: int) -> void:
	for seed_card in screen.cards:
		if seed_card.plant == Garden.move_plant(move):
			seed_card.pressed.emit()
	screen.view.cell_tapped.emit(Garden.move_cell(move))


func _end(screen: Node) -> void:
	screen.primary.pressed.emit()
	var started := Time.get_ticks_msec()
	while not screen.secondary.visible and Time.get_ticks_msec() - started < 20000:
		await get_tree().process_frame


func _open(params: Dictionary, height: float = 844.0) -> Node:
	Engine.time_scale = 8.0
	_host = Control.new()
	_host.size = Vector2(390, height)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("daily", params)
	for i in 3:
		await get_tree().process_frame
	return App.current_screen


func _close() -> void:
	Engine.time_scale = 1.0
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()
