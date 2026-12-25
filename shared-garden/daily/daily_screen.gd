extends Control
## The Daily Garden: three seeds, one winter, win the bed. Pick a seed and tap a plot; tap a
## seed you have just planted to take it back. Nothing counts until "End the year".
##
## open() needs no parameters. Tests and screen pictures may pass {"today": day number},
## {"planted": n} (the first n plantings of the solution) or {"finished": tries}.

const Puzzle := preload("res://daily/daily_puzzle.gd")
const Progress := preload("res://daily/daily_progress.gd")
const ShareCard := preload("res://daily/share_card.gd")
const EntryPanel := preload("res://board/entry_panel.gd")
const Looks := preload("res://rewards/looks.gd")
const Moment := preload("res://rewards/moment.gd")
const BedKey := preload("res://board/bed_key.gd")
const SeedMarks := preload("res://daily/seed_marks.gd")
const SunWash := preload("res://daily/sun_wash.gd")
const Art := preload("res://daily/daily_art.gd")
const Look := preload("res://online/online_look.gd")

var day := 0
var number := 1
var placed: Array[int] = []      ## the moves on the bed that have not been committed
var header: MatchHeader
var goal: Label
var view: BoardView
var info: Label
var entry: EntryPanel
var hint: Label
var key: BedKey
var seeds_title: Label
var streak_label: Label
var streak_mark: Control         ## the small flame beside the streak
var marks: SeedMarks             ## the day's three plantings, under its name
var wash: SunWash                ## warm light over the bed once solved
var outcome: Label               ## the score and what comes next, once solved
var tray: HBoxContainer
var cards: Array[SeedCard] = []
var card: ShareCard
var primary: Button
var secondary: Button            ## "Undo" while planting, "Home" afterwards
var last_shared := ""            ## what the share button last handed over

var _start: GardenState
var _final: GardenState          ## the bed after the year ended; null while planting
var _entry: Dictionary = {}
var _selected := Garden.SUNFLOWER
var _inspected := -1
var _note := ""
var _animator: SeasonAnimator
var _rising := false             ## the year has just ended: the light comes up slowly


func open(params: Dictionary) -> void:
	day = int(params.get("today", Puzzle.today()))
	number = Puzzle.number_of(day)
	_start = Puzzle.start(number)
	_entry = Progress.of(day)
	Looks.dress([{"type": "human"}])  # the dark pots are yours
	_build()
	if params.has("finished"):
		_entry = {"tries": int(params["finished"]), "solved": true, "moves": Array(Puzzle.solution(number))}
	if _entry["solved"]:
		_final = _start.clone()
		for move in _entry["moves"]:
			_final.apply(int(move))
	for i in int(params.get("planted", 0)):
		placed.append(Puzzle.solution(number)[i])
	_refresh()


## True while the seeds can still be moved about.
func is_planting() -> bool:
	return _final == null and _animator == null


func is_solved() -> bool:
	return bool(_entry.get("solved", false))


func tries() -> int:
	return int(_entry.get("tries", 0))


# ---- input -------------------------------------------------------------------

func _on_cell_tapped(cell: int) -> void:
	if _animator != null:
		_animator.skip()
		return
	var bed := _final if _final != null else _start
	var mine := _placed_at(cell)
	_note = ""
	_inspected = -1
	if _final == null and mine >= 0:
		_selected = Garden.move_plant(placed[mine])
		placed.remove_at(mine)
		Feedback.play(&"undo")
	elif _final == null and bed.is_free(cell) and placed.size() < Puzzle.PLANTINGS and _left(_selected) > 0:
		placed.append(Garden.move(_selected, cell))
		Feedback.play(&"plant")
		_refresh()
		view.drop(cell)
		return
	else:
		_inspected = cell
		Feedback.play(&"tap")
	_refresh()


func _on_seed_pressed(plant: int) -> void:
	if not is_planting() or _left(plant) == 0:
		return
	_selected = plant
	_inspected = -1
	_note = ""
	Feedback.play(&"tap")
	_refresh()


func _on_secondary() -> void:
	if not is_planting():
		App.goto("home")
		return
	if placed.is_empty():
		return
	_selected = Garden.move_plant(placed.pop_back())
	_inspected = -1
	_note = ""
	Feedback.play(&"undo")
	_refresh()


func _on_primary() -> void:
	if _animator != null:
		_animator.skip()
	elif _final == null:
		if placed.size() == Puzzle.PLANTINGS:
			_end_the_year()
	elif is_solved():
		_share()
	else:
		_final = null
		placed.clear()
		_inspected = -1
		_note = ""
		_refresh()


func _share() -> void:
	last_shared = card.text()
	if Share.text(last_shared):
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(last_shared)
		_note = Strings.t("daily.copied")
	else:
		_note = Strings.t("daily.cannot_share")
	_refresh()


# ---- the end of the year -------------------------------------------------------

func _end_the_year() -> void:
	var state := _start.clone()
	for i in placed.size() - 1:
		state.apply(placed[i])
	var report := state.apply(placed[placed.size() - 1], true)
	# Saved before anything moves, so leaving during the animation loses nothing.
	_entry = Progress.record_try(day, Puzzle.is_won(state), placed)
	_inspected = -1
	_note = ""
	_animator = SeasonAnimator.new()
	_animator.show_tally = false
	add_child(_animator)
	_animator.score_landed.connect(_on_score_landed)
	view.set_preview(-1)
	view.set_highlight(PackedInt32Array())
	var no_mint: Array[Dictionary] = []
	view.set_spreads(no_mint)
	header.active = -1
	header.queue_redraw()
	info.text = Strings.t("daily.year_ends")
	primary.text = Strings.t("board.skip")
	primary.disabled = false
	secondary.visible = false
	await _animator.play(view, report)
	_animator.queue_free()
	_animator = null
	_final = state
	placed.clear()
	Feedback.play(&"win" if is_solved() else &"lose")
	_rising = true
	_refresh()
	_rising = false
	if is_solved():
		Shine.petals(self)
	Moment.show_new(self)


func _on_score_landed(player: int, points: int) -> void:
	header.score[player] += points
	header.queue_redraw()


# ---- drawing -------------------------------------------------------------------

## Seeds of one kind still in your hand.
func _left(plant: int) -> int:
	var left := _start.seeds_left(0, plant)
	for move in placed:
		if Garden.move_plant(move) == plant:
			left -= 1
	return left


func _placed_at(cell: int) -> int:
	for i in placed.size():
		if Garden.move_cell(placed[i]) == cell:
			return i
	return -1


## The bed with the first `count` seeds in it, before anything resolves.
func _bed_with(count: int) -> GardenState:
	var state := _start.clone()
	for i in count:
		# The third planting ends the year; keep the position from just before that.
		if i == Puzzle.PLANTINGS - 1:
			return state.apply(placed[i], true).before
		state.apply(placed[i])
	return state


func _refresh() -> void:
	var seats := [{"type": "human", "name": Strings.t("board.you")},
		{"type": "human", "name": Strings.t("daily.neighbour")}]
	var over := _final != null
	var bed := _final if over else _bed_with(placed.size())
	var forecast: SeasonReport = null if over else bed.forecast()

	view.show_state(bed)
	var warnings := PackedInt32Array()
	var spreads: Array[Dictionary] = []
	if forecast != null:
		for dead in forecast.all_withered():
			warnings.append(dead["cell"])
		spreads = forecast.spreads
	view.set_warnings(warnings)
	view.set_spreads(spreads)
	var marked := PackedInt32Array()
	if _inspected >= 0:
		marked.append(_inspected)
	if not over:
		for move in placed:
			marked.append(Garden.move_cell(move))
	view.set_highlight(marked)

	for p in 2:
		header.names[p] = seats[p]["name"]
		header.score[p] = bed.score[p] if over else _start.score[p]
	header.title = Strings.t("daily.title", {"number": number})
	header.turns = [] as Array[int]  # the seed marks below the name stand for the plantings
	header.done = Puzzle.PLANTINGS if over else placed.size()
	header.active = -1 if over or placed.size() == Puzzle.PLANTINGS else 0
	header.queue_redraw()
	var made: Array[int] = []
	if over and is_solved():
		for move in _entry["moves"]:
			made.append(Garden.move_plant(int(move)))
	elif not over:
		for move in placed:
			made.append(Garden.move_plant(move))
	marks.show_marks(made, not over and placed.size() < Puzzle.PLANTINGS, over and is_solved())

	if over:
		goal.text = Strings.t("daily.goal_won" if is_solved() else "daily.goal_missed")
	else:
		var left := Puzzle.PLANTINGS - placed.size()
		goal.text = Strings.t(["daily.goal_end", "daily.goal_one", "daily.goal_two", "daily.goal_three"][left])

	if _left(_selected) == 0:
		for plant in Garden.PLANTS:
			if _left(plant) > 0:
				_selected = plant
				break
	for seed_card in cards:
		var left := _left(seed_card.plant)
		seed_card.set_seed(left, seed_card.plant == _selected and left > 0)
	seeds_title.get_parent().visible = not over
	tray.visible = not over

	var days := Progress.streak(Progress.results(), day)
	streak_label.text = Strings.t("daily.streak_one" if days == 1 else "daily.streak", {"days": days}) if days > 0 else ""
	streak_mark.visible = days > 0
	var won := over and is_solved()
	card.visible = won
	if card.visible:
		card.show_result(number, tries(), maxi(days, 1))
	if won and not wash.visible:
		wash.rise(_animator == null and not _rising)
	elif not won:
		wash.clear()

	if _inspected >= 0:
		info.text = BoardText.cell_line(bed, _inspected, forecast, seats)
	elif _note != "":
		info.text = _note
	elif over:
		info.text = Strings.t("daily.won" if is_solved() else "daily.missed",
			{"me": bed.score[0], "rival": bed.score[1]})
	elif not placed.is_empty():
		var before := _bed_with(placed.size() - 1).forecast()
		info.text = BoardText.preview_line(bed, Garden.move_cell(placed[-1]), before, forecast)
	else:
		info.text = BoardText.about_line(_selected, _start.config)
	var subject := Garden.EMPTY
	if _inspected >= 0:
		subject = int(bed.kind[_inspected])
	elif not over and _note == "":
		subject = Garden.move_plant(placed[-1]) if not placed.is_empty() else _selected
	entry.show_plant(subject)
	if over:
		hint.text = Strings.t("daily.tomorrow" if is_solved() else "daily.tries", {"tries": tries()})
	elif tries() > 0:
		hint.text = Strings.t("daily.hint_again", {"try": tries() + 1})
	else:
		hint.text = Strings.t("daily.hint")

	key.visible = not over and (not warnings.is_empty() or bed.shaded_cells().has(1))
	# Solved: the card says it all, and a line under it gives the score; the entry comes back
	# only to tell about a plot that was tapped.
	entry.visible = not won or _inspected >= 0
	outcome.visible = won and not entry.visible
	if outcome.visible:
		outcome.text = _note if _note != "" else "%s %s" % [info.text, hint.text]
	secondary.visible = true
	secondary.disabled = not over and placed.is_empty()
	secondary.text = Strings.t("common.home" if over else "board.undo")
	Icons.on_button(secondary, "home" if over else "undo", 20)
	if over:
		primary.disabled = false
		primary.text = Strings.t("daily.share" if is_solved() else "daily.retry")
		Icons.on_button(primary, "share" if is_solved() else "again", 22, true)
		Look.center_icon(primary)
	else:
		primary.disabled = placed.size() < Puzzle.PLANTINGS
		primary.text = Strings.t("daily.end_year")
		primary.icon = null
		Look.center_icon(primary)


func _build() -> void:
	var box := VBoxContainer.new()
	box.name = "Layout"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 6
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	header = MatchHeader.new()
	header.custom_minimum_size.y = 70
	box.add_child(header)
	marks = SeedMarks.new()
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header.add_child(marks)

	goal = Label.new()
	goal.theme_type_variation = &"Heading"
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal.clip_text = true
	box.add_child(goal)

	view = BoardView.new()
	view.custom_minimum_size = Vector2(272, 272)  # it grows; this is for short phones
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.cell_tapped.connect(_on_cell_tapped)
	box.add_child(view)
	wash = SunWash.new()
	wash.view = view
	wash.visible = false
	view.add_child(wash)

	entry = EntryPanel.new(96.0)
	info = entry.body
	hint = entry.note
	key = BedKey.new()
	entry.add_under(key)
	box.add_child(entry)

	var titles := HBoxContainer.new()
	box.add_child(titles)
	seeds_title = Label.new()
	seeds_title.text = Strings.t("board.your_seeds")
	seeds_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seeds_title.theme_type_variation = &"Heading"
	seeds_title.add_theme_font_size_override("font_size", 17)
	titles.add_child(seeds_title)
	streak_mark = Control.new()
	streak_mark.custom_minimum_size = Vector2(16, 20)
	streak_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	streak_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	streak_mark.draw.connect(func():
		Art.draw_flame(streak_mark, Vector2(streak_mark.size.x * 0.5 - 1.0, streak_mark.size.y - 2.0), 17.0))
	titles.add_child(streak_mark)
	streak_label = Label.new()
	streak_label.theme_type_variation = &"Caption"
	streak_label.add_theme_color_override("font_color", Palette.INK)
	titles.add_child(streak_label)
	var space := Control.new()
	space.custom_minimum_size.x = 10
	titles.add_child(space)
	# The way out on a phone with no Back button; the day's tries are already saved.
	var leave := Button.new()
	leave.text = Strings.t("common.home")
	BoardUi.word(leave)
	Icons.on_button(leave, "home", 20)
	leave.pressed.connect(func():
		Feedback.play(&"tap")
		App.goto("home"))
	titles.add_child(leave)

	tray = HBoxContainer.new()
	tray.add_theme_constant_override("separation", 5)
	box.add_child(tray)
	for plant in Garden.PLANTS:
		if _start.seeds_left(0, plant) == 0:
			continue
		var seed_card := SeedCard.new(plant)
		seed_card.pressed.connect(_on_seed_pressed.bind(plant))
		tray.add_child(seed_card)
		cards.append(seed_card)
	_selected = cards[0].plant

	card = ShareCard.new()
	box.add_child(card)
	outcome = Label.new()
	outcome.theme_type_variation = &"Caption"
	outcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outcome.visible = false
	box.add_child(outcome)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	secondary = Button.new()
	BoardUi.secondary(secondary)
	secondary.custom_minimum_size.x = 104
	secondary.pressed.connect(_on_secondary)
	buttons.add_child(secondary)
	primary = Button.new()
	primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	BoardUi.primary(primary)
	primary.pressed.connect(_on_primary)
	buttons.add_child(primary)
