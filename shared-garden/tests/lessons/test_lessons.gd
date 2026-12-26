extends TestCase
## First Spring as a new player meets it: every step can be done, a wrong plot is caught, the
## four lessons can be played to the end by tapping, and the whole thing is short.

const Lessons := preload("res://lessons/lessons.gd")
const Screen := preload("res://lessons/lessons_screen.gd")
const SPEED := 8.0

var _host: Control


func test_every_step_asks_something_that_can_be_done() -> void:
	var lessons := {}
	for here in Lessons.STEPS:
		var state := Lessons.state_of(here)
		var good := 0
		var bad := 0
		for plant in here["seeds"]:
			var cells := Lessons.good_cells(here, state, plant)
			good += cells.size()
			for c in state.config.cell_count():
				if state.is_free(c) and not cells.has(c):
					bad += 1
		check(good > 0, "%s has a solution" % here["id"])
		check(bad > 0, "%s can be got wrong" % here["id"])
		for suffix in ["_task", "_do", "_done"]:
			check(Strings.has("lessons." + here["id"] + suffix), "text for %s%s" % [here["id"], suffix])
		if not here.has("target"):
			check(Strings.has("lessons." + here["id"] + "_hint"), "a free step can give a hint")
		lessons[here["lesson"]] = true
	check_eq(lessons.size(), Lessons.COUNT, "four lessons")


func test_the_glowing_square_does_what_the_step_says() -> void:
	for here in Lessons.STEPS:
		if here.has("target"):
			var state := Lessons.state_of(here)
			check_eq(Array(Lessons.good_cells(here, state, here["seeds"][0])), [here["target"]],
				"%s: the glowing square" % here["id"])


func test_the_last_step_is_won_with_the_rose() -> void:
	check(_answers("turn", Garden.FERN).is_empty(), "the rose earns more than the fern")
	check(_answers("turn", Garden.LETTUCE).is_empty(), "and more than the lettuce")
	check(_answers("turn", Garden.ROSE).has(24), "the rose by the hive")


func test_the_key_words_are_in_the_idea() -> void:
	for here in Lessons.STEPS:
		var key := str(here.get("key", ""))
		check(not key.is_empty(), "%s marks its key words" % here["id"])
		check(Strings.t("lessons." + here["id"] + "_task").contains(key), "%s: '%s' is in the idea" % [here["id"], key])


func test_the_rest_of_the_bed_is_shaded_only_while_waiting_for_a_tap() -> void:
	Save.set_value("lessons", "reached", 0)
	var screen: Node = await _open({"lesson": 0})
	await get_tree().create_timer(0.6).timeout
	check(screen.spot.dim() > 0.5, "shaded round the glowing square")
	screen.view.cell_tapped.emit(Lessons.STEPS[0]["target"])
	await get_tree().create_timer(0.6).timeout
	check_eq(screen.spot.dim(), 0.0, "in full light once the square is chosen")
	_close()


func test_no_line_is_long() -> void:
	for here in Lessons.STEPS:
		for suffix in ["_task", "_do", "_done"]:
			var line := Strings.t("lessons." + here["id"] + suffix)
			check(line.split(" ", false).size() <= 12, "too long: " + line)


func test_a_new_player_can_finish_by_tapping() -> void:
	Save.set_value("lessons", "reached", 0)
	Save.set_value("lessons", "finished", false)
	var screen: Node = await _open({})
	for index in Lessons.STEPS.size():
		var here: Dictionary = Lessons.STEPS[index]
		check_eq(screen.step, index, "on step %d" % index)
		check(screen.primary.disabled, "nothing to confirm yet")
		check_eq(screen.spot.target, int(here.get("target", -1)), "%s: the square to tap glows" % here["id"])
		check_eq(screen.lesson_card.task_text(), Strings.t("lessons." + here["id"] + "_task"), "%s: the idea" % here["id"])
		check_eq(screen.lesson_card.aim_cell, int(here.get("target", -1)), "%s: the card points at it" % here["id"])
		var plant: int = here.get("plant", here["seeds"][0])
		var state: GardenState = screen.current_state()
		var good := Lessons.good_cells(here, state, plant)
		var wrong := -1
		for c in state.config.cell_count():
			if state.is_free(c) and not good.has(c):
				wrong = c
				break
		screen.cards[Garden.PLANTS.find(plant)].pressed.emit()
		screen.view.cell_tapped.emit(wrong)
		check(screen.primary.disabled, "%s: a wrong plot cannot be confirmed" % here["id"])
		var nudge: String = "lessons.tap_glow" if here.has("target") else "lessons.turn_hint"
		check_eq(screen.feedback.text, Strings.t(nudge), "%s: and says what to do" % here["id"])
		screen.view.cell_tapped.emit(good[0])
		check(not screen.primary.disabled, "%s: a good plot can be confirmed" % here["id"])
		check(screen.button_spot.on, "%s: and the button glows" % here["id"])
		screen.primary.pressed.emit()
		await _until_turned(screen)
		check_eq(screen.lesson_card.task_text(), Strings.t("lessons." + here["id"] + "_done"), "says what happened")
		check(screen.lesson_card.done, "%s: the card shows the step done" % here["id"])
		check_eq(screen.header.score[0], screen.current_state().score[0], "the score has arrived")
		screen.primary.pressed.emit()
		await _frames(1)
	check(screen.closing_page.visible, "the closing page")
	check(bool(Save.get_value("lessons", "finished", false)), "remembered as finished")
	screen.play_button.pressed.emit()
	await _frames(3)
	check_eq(App.current, "match", "on to a first match")
	_close()


func test_lessons_resume_where_they_were_left() -> void:
	Save.set_value("lessons", "reached", 2)
	var screen: Node = await _open({})
	check_eq(screen.step, Lessons.first_step(2), "starts at lesson 3")
	Save.set_value("lessons", "reached", 0)
	_close()


func test_it_takes_under_three_minutes() -> void:
	var words := 0
	for here in Lessons.STEPS:
		for suffix in ["_task", "_do", "_done"]:
			words += Strings.t("lessons." + here["id"] + suffix).split(" ", false).size()
	for key in ["done_points", "done_seasons", "done_turns", "done_win", "done_first"]:
		words += Strings.t("lessons." + key).split(" ", false).size()
	# A slow reader takes 2.5 words a second; a step is a few taps and a season turn of 3 s.
	var seconds := words / 2.5 + Lessons.STEPS.size() * 9.0
	check(seconds < 180.0, "about %d seconds" % seconds)


func test_the_lessons_fit_a_phone() -> void:
	for height in [844.0, 790.0]:
		for index in Lessons.STEPS.size():
			var here: Dictionary = Lessons.STEPS[index]
			var screen: Node = await _open({"lesson": here["lesson"],
				"step": index - Lessons.first_step(here["lesson"]), "tap": 0}, height)
			await _frames(2)
			_check_fits(screen.lesson_page, height, here["id"])
			# The season turn's caption sits 44 above the bed (season_overlay.gd, HEADER).
			var caption_top: float = screen.view.global_position.y + screen.view.cell_rect(0).position.y - 44.0
			var scores_end: float = screen.header.global_position.y + screen.header.size.y
			check(caption_top >= scores_end - 0.5, "%s: the season caption covers the scores" % here["id"])
			var title: Label = screen.title
			var wide := title.get_theme_font("font").get_string_size(title.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
			check(wide <= title.size.x, "heading cut off: %s needs %d of %d" % [title.text, wide, title.size.x])
			_close()
		var closing: Node = await _open({"lesson": Lessons.COUNT}, height)
		await _frames(2)
		_check_fits(closing.closing_page, height, "closing")
		_close()


func _check_fits(page: Control, height: float, which: String) -> void:
	var need := page.get_combined_minimum_size()
	check(need.y <= height - 14.0 and need.x <= 374.0,
		"%s needs %s, the screen is 390 x %d" % [which, need, height])


func _answers(id: String, plant: int) -> PackedInt32Array:
	for here in Lessons.STEPS:
		if here["id"] == id:
			return Lessons.good_cells(here, Lessons.state_of(here), plant)
	return PackedInt32Array()


func _until_turned(screen: Node) -> void:
	var started := Time.get_ticks_msec()
	while screen.phase == Screen.Phase.TURNING and Time.get_ticks_msec() - started < 20000:
		await get_tree().process_frame


func _open(params: Dictionary, height: float = 844.0) -> Node:
	Engine.time_scale = SPEED
	_host = Control.new()
	_host.size = Vector2(390, height)
	_host.theme = UiTheme.build()  # the real sizes of text and buttons
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("lessons", params)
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
