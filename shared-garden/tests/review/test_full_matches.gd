extends TestCase
## Whole matches through the real screens against every neighbour, from both seats: tapping
## like a person, skipping some season turns, and leaving once to continue from home.

const Neighbours := preload("res://neighbours/neighbours.gd")
const SPEED := 8.0

var _host: Control
var _save: PackedByteArray
var _rng := RandomNumberGenerator.new()


func test_a_full_match_against_every_neighbour_from_both_seats() -> void:
	_rng.seed = 5
	_open_app()
	Engine.time_scale = SPEED
	for id in Neighbours.LADDER:
		for seat in 2:
			var seats := [{"type": "human"}, {"type": "bot", "id": id}]
			if seat == 1:
				seats.reverse()
			await _play(seats, "%s, person in seat %d" % [id, seat])
	Engine.time_scale = 1.0
	_close_app()


func _play(seats: Array, which: String) -> void:
	Save.set_value("match", "current", {})
	Save.set_value("history", "matches", [])
	App.goto("home")
	await _frames(2)
	App.goto("match", {"seats": seats})
	await _frames(3)
	# Both gardeners have planted by the second move, so there is something to keep.
	var leave_at := _rng.randi_range(2, 22)
	var left := false
	var started := Time.get_ticks_msec()
	while App.current != "result" and Time.get_ticks_msec() - started < 90000:
		await get_tree().process_frame
		if App.current != "match":
			continue
		var screen: Node = App.current_screen
		var controller: MatchController = screen.controller
		if not left and controller.record.moves.size() >= leave_at and not controller.state.is_over():
			left = true
			var planted := controller.record.moves.duplicate()
			App.back()
			await _frames(3)
			check_eq(App.current, "home", which + ": Back leaves")
			check(App.current_screen.buttons.has("continue_match"), which + ": home offers to go on")
			if not App.current_screen.buttons.has("continue_match"):
				return
			App.current_screen.buttons["continue_match"].pressed.emit()
			await _frames(3)
			var again: MatchRecord = App.current_screen.controller.record
			check(again.moves.slice(0, planted.size()) == planted, which + ": nothing was lost")
			continue
		if screen.can_plant():
			_plant(screen, which)
		elif screen.get_children().any(func(node): return node is SeasonAnimator) and _rng.randf() < 0.02:
			screen.primary.pressed.emit()  # "Skip"
	check_eq(App.current, "result", which + ": reaches the result")
	if App.current != "result":
		return
	var record: MatchRecord = App.current_screen.get_meta("params")["record"]
	var state := record.state_at()
	check(state.is_over() and record.moves.size() == 24, which + ": four whole seasons")
	check_eq(App.current_screen.winner_label.text, BoardText.win_line(record.seats, state.winner()),
		which + ": winner")
	check_eq(Save.finished_matches().size(), 1, which + ": written down once")
	check(Save.unfinished_match() == null, which + ": nothing left to continue")


## A seed and a plot by chance, then confirm, as fingers would.
func _plant(screen: Node, which: String) -> void:
	var state: GardenState = screen.controller.state
	var moves := state.legal_moves()
	var move := moves[_rng.randi() % moves.size()]
	var cell := Garden.move_cell(move)
	screen.cards[Garden.PLANTS.find(Garden.move_plant(move))].pressed.emit()
	screen.view.cell_tapped.emit(cell)
	check_eq(screen.pending_cell(), cell, which + ": the plot is chosen")
	screen.primary.pressed.emit()


func _open_app() -> void:
	_save = FileAccess.get_file_as_bytes(Save.PATH)
	_host = Control.new()
	_host.size = Vector2(390, 844)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null


func _close_app() -> void:
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()
	var file := FileAccess.open(Save.PATH, FileAccess.WRITE)
	file.store_buffer(_save)
	file.close()
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
