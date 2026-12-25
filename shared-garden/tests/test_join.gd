extends TestCase
## Leaving a match with the Back button keeps it, and the home screen offers it again.


func test_back_keeps_an_unfinished_match() -> void:
	Save.set_value("match", "current", {})
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	App.current = ""
	App.current_screen = null
	App.goto("home")
	await _frames(2)
	App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]})
	await _frames(3)
	var screen: Node = App.current_screen
	screen.view.cell_tapped.emit(0)
	screen.primary.pressed.emit()
	await _frames(3)
	App.back()
	await _frames(3)
	check_eq(App.current, "home", "back leaves the match")
	var kept := Save.unfinished_match()
	check(kept != null, "the match is kept")
	if kept != null:
		check_eq(kept.moves.size(), 1, "with its planting")
		App.goto("match", {"record": kept})
		await _frames(3)
		check_eq(App.current_screen.controller.state.kind[0], Garden.SUNFLOWER, "and can go on")
		Save.forget_unfinished(kept)
	check(Save.unfinished_match() == null, "a finished match is forgotten")
	App.host = null
	App.current = ""
	App.current_screen = null
	host.queue_free()


func test_a_finished_friend_match_offers_a_rematch() -> void:
	var code := "JOIN22"
	var view := {"code": code, "game": 0, "you": 0, "status": "over", "moves": [], "resigned": -1,
		"you_rematch": false, "friend_rematch": false, "rev": 1}
	OnlineClient._put(code, {"key": "0".repeat(32), "view": view, "seen_game": 0, "seen": 0,
		"recorded": -1, "outbox": [], "created": 0})
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	App.current = ""
	App.current_screen = null
	var record := MatchRecord.new()
	for i in 24:
		record.moves.append(record.state_at().legal_moves()[0])
	record.seats = [{"type": "human"}, {"type": "remote", "code": code, "game": 0}]
	record.meta = {"mode": "online", "code": code, "game": 0}
	App.goto("result", {"record": record})
	await _frames(3)
	check(App.current_screen.rematch_button != null, "rematch is offered")
	OnlineClient._erase(code)
	App.host = null
	App.current = ""
	App.current_screen = null
	host.queue_free()


func test_a_solved_daily_puzzle_shows_in_the_almanac() -> void:
	for key in ["results", "streak", "best", "last_solved"]:
		Save.set_value("daily", key, null)
	var progress := preload("res://daily/daily_progress.gd")
	progress.record_try(preload("res://daily/daily_puzzle.gd").today(), true, [])
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	App.current = ""
	App.current_screen = null
	App.goto("almanac")
	await _frames(3)
	var one := Strings.t("shell.days", {"count": 1})
	var shown := App.current_screen.find_children("*", "Label", true, false).filter(
		func(label): return label.text == one)
	check_eq(shown.size(), 2, "the streak and the best streak read one day")
	for key in ["results", "streak", "best", "last_solved"]:
		Save.set_value("daily", key, null)
	App.host = null
	App.current = ""
	App.current_screen = null
	host.queue_free()


## A button clips its words without any sign, so measure them: on every screen, and on the last
## step of the replay, where the longest one shows.
func test_no_button_cuts_off_its_words() -> void:
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	App.current = ""
	App.current_screen = null
	var record := MatchRecord.new()
	for i in 24:
		record.moves.append(record.state_at().legal_moves()[0])
	for screen in Screens.PATHS:
		var params := {}
		if screen == "result" or screen == "replay":
			params = {"record": record}
		App.goto(screen, params)
		await _frames(3)
		if screen == "replay":
			App.current_screen.show_step(App.current_screen.steps.size() - 1)
			await _frames(2)
		for button: Button in App.current_screen.find_children("*", "Button", true, false):
			if not button.is_visible_in_tree() or not button.clip_text or button.text.is_empty():
				continue
			var need := button.get_theme_font("font").get_string_size(button.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			need += button.get_theme_stylebox("normal").get_minimum_size().x
			if button.icon != null:
				need += button.icon.get_width() + button.get_theme_constant("h_separation")
			check(need <= button.size.x + 1.0,
				"%s: \"%s\" needs %.0f and has %.0f" % [screen, button.text, need, button.size.x])
	App.host = null
	App.current = ""
	App.current_screen = null
	host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
