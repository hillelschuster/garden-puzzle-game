extends Control
## "How to play": one idea per step on the real bed with the real rules. A glowing square says
## where to tap, the bed shows what would happen, a second tap plants and the season turns.
## open() takes {"lesson": 0..3, or 4 for the closing page}; without it the tutorial resumes where
## it was left. "step", "tap", "confirm" and "turned" are only for the screen pictures.
## Keeps Save "lessons": "reached" (lesson to resume) and "finished" (seen to the end once).

const Lessons := preload("res://lessons/lessons.gd")
const Spotlight := preload("res://lessons/spotlight.gd")
const Ui := preload("res://shell/ui.gd")
const Looks := preload("res://rewards/looks.gd")
const Moment := preload("res://rewards/moment.gd")

enum Phase { CHOOSING, TURNING, TURNED, CLOSING }

var phase := Phase.CHOOSING
var step := 0                 ## index into Lessons.STEPS
var view: BoardView
var header: MatchHeader
var title: Label
var progress: Control         ## one mark for each step, lit as far as the player is
var task: Label               ## the one idea of the step, or what just happened
var feedback: Label           ## what to do now
var cards: Array[SeedCard] = []
var primary: Button
var lesson_page: VBoxContainer
var closing_page: VBoxContainer
var play_button: Button
var spot: Spotlight           ## over the bed
var button_spot: Spotlight    ## around the main button

var _state: GardenState
var _selected := Garden.FERN
var _pending := -1            ## plot chosen and not yet confirmed
var _inspected := -1          ## plot the person tapped to ask about
var _missed := false          ## on the free step, a poor plot was tried: mark the good ones
var _seats: Array = []
var _animator: SeasonAnimator


func open(params: Dictionary) -> void:
	_seats = [{"name": Strings.t("board.you")}, {"name": Strings.t("lessons.rival")}]
	Looks.dress([{"type": "human"}])  # the dark pots are yours
	_build()
	var lesson := int(params.get("lesson", Save.get_value("lessons", "reached", 0)))
	if lesson >= Lessons.COUNT:
		_close_book()
		return
	_start(Lessons.first_step(maxi(lesson, 0)) + int(params.get("step", 0)))
	if params.has("tap"):
		_on_cell_tapped(int(params["tap"]))
		if params.get("turned", false):
			_state.apply(Garden.move(_selected, _pending))
			_pending = -1
			phase = Phase.TURNED
			_refresh()
		elif params.get("confirm", false):
			_on_primary()


func pending_cell() -> int:
	return _pending


func current_state() -> GardenState:
	return _state


# ---- steps -------------------------------------------------------------------

func _start(index: int) -> void:
	step = index
	var here: Dictionary = Lessons.STEPS[step]
	_state = Lessons.state_of(here)
	_selected = here["seeds"][0]
	_pending = -1
	_inspected = -1
	_missed = false
	phase = Phase.CHOOSING
	lesson_page.visible = true
	closing_page.visible = false
	Save.set_value("lessons", "reached", here["lesson"])
	for card in cards:
		card.visible = card.plant in here["seeds"]
	_refresh()


func _plant() -> void:
	var cell := _pending
	var report := _state.apply(Garden.move(_selected, _pending), true)
	phase = Phase.TURNING
	_pending = -1
	_inspected = -1
	Feedback.play(&"plant")
	_refresh()
	view.drop(cell)
	_animator = SeasonAnimator.new()
	_animator.show_tally = false
	add_child(_animator)
	_animator.score_landed.connect(_on_score_landed)
	for p in 2:
		header.score[p] = report.score_before[p]
	header.queue_redraw()
	await _animator.play(view, report)
	_animator.queue_free()
	_animator = null
	phase = Phase.TURNED
	_refresh()


func _close_book() -> void:
	phase = Phase.CLOSING
	lesson_page.visible = false
	closing_page.visible = true
	spot.light_plot(-1)
	button_spot.light(false)
	Shine.petals(self)
	Save.set_value("lessons", "finished", true)
	Save.set_value("lessons", "reached", 0)
	Moment.show_new(self)


# ---- input -------------------------------------------------------------------

func _on_cell_tapped(cell: int) -> void:
	if phase == Phase.TURNING:
		_animator.skip()
		return
	var here: Dictionary = Lessons.STEPS[step]
	if phase == Phase.CHOOSING and _state.is_free(cell) and cell == here.get("target", cell):
		_pending = cell
		_inspected = -1
		if not Lessons.meets(here, _state, Garden.move(_selected, cell)):
			_missed = true
		Feedback.play(&"tap")
		_refresh()
		view.drop(cell)
		return
	_inspected = cell
	_refresh()


func _on_seed_pressed(plant: int) -> void:
	if phase != Phase.CHOOSING or _state.seeds_left(0, plant) == 0:
		return
	_selected = plant
	_inspected = -1
	if _pending >= 0 and not Lessons.meets(Lessons.STEPS[step], _state, Garden.move(plant, _pending)):
		_missed = true
	Feedback.play(&"tap")
	_refresh()


func _on_primary() -> void:
	match phase:
		Phase.CHOOSING:
			if _pending >= 0 and Lessons.meets(Lessons.STEPS[step], _state, Garden.move(_selected, _pending)):
				_plant()
		Phase.TURNING:
			_animator.skip()
		Phase.TURNED:
			Feedback.play(&"tap")
			if step + 1 < Lessons.STEPS.size():
				_start(step + 1)
			else:
				Feedback.play(&"win")
				_close_book()


func _on_score_landed(player: int, points: int) -> void:
	header.score[player] += points
	header.queue_redraw()


func _play_a_neighbour() -> void:
	# Not remembered, so Back from the match goes home rather than to the tutorial.
	App.goto("match", {"seats": [{"type": "human"}, {"type": "bot", "id": "beginner"}]}, false)


# ---- drawing -----------------------------------------------------------------

func _refresh() -> void:
	var here: Dictionary = Lessons.STEPS[step]
	var id := "lessons." + str(here["id"])
	title.text = Strings.t("lessons.title", {"n": step + 1, "total": Lessons.STEPS.size()})
	progress.queue_redraw()

	var choosing := phase == Phase.CHOOSING
	var board := _state
	var forecast: SeasonReport = null
	var now: SeasonReport = null
	if choosing:
		now = _state.forecast()
		forecast = now
		if _pending >= 0:
			forecast = _state.clone().apply(Garden.move(_selected, _pending), true)
			board = forecast.before
	var warnings := PackedInt32Array()
	var spreads: Array[Dictionary] = []
	if forecast != null:
		for dead in forecast.all_withered():
			warnings.append(dead["cell"])
		spreads = forecast.spreads
	view.show_state(board)
	view.set_preview(_pending)
	view.set_warnings(warnings)
	view.set_spreads(spreads)
	var marked := PackedInt32Array()
	if _inspected >= 0:
		marked.append(_inspected)
	elif choosing and _missed:
		marked = Lessons.good_cells(here, _state, here.get("plant", _selected))
	view.set_highlight(marked)

	# The glow: on the square to tap, then on the button that plants.
	var near := PackedInt32Array()
	if choosing and here.has("reach"):
		for c in _state.config.hive_reach(here["reach"]):
			if _state.kind[c] != Garden.POND:
				near.append(c)
	spot.light_plot(int(here.get("target", -1)) if choosing and _pending < 0 else -1, near)

	header.season = int(here.get("season", 0))
	header.title = Strings.t("board.season_%d" % header.season)
	if phase != Phase.TURNING:
		for p in 2:
			header.score[p] = _state.score[p]
	header.queue_redraw()

	var good := choosing and _pending >= 0 and Lessons.meets(here, _state, Garden.move(_selected, _pending))
	task.text = Strings.t(id + ("_done" if phase == Phase.TURNED else "_task"))
	var doing := ""
	if choosing:
		if good:
			doing = Strings.t("lessons.tap_button")
		elif _pending >= 0:
			doing = Strings.t(id + "_hint")
		elif _inspected >= 0 and _state.kind[_inspected] != Garden.EMPTY:
			doing = BoardText.cell_line(board, _inspected, forecast, _seats)
		elif _inspected >= 0 and here.has("target"):
			doing = Strings.t("lessons.tap_glow")
		else:
			doing = Strings.t(id + "_do")
	feedback.text = doing

	for card in cards:
		var left := _state.seeds_left(0, card.plant) if choosing else 0
		card.set_seed(left, card.plant == _selected and left > 0)

	var args := {"plant": BoardText.plant_name(_selected).to_lower()}
	match phase:
		Phase.CHOOSING:
			primary.disabled = not good
			if _pending < 0:
				primary.text = Strings.t("board.choose_plot")
			else:
				primary.text = Strings.t("board.confirm", args) if good else Strings.t("lessons.another")
		Phase.TURNING:
			primary.disabled = false
			primary.text = Strings.t("board.skip")
		Phase.TURNED:
			primary.disabled = false
			primary.text = Strings.t("lessons.finish" if step + 1 >= Lessons.STEPS.size() else "lessons.next")
	button_spot.light(good or phase == Phase.TURNED)


func _build() -> void:
	lesson_page = _page("Layout")

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	lesson_page.add_child(top)
	var leave := Button.new()
	leave.text = Strings.t("common.back")
	leave.pressed.connect(func(): App.back())
	Ui.quiet(leave)
	leave.icon = Ui.chevron(true)
	leave.custom_minimum_size = Vector2(72, 44)
	top.add_child(leave)
	title = Label.new()
	title.theme_type_variation = &"Heading"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	top.add_child(title)
	progress = Ui.drawing(top, Vector2(Lessons.STEPS.size() * 13.0, 10.0), func(on: Control):
		for i in Lessons.STEPS.size():
			var at := Vector2(5.0 + i * 13.0, on.size.y * 0.5)
			if i <= step:
				on.draw_circle(at, 5.0, Color(Palette.SUN, 0.35))
				on.draw_circle(at, 3.5, Palette.SUN, true, -1.0, true)
			else:
				on.draw_circle(at, 3.0, Palette.LINE, true, -1.0, true))

	header = MatchHeader.new()
	for p in 2:
		header.names[p] = _seats[p]["name"]
	lesson_page.add_child(header)

	# The words sit above the bed, where the eye starts.
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", BoardUi.card())
	panel.custom_minimum_size.y = 98
	lesson_page.add_child(panel)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 4)
	panel.add_child(lines)
	task = _line(lines, 21, Palette.INK)
	task.add_theme_font_override("font", Type.serif(600))
	feedback = _line(lines, 15, Palette.GREEN)
	for label in [task, feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# The season turn draws its caption just above the bed; this keeps it off the words.
	var caption_room := Control.new()
	caption_room.custom_minimum_size.y = 28
	caption_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lesson_page.add_child(caption_room)

	view = BoardView.new()
	view.custom_minimum_size = Vector2(248, 248)  # it grows; this is for short phones
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.cell_tapped.connect(_on_cell_tapped)
	lesson_page.add_child(view)
	spot = Spotlight.new(view)
	view.add_child(spot)

	var tray := HBoxContainer.new()
	tray.alignment = BoxContainer.ALIGNMENT_CENTER
	tray.add_theme_constant_override("separation", 10)
	lesson_page.add_child(tray)
	for plant in Garden.PLANTS:
		var card := SeedCard.new(plant)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size.x = 86
		card.pressed.connect(_on_seed_pressed.bind(plant))
		tray.add_child(card)
		cards.append(card)

	primary = Button.new()
	BoardUi.primary(primary)
	primary.pressed.connect(_on_primary)
	lesson_page.add_child(primary)
	button_spot = Spotlight.new()
	primary.add_child(button_spot)

	_build_closing()


## The last page: what each plant is worth, shown, and the few facts a match needs.
func _build_closing() -> void:
	closing_page = _page("Closing")
	closing_page.alignment = BoxContainer.ALIGNMENT_CENTER
	closing_page.visible = false
	closing_page.add_theme_constant_override("separation", 12)
	var done := Label.new()
	done.theme_type_variation = &"Title"
	done.text = Strings.t("lessons.done_title")
	done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	closing_page.add_child(done)

	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 4)
	closing_page.add_child(table)
	var head := _line(table, 14, Palette.MUTED)
	head.text = Strings.t("lessons.done_points")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var points := GardenConfig.new().points
	var drawn := Ui.drawing(table, Vector2(0, 74), func(on: Control):
		var order := [Garden.ROSE, Garden.FERN, Garden.LETTUCE, Garden.SUNFLOWER, Garden.MINT, Garden.HIVE]
		var width: float = on.size.x / order.size()
		for i in order.size():
			var middle: float = width * (i + 0.5)
			PlantArt.draw_plant(on, order[i], Vector2(middle, 24.0), 20.0, 1)
			on.draw_string(Type.serif(700), Vector2(middle - width * 0.5, 66.0), str(points[order[i] - 1]),
				HORIZONTAL_ALIGNMENT_CENTER, width, 24, Palette.INK))
	drawn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawn.resized.connect(drawn.queue_redraw)

	for key in ["done_seasons", "done_turns", "done_win", "done_first"]:
		var fact := _line(closing_page, 16, Palette.INK)
		fact.text = Strings.t("lessons." + key)
		fact.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	play_button = Button.new()
	play_button.text = Strings.t("lessons.play")
	BoardUi.primary(play_button)
	play_button.pressed.connect(_play_a_neighbour)
	closing_page.add_child(play_button)
	_secondary("lessons.again", _start.bind(0))
	_secondary("common.home", func(): App.goto("home"))


func _secondary(key: String, action: Callable) -> void:
	var button := Button.new()
	button.text = Strings.t(key)
	BoardUi.secondary(button)
	button.pressed.connect(action)
	closing_page.add_child(button)


func _page(page_name: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = page_name
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 6
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	return box


func _line(box: Control, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	box.add_child(label)
	return label
