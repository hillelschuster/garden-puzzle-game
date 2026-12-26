extends Control
## A match on this phone: pick a seed, tap a plot, then confirm or undo. Shade is drawn on the
## plots and every plant that would wither if the season ended now carries a warning.
## open() takes {"record": MatchRecord} or {"seats": [seat, seat]}, and may take "choose": a plot
## to choose at once, as a person's first tap would (for pictures of the screen).

const EntryPanel := preload("res://board/entry_panel.gd")
const Looks := preload("res://rewards/looks.gd")
const ReplacePrompt := preload("res://board/replace_prompt.gd")
const BedKey := preload("res://board/bed_key.gd")
const SKIP_PAUSE := 1.2

var controller: MatchController
var view: BoardView
var header: MatchHeader
var info: Label
var entry: EntryPanel
var legend: BedKey
var home_button: Button
var seeds_title: Label
var cards: Array[SeedCard] = []
var primary: Button
var undo_button: Button

var _shown: GardenState              ## the position on screen (the controller may be ahead)
var _selected := Garden.SUNFLOWER
var _pending := -1                   ## plot chosen and not yet confirmed
var _inspected := -1                 ## plot the person tapped to ask about
var _last := -1                      ## plot of the latest planting
var _input_player := -1              ## the person now choosing (-1 = nobody)
var _note := ""                      ## what the last season turn did
var _recorded := false               ## this finished match is in the history already
var _animator: SeasonAnimator
var replace_prompt: ReplacePrompt      ## on screen while the question is open, else null


func open(params: Dictionary) -> void:
	var record: MatchRecord = params.get("record")
	if record == null:
		record = MatchRecord.new()
		record.seats = params.get("seats", record.seats)
	Looks.dress(record.seats)
	_build()
	if str(record.meta.get("mode", "")) == "online":
		var bar := OnlineMatchBar.new()
		bar.code = str(record.meta.get("code", ""))
		var layout := get_node("Layout")
		layout.add_child(bar)
		layout.move_child(bar, 0)
		bar.place_resign(home_button)
	controller = MatchController.new()
	add_child(controller)
	controller.turn_started.connect(_on_turn_started)
	controller.planted.connect(func(_player, _move): _write_down())
	controller.match_ended.connect(_on_match_ended)
	var kept := Save.unfinished_match()
	if kept != null and _would_replace(record):
		_ask_first(record, kept)
	else:
		_begin(record)
		if params.has("choose"):
			_choose_soon(int(params["choose"]))


## Taps a plot once the first turn has started.
func _choose_soon(cell: int) -> void:
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(view) and can_plant():
		_on_cell_tapped(cell)


## A new match between people here, or with a neighbour, takes the kept one's place.
func _would_replace(record: MatchRecord) -> bool:
	return record.moves.is_empty() and record.start.is_empty() \
		and not record.seats.any(func(seat): return seat.get("type", "human") == "remote")


func _ask_first(record: MatchRecord, kept: MatchRecord) -> void:
	replace_prompt = ReplacePrompt.new()
	add_child(replace_prompt)
	replace_prompt.ask(kept)
	replace_prompt.keep_old.connect(func(): App.goto("match", {"record": kept}))
	replace_prompt.start_new.connect(func():
		replace_prompt.queue_free()
		replace_prompt = null
		_begin(record))


func _begin(record: MatchRecord) -> void:
	if not controller.start(record, self):
		info.text = Strings.t("board.seat_unavailable")
		primary.text = Strings.t("common.home")
		primary.pressed.connect(func(): App.goto("home"))
		return
	if not record.moves.is_empty() and record.moves[record.moves.size() - 1] != Garden.SKIP:
		_last = Garden.move_cell(record.moves[record.moves.size() - 1], controller.state.config.cell_count())
	_shown = controller.state.clone()
	_refresh()


## True while a person on this phone may plant.
func can_plant() -> bool:
	return _input_player >= 0


func pending_cell() -> int:
	return _pending


# ---- called by MatchController ------------------------------------------------

func present_planting(player: int, move: int, state: GardenState) -> void:
	_input_player = -1
	_pending = -1
	_inspected = -1
	_note = ""
	_shown = state.clone()
	_last = -1 if move == Garden.SKIP else Garden.move_cell(move, _shown.config.cell_count())
	_refresh()
	view.drop(_last)
	var seat: Dictionary = controller.record.seats[player]
	if move != Garden.SKIP and seat.get("type", "human") != "human":
		Feedback.play(&"plant")  # a rival's pot is heard too
	if move == Garden.SKIP:
		primary.text = Strings.t("board.passes", {"name": BoardText.seat_name(controller.record.seats, player)})
		await _pause(SKIP_PAUSE)


func present_season(report: SeasonReport) -> void:
	_input_player = -1
	view.set_preview(-1)
	view.set_highlight(PackedInt32Array())
	var no_mint: Array[Dictionary] = []
	view.set_spreads(no_mint)
	header.active = -1
	for p in 2:
		header.score[p] = report.score_before[p]
	header.queue_redraw()
	entry.show_plant(Garden.EMPTY)
	info.text = Strings.t("board.turning", {"season": report.season + 1})
	legend.visible = false
	primary.text = Strings.t("board.skip")
	primary.disabled = false
	undo_button.visible = false
	_animator = SeasonAnimator.new()
	# On a short phone there is no gap over the bed, so the turn's strip lies over the header:
	# then it must show the scores itself.
	_animator.show_tally = view.cell_rect(0).position.y < 26.0
	add_child(_animator)
	_animator.score_landed.connect(_on_score_landed)
	await _animator.play(view, report)
	_animator.queue_free()
	_animator = null
	var count := report.all_withered().size()
	_note = Strings.t("board.turned_none" if count == 0 else "board.turned",
		{"season": report.season + 1, "count": count})
	_shown = report.after.clone()
	_last = -1
	_refresh()


# ---- input -------------------------------------------------------------------

func _on_turn_started(player: int) -> void:
	_shown = controller.state.clone()
	_pending = -1
	_inspected = -1
	var skips := controller.state.legal_moves()[0] == Garden.SKIP
	_input_player = player if controller.current_gardener().is_human() and not skips else -1
	_refresh()


func _on_cell_tapped(cell: int) -> void:
	if _animator != null:
		_animator.skip()
		return
	if _shown == null or _shown.is_over():
		return
	if can_plant() and _shown.is_free(cell):
		_pending = cell
		_inspected = -1
		Feedback.play(&"tap")
		_note = ""
		_refresh()
		view.drop(cell)
		return
	_inspected = cell
	_note = ""
	_refresh()


func _on_seed_pressed(plant: int) -> void:
	if _animator != null or _shown == null or _shown.is_over():
		return
	if _shown.seeds_left(_tray_player(), plant) == 0:
		return
	_selected = plant
	_inspected = -1
	_note = ""
	Feedback.play(&"tap")
	_refresh()


func _on_undo() -> void:
	_pending = -1
	_inspected = -1
	Feedback.play(&"undo")
	_refresh()


func _on_primary() -> void:
	if _animator != null:
		_animator.skip()
		return
	if not can_plant() or _pending < 0:
		return
	var gardener := controller.current_gardener() as HumanGardener
	if gardener == null:
		return
	var move := Garden.move(_selected, _pending, _shown.config.cell_count())
	if gardener.choose(move):
		_input_player = -1  # a second tap must not plant again
		primary.disabled = true
		undo_button.visible = false
		Feedback.play(&"plant")


func _on_score_landed(player: int, points: int) -> void:
	header.score[player] += points
	header.queue_redraw()


func _on_match_ended(winner: int) -> void:
	_record_result(winner)
	App.goto("result", {"record": controller.record})


## Saves the match the moment a planting is made, not when its animation is over: the person
## may leave, or the phone may close the app, while the last season is still turning.
func _write_down() -> void:
	Save.keep_unfinished(controller.record)  # first: only the match as kept can be forgotten
	if controller.state.is_over():
		_record_result(controller.state.winner())


func _record_result(winner: int) -> void:
	if _recorded:
		return
	_recorded = true
	Save.add_finished_match(controller.record, winner)
	Save.forget_unfinished(controller.record)


## A wait that ends with the screen: the timer is a child, so leaving drops it.
func _pause(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.start(seconds)
	await timer.timeout
	timer.queue_free()


# ---- drawing -----------------------------------------------------------------

## Whose seeds the tray shows: the person choosing, else the only person, else who is to move.
func _tray_player() -> int:
	if can_plant():
		return _input_player
	var seats := controller.record.seats
	for p in 2:
		if BoardText.is_you(seats, p):
			return p
	if _shown.is_over():
		return 0
	# The season's last planting is shown before it resolves: keep the tray of whoever made it.
	return _shown.player_at(_shown.season, mini(_shown.ply, _shown.config.plantings_per_season() - 1))


## The position with the chosen seed in its plot. It comes from apply(), so a season's last
## planting is shown as it stands before anything resolves.
func _preview_state() -> GardenState:
	var trial := _shown.clone()
	var report := trial.apply(Garden.move(_selected, _pending, trial.config.cell_count()), true)
	return report.before if report != null else trial


func _refresh() -> void:
	var seats := controller.record.seats
	var config := _shown.config
	var over := _shown.is_over()
	var player := _tray_player()
	if not over and _shown.seeds_left(player, _selected) == 0:
		for plant in Garden.PLANTS:
			if _shown.seeds_left(player, plant) > 0:
				_selected = plant
				break

	var now: SeasonReport = null      # forecast of the position as it stands
	var with_seed: SeasonReport = null
	var board := _shown
	# Mid season or the moment before it turns. A finished match has nothing left to forecast.
	if not over:
		now = _shown.forecast()
		if _pending >= 0:
			board = _preview_state()
			with_seed = board.forecast()
	var forecast := with_seed if with_seed != null else now
	view.show_state(board)
	view.set_preview(_pending)
	var warnings := PackedInt32Array()
	var spreads: Array[Dictionary] = []
	if forecast != null:
		for dead in forecast.all_withered():
			warnings.append(dead["cell"])
		spreads = forecast.spreads
	view.set_warnings(warnings)
	view.set_spreads(spreads)
	var marked := _inspected
	if marked < 0 and _pending < 0:
		marked = _last
	view.set_highlight(PackedInt32Array([marked]) if marked >= 0 else PackedInt32Array())

	for p in 2:
		header.names[p] = BoardText.seat_name(seats, p)
		header.score[p] = _shown.score[p]
	var season := mini(_shown.season, config.seasons - 1)
	header.season = season
	header.seasons = config.seasons
	header.title = Strings.t("board.season_%d" % (season % 4))
	header.note = Strings.t("board.season_of", {"season": season + 1, "total": config.seasons})
	var turns: Array[int] = []
	for i in config.plantings_per_season():
		turns.append(_shown.player_at(season, i))
	header.turns = turns
	header.done = turns.size() if over else _shown.ply
	header.active = -1 if over or _shown.ply >= turns.size() else _shown.to_move()
	header.queue_redraw()

	if BoardText.is_you(seats, player):
		seeds_title.text = Strings.t("board.your_seeds")
	else:
		seeds_title.text = Strings.t("board.seeds_of", {"name": BoardText.seat_name(seats, player)})
	for card in cards:
		var left := _shown.seeds_left(player, card.plant)
		card.set_seed(left, card.plant == _selected and left > 0)

	if _inspected >= 0:
		info.text = BoardText.cell_line(board, _inspected, forecast, seats)
	elif _pending >= 0:
		info.text = BoardText.preview_line(board, _pending, now, with_seed)
	elif _note != "":
		info.text = _note
	elif over:
		info.text = Strings.t("board.over")
	else:
		info.text = BoardText.about_line(_selected, config)

	var subject := Garden.EMPTY
	if _inspected >= 0:
		subject = int(board.kind[_inspected])
	elif _pending >= 0 or (_note == "" and not over):
		subject = _selected
	entry.show_plant(subject)
	# The key is only needed while there is a warning or shade on the bed to read.
	legend.visible = not warnings.is_empty() or board.shaded_cells().has(1)

	undo_button.visible = can_plant() and _pending >= 0
	var args := {"plant": BoardText.plant_name(_selected).to_lower()}
	if can_plant():
		primary.disabled = _pending < 0
		primary.text = Strings.t("board.confirm" if _pending >= 0 else "board.choose_plot", args)
	else:
		primary.disabled = true
		if over or _shown.ply >= turns.size():
			primary.text = Strings.t("board.over" if over else "board.season_ends")
		else:
			primary.text = Strings.t("board.waiting", {"name": BoardText.seat_name(seats, _shown.to_move())})


func _build() -> void:
	var box := VBoxContainer.new()
	box.name = "Layout"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 4
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	header = MatchHeader.new()
	box.add_child(header)

	view = BoardView.new()
	view.custom_minimum_size = Vector2(288, 288)  # it grows; this is for short phones
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.cell_tapped.connect(_on_cell_tapped)
	box.add_child(view)

	entry = EntryPanel.new()
	info = entry.body
	entry.note.visible = false
	legend = BedKey.new()
	legend.visible = false
	entry.add_under(legend)
	box.add_child(entry)

	var titles := HBoxContainer.new()
	box.add_child(titles)
	seeds_title = Label.new()
	seeds_title.theme_type_variation = &"Heading"
	seeds_title.add_theme_font_size_override("font_size", 17)
	seeds_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seeds_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	titles.add_child(seeds_title)
	# The way out on a phone with no Back button; an unfinished match is kept.
	home_button = Button.new()
	home_button.text = Strings.t("common.home")
	BoardUi.word(home_button)
	Icons.on_button(home_button, "home", 20)
	home_button.pressed.connect(func():
		Feedback.play(&"tap")
		App.goto("home"))
	titles.add_child(home_button)

	var tray := HBoxContainer.new()
	tray.add_theme_constant_override("separation", 5)
	box.add_child(tray)
	for plant in Garden.PLANTS:
		var card := SeedCard.new(plant)
		card.pressed.connect(_on_seed_pressed.bind(plant))
		tray.add_child(card)
		cards.append(card)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	undo_button = Button.new()
	undo_button.text = Strings.t("board.undo")
	BoardUi.secondary(undo_button)
	Icons.on_button(undo_button, "undo", 20)
	undo_button.custom_minimum_size.x = 104
	undo_button.visible = false
	undo_button.pressed.connect(_on_undo)
	buttons.add_child(undo_button)
	primary = Button.new()
	primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	BoardUi.primary(primary)
	primary.pressed.connect(_on_primary)
	buttons.add_child(primary)
