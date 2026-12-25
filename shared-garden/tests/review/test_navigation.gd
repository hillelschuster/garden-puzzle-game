extends TestCase
## Where Back leads.

var _host: Control


func test_back_from_the_replay_returns_to_the_result() -> void:
	_open_app()
	var finished := _finished()
	await _go("almanac")
	await _go("result", {"record": finished})
	await _go("replay", {"record": finished})
	await _back("result")
	check(App.current_screen.rematch_button != null, "with its rematch button")
	await _back("almanac")
	await _back("home")
	_close_app()


func test_back_does_not_walk_in_circles() -> void:
	_open_app()
	await _go("friends")
	await _go("result", {"record": _finished()})
	await _go("friends")  # as "Rematch" does after a friend match
	await _back("home")
	_close_app()


func test_a_rematch_leaves_the_finished_match_behind() -> void:
	var save: Variant = Save.get_value("match", "current", {})
	Save.set_value("match", "current", {})  # else a new match asks before it starts
	_open_app()
	await _go("new_match")
	await _go("match", {"seats": [{"type": "human"}, {"type": "human"}]})
	await _go("result", {"record": _finished()})
	App.current_screen.rematch_button.pressed.emit()
	await _frames(3)
	check_eq(App.current, "match", "the rematch opens")
	await _back("new_match")
	await _back("home")
	_close_app()
	Save.set_value("match", "current", save)


func _finished() -> MatchRecord:
	var record := MatchRecord.new()
	for i in 24:
		record.moves.append(record.state_at().legal_moves()[0])
	return record


func _go(screen: String, params: Dictionary = {}) -> void:
	App.goto(screen, params)
	await _frames(3)


func _back(expected: String) -> void:
	App.back()
	await _frames(3)
	check_eq(App.current, expected, "Back leads here")


func _open_app() -> void:
	_host = Control.new()
	_host.size = Vector2(390, 844)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("home")


func _close_app() -> void:
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
