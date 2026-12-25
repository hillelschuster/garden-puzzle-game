extends TestCase
## Nothing a person did is lost by leaving at a bad moment.

var _host: Control
var _save: PackedByteArray


func test_leaving_while_the_last_season_turns_still_counts_the_match() -> void:
	_open_app()
	var record := MatchRecord.new()
	for i in 22:
		var moves := record.state_at().legal_moves()
		record.moves.append(moves[(i * 7) % moves.size()])
	var played := Save.finished_matches().size()
	App.goto("match", {"record": record})
	await _frames(3)
	var screen: Node = App.current_screen
	await _plant_first_legal(screen)  # the 23rd planting: the match is kept
	check(Save.unfinished_match() != null, "kept after a planting")
	await _plant_first_legal(screen)  # the last one
	check_eq(App.current, "match", "the last season is still turning")
	App.back()
	await _frames(3)
	check_eq(App.current, "home", "left during the turn")
	check_eq(Save.finished_matches().size(), played + 1, "the match is in the history")
	check(Save.unfinished_match() == null, "and is not offered again")
	await get_tree().create_timer(0.5).timeout
	check_eq(Save.finished_matches().size(), played + 1, "once")
	_close_app()


func test_a_computer_that_plants_first_does_not_push_out_the_kept_match() -> void:
	_open_app()
	var kept := MatchRecord.new()
	for i in 3:
		kept.moves.append(kept.state_at().legal_moves()[i])
	Save.keep_unfinished(kept)
	App.goto("match", {"seats": [{"type": "bot", "id": "beginner"}, {"type": "human"}]})
	await _frames(3)
	var screen: Node = App.current_screen
	screen.replace_prompt.start_button.pressed.emit()
	var started := Time.get_ticks_msec()
	while not screen.can_plant() and Time.get_ticks_msec() - started < 10000:
		await get_tree().process_frame
	check_eq(screen.controller.record.moves.size(), 1, "the computer planted")
	App.back()
	await _frames(3)
	var now := Save.unfinished_match()
	check(now != null and now.moves == kept.moves, "the earlier match is still the kept one")
	# Once the person plants, the new match is the one to continue.
	App.goto("match", {"seats": [{"type": "bot", "id": "beginner"}, {"type": "human"}]})
	await _frames(3)
	screen = App.current_screen
	screen.replace_prompt.start_button.pressed.emit()
	started = Time.get_ticks_msec()
	while not screen.can_plant() and Time.get_ticks_msec() - started < 10000:
		await get_tree().process_frame
	var free: int = screen.controller.state.legal_moves()[0]
	screen.view.cell_tapped.emit(Garden.move_cell(free))
	screen.primary.pressed.emit()
	await _frames(3)
	now = Save.unfinished_match()
	check(now != null and now.seats[0].get("type") == "bot", "the new match is kept")
	App.back()
	await _frames(3)
	_close_app()


func test_the_save_is_swapped_in_whole() -> void:
	_open_app()
	Save.set_value("review", "value", 7)
	check(not FileAccess.file_exists(Save.TEMP_PATH), "no half-written file is left")
	var cfg := ConfigFile.new()
	check_eq(cfg.load(Save.PATH), OK, "the save reads back")
	check_eq(cfg.get_value("review", "value", 0), 7, "with what was just written")
	_close_app()


func _plant_first_legal(screen: Node) -> void:
	var move: int = screen.controller.state.legal_moves()[0]
	screen.cards[Garden.PLANTS.find(Garden.move_plant(move))].pressed.emit()
	screen.view.cell_tapped.emit(Garden.move_cell(move))
	screen.primary.pressed.emit()
	await _frames(3)


## A clean save and an app to tap in; _close_app() puts the save back.
func _open_app() -> void:
	_save = FileAccess.get_file_as_bytes(Save.PATH)
	Save.set_value("match", "current", {})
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
	var file := FileAccess.open(Save.PATH, FileAccess.WRITE)
	file.store_buffer(_save)
	file.close()
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
