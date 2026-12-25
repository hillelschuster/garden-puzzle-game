extends TestCase
## The replay: the steps of a match, the screen a person taps through, and the clip's plan.

const Steps := preload("res://replay/replay_steps.gd")
const Clip := preload("res://replay/season_clip.gd")
## The sample match of the design document.
const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]
const SPEED := 8.0

var _host: Control


func _record(count: int = 24) -> MatchRecord:
	var record := MatchRecord.new()
	record.moves = PackedInt32Array(SAMPLE.slice(0, count))
	return record


func test_every_planting_and_season_is_a_step() -> void:
	var record := _record()
	var steps := Steps.build(record)
	check_eq(steps.size(), 29, "start, 24 plantings, 4 season turns")
	for season in 4:
		check_eq(steps[7 * (season + 1)]["kind"], Steps.SEASON, "season %d turns after 6 plantings" % season)
		check_eq(steps[7 * season + 6]["done"], 6, "the last planting is shown before anything resolves")
	var last: GardenState = steps[28]["state"]
	check_eq(last.cells_string(), record.state_at().cells_string(), "ends on the final bed")
	check_eq(Array(last.score), Array(record.state_at().score), "with the final score")


func test_a_short_or_damaged_record_still_shows() -> void:
	check_eq(Steps.build(_record(0)).size(), 1, "only the start")
	check_eq(Steps.build(_record(8)).size(), 10, "8 plantings and one season")
	var damaged := _record(3)
	damaged.moves.append(damaged.moves[0])  # the plot is taken
	check_eq(Steps.build(damaged).size(), 4, "stops at the move that cannot be")


func test_the_clip_lasts_ten_seconds() -> void:
	var record := _record()
	var shots := Clip.plan(record)
	var total := 0
	for shot in shots:
		total += shot["length"]
		check(shot["length"] >= Clip.SHORTEST, "every moment is long enough to be shown")
	check_eq(total, 1000, "hundredths of a second")
	check_eq(shots[0]["step"], 0, "starts on the new bed")
	check_eq(shots[shots.size() - 1]["step"], 28, "ends on the last season")
	check(shots.any(func(s): return s["at"] >= 0.0), "shows the seasons turning")


func test_the_clip_calls_nobody_you() -> void:
	var seats := [{"type": "human"}, {"type": "bot", "id": "beginner"}]
	check_eq(Clip.clip_name(seats, 0), Strings.t("board.dark_pots"), "the person by pot colour")
	check_eq(Clip.clip_name(seats, 1), Strings.t("neighbours.beginner"), "the neighbour by name")
	check_eq(Clip.win_line(seats, 0), Strings.t("board.win_pots", {"name": Strings.t("board.dark_pots")}), "pots win")


func test_sharing_is_refused_off_the_phone() -> void:
	check(not Share.text("hello"), "no share sheet here")
	check(not Share.file("user://nothing.gif", "image/gif"), "no file, no share")


func test_stepping_forward_and_back() -> void:
	var screen: Node = await _open({"record": _record()})
	Engine.time_scale = SPEED
	check_eq(screen.index, 0, "starts at the start")
	check(screen.previous_button.disabled, "nothing before the start")
	screen.next_button.pressed.emit()
	check_eq(screen.index, 1, "one planting")
	check_eq(int(screen.view._state.kind[Garden.move_cell(SAMPLE[0])]), Garden.move_plant(SAMPLE[0]), "it is on the bed")
	screen.previous_button.pressed.emit()
	check_eq(screen.index, 0, "and back")
	screen.show_step(6)
	screen.next_button.pressed.emit()
	check_eq(screen.index, 7, "the season step")
	check(screen.is_turning(), "the season turns in front of you")
	await _until(func(): return not screen.is_turning())
	var after: GardenState = screen.steps[7]["state"]
	check_eq(screen.view._state.cells_string(), after.cells_string(), "ends on the bed after the turn")
	check_eq(Array(screen.header.score), Array(after.score), "and its score")
	# Leaving a turn half way shows the moment asked for.
	screen.show_step(13)
	screen.next_button.pressed.emit()
	screen.previous_button.pressed.emit()
	await _frames(4)
	check_eq(screen.index, 13, "back on the planting")
	var shown: GardenState = screen.steps[13]["state"]
	check_eq(screen.view._state.cells_string(), shown.cells_string(), "the cut turn leaves no trace")
	check_eq(Array(screen.header.score), Array(shown.score), "nor in the score")
	_close()


func test_play_runs_to_the_end_and_the_line_jumps() -> void:
	var screen: Node = await _open({"record": _record()})
	Engine.time_scale = SPEED
	screen.strip.size = Vector2(374, 36)
	check_eq(screen.strip.step_at(screen.strip.x_of(14)), 14, "a tap finds its step")
	screen.strip.picked.emit(22)
	check_eq(screen.index, 22, "jumps")
	screen.play_button.pressed.emit()
	await _until(func(): return not screen.playing)
	check_eq(screen.index, 28, "plays to the end")
	check_eq(screen.play_button.text, Strings.t("replay.again"), "offers it again")
	check(screen.info.text.contains(BoardText.win_line(screen.record.seats, screen.record.state_at().winner())), "says who won")
	_close()


func test_a_clip_that_cannot_be_drawn_says_so() -> void:
	var screen: Node = await _open({"record": _record()})
	await screen.share_clip()  # the tests run with no screen to draw on
	check_eq(screen.status.text, Strings.t("replay.failed"), "says so")
	check(not screen.share_button.disabled, "and can be tried again")
	_close()


func test_the_screen_fits_a_short_phone() -> void:
	var screen: Node = await _open({"record": _record(), "step": 28})
	screen.status.visible = true
	screen.status.text = Strings.t("replay.unavailable")
	await _frames(2)
	var needed: Vector2 = screen.get_node("Layout").get_combined_minimum_size()
	check(needed.y + 14.0 <= 660.0, "height needed: %d" % needed.y)
	check(needed.x + 16.0 <= 390.0, "width needed: %d" % needed.x)
	_close()


func _open(params: Dictionary) -> Node:
	_host = Control.new()
	_host.size = Vector2(390, 844)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("replay", params)
	await _frames(3)
	return App.current_screen


func _close() -> void:
	Engine.time_scale = 1.0
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(done: Callable) -> void:
	var started := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - started < 60000:
		await get_tree().process_frame
	check(done.call(), "finished in time")
