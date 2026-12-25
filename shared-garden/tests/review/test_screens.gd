extends TestCase
## Small and tall phones, and fingers that wobble as they tap.

const SIZES: Array[Vector2] = [Vector2(390, 750), Vector2(390, 844), Vector2(390, 975),
	Vector2(475, 844), Vector2(633, 844)]

var _host: Control


## A finger moves a few units while it taps; a list must not take that for a scroll, or the
## button under it never fires.
func test_a_wobbling_tap_is_not_a_scroll() -> void:
	_open_app(Vector2(390, 844))
	for screen in ["home", "new_match", "almanac", "settings"]:
		App.goto(screen)
		await _frames(3)
		var lists := App.current_screen.find_children("*", "ScrollContainer", true, false)
		check(not lists.is_empty(), screen + " scrolls")
		for list in lists:
			check(list.scroll_deadzone >= 8, "%s: deadzone %d" % [screen, list.scroll_deadzone])
	_close_app()


func test_every_screen_stays_inside_the_phone() -> void:
	var finished := MatchRecord.new()
	for i in 24:
		finished.moves.append(finished.state_at().legal_moves()[0])
	var half := MatchRecord.new()
	half.seats = [{"type": "human"}, {"type": "human"}]
	half.moves = finished.moves.slice(0, 11)
	for size in SIZES:
		_open_app(size)
		for screen in Screens.PATHS:
			var params := {}
			if screen == "match":
				params = {"record": half}
			elif screen == "result" or screen == "replay":
				params = {"record": finished}
			elif screen == "lessons":
				params = {"lesson": 3, "tap": 0}
			App.goto(screen, params)
			await _frames(4)
			if screen == "match":
				App.current_screen.view.cell_tapped.emit(40)  # a choice, with undo and a full sentence
				await _frames(3)
			_check_inside(App.current_screen, "%s at %s" % [screen, size])
		App.goto("daily", {"finished": 3})  # the year over, with the result card
		await _frames(4)
		_check_inside(App.current_screen, "daily, solved, at %s" % size)
		_close_app()


## The words are English: on a phone set to a right-to-left language the screens must not come
## out mirrored, with half of them (the drawn parts) the other way round.
func test_a_right_to_left_phone_does_not_mirror_english() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("he_IL")
	_open_app(Vector2(390, 844))
	App.goto("new_match")
	await _frames(3)
	check(not App.current_screen.is_layout_rtl(), "the screen reads left to right")
	_close_app()
	TranslationServer.set_locale(locale)


## An iPhone has no Back button: the daily puzzle needs a way out while it is being played.
func test_the_daily_puzzle_can_be_left_without_a_back_button() -> void:
	_open_app(Vector2(390, 844))
	App.goto("daily", {"today": 30000})  # a day nobody has solved
	await _frames(3)
	var button: Button = App.current_screen.home_button
	check(button.is_visible_in_tree(), "Home is on the screen while planting")
	button.pressed.emit()
	await _frames(3)
	check_eq(App.current, "home", "and leads home")
	_close_app()


## On a short phone the season's strip lies over the header, so it carries the scores.
func test_the_scores_stay_visible_while_a_season_turns() -> void:
	var record := MatchRecord.new()
	for i in 5:
		record.moves.append(Garden.move(Garden.MINT if i < 3 else Garden.HIVE, i))
	var kept: Variant = Save.get_value("match", "current", {})
	for height in [700.0, 975.0]:
		_open_app(Vector2(390, height))
		# A copy each time: the match writes its plantings into the record it is given.
		App.goto("match", {"record": MatchRecord.from_dict(record.to_dict())})
		await _frames(4)
		var screen: Node = App.current_screen
		screen.view.cell_tapped.emit(40)
		screen.primary.pressed.emit()
		await _frames(3)
		var animators := screen.find_children("*", "", false, false).filter(
			func(node): return node is SeasonAnimator)
		check_eq(animators.size(), 1, "the season is turning at %d" % height)
		if animators.size() == 1:
			var gap: float = screen.view.cell_rect(0).position.y
			check_eq(animators[0].show_tally, gap < 26.0, "tally with a gap of %d" % gap)
		App.back()  # leaving mid-turn must be quiet
		await _frames(5)
		check_eq(App.current, "home", "left")
		_close_app()
	Save.set_value("match", "current", kept)


## Every control that is not inside a scrolling list is wholly on the screen.
func _check_inside(screen: Node, which: String) -> void:
	var frame := _host.get_global_rect().grow(1.0)
	var waiting: Array[Node] = [screen]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		var control := node as Control
		if control != null:
			if not control.visible:
				continue
			var rect := control.get_global_rect()
			if not frame.encloses(rect):
				check(false, "%s: %s %s is at %s" % [which, control.get_class(), control.name, rect])
				return
		if not node is ScrollContainer:
			waiting.append_array(node.get_children())


func _open_app(size: Vector2) -> void:
	_host = Control.new()
	_host.size = size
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
