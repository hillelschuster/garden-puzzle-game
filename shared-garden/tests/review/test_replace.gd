extends TestCase
## A new match asks before it takes the place of an unfinished one.

var _host: Control
var _save: PackedByteArray

const NEW := {"seats": [{"type": "bot", "id": "beginner"}, {"type": "human"}]}


func test_a_new_match_asks_first_and_each_answer_does_what_it_says() -> void:
	_open_app()
	var kept := MatchRecord.new()
	for i in 3:
		kept.moves.append(kept.state_at().legal_moves()[i])
	Save.keep_unfinished(kept)

	await _go("new_match")
	await _go("match", NEW.duplicate(true))
	var screen: Node = App.current_screen
	check(screen.replace_prompt != null, "it asks")
	await get_tree().create_timer(0.7).timeout
	check(screen.controller.gardeners.is_empty(), "and nobody plays meanwhile")
	var frame := _host.get_global_rect().grow(1.0)
	for button in [screen.replace_prompt.continue_button, screen.replace_prompt.start_button,
			screen.replace_prompt.cancel_button]:
		check(frame.encloses(button.get_global_rect()), button.text + " is on a small screen")

	screen.replace_prompt.cancel_button.pressed.emit()
	await _frames(3)
	check_eq(App.current, "new_match", "Cancel goes back")
	check(Save.unfinished_match().moves == kept.moves, "and keeps the match")

	await _go("match", NEW.duplicate(true))
	App.current_screen.replace_prompt.continue_button.pressed.emit()
	await _frames(3)
	check(App.current_screen.replace_prompt == null, "the old match opens without asking")
	check(App.current_screen.controller.record.moves.slice(0, 3) == kept.moves, "as it was left")
	App.back()
	await _frames(3)

	await _go("match", NEW.duplicate(true))
	screen = App.current_screen
	screen.replace_prompt.start_button.pressed.emit()
	await _frames(3)
	check(screen.replace_prompt == null, "the question is gone")
	check_eq(screen.controller.record.seats[0].get("id"), "beginner", "the new match runs")
	check_eq(screen.controller.gardeners.size(), 2, "with both gardeners")
	_close_app()


func test_nothing_is_asked_with_nothing_to_lose() -> void:
	_open_app()
	await _go("match", NEW.duplicate(true))
	check(App.current_screen.replace_prompt == null, "no unfinished match, no question")
	_close_app()


func _go(screen: String, params: Dictionary = {}) -> void:
	App.goto(screen, params)
	await _frames(3)


func _open_app() -> void:
	_save = FileAccess.get_file_as_bytes(Save.PATH)
	Save.set_value("match", "current", {})
	_host = Control.new()
	_host.size = Vector2(390, 750)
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
	var file := FileAccess.open(Save.PATH, FileAccess.WRITE)
	file.store_buffer(_save)
	file.close()
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
