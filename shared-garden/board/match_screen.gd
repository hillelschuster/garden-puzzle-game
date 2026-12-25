extends Control
## Temporary match screen (Board block replaces it): pick a seed, tap a free plot.
## open() takes {"record": MatchRecord} or {"seats": [seat, seat]}.

var controller: MatchController
var view: BoardView
var _status: Label
var _tray: HBoxContainer
var _selected := Garden.SUNFLOWER


func open(params: Dictionary) -> void:
	var record: MatchRecord = params.get("record")
	if record == null:
		record = MatchRecord.new()
		record.seats = params.get("seats", record.seats)
	_build()
	controller = MatchController.new()
	add_child(controller)
	controller.turn_started.connect(func(_player): _refresh())
	controller.match_ended.connect(_on_match_ended)
	if not controller.start(record, self):
		_status.text = Strings.t("board.seat_unavailable")
		return
	_refresh()


func present_planting(_player: int, _move: int, state: GardenState) -> void:
	view.show_state(state)


func present_season(report: SeasonReport) -> void:
	var animator := SeasonAnimator.new()
	add_child(animator)
	await animator.play(view, report)
	animator.queue_free()
	_refresh()


func _build() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	view = BoardView.new()
	view.custom_minimum_size = Vector2(374, 374)
	view.cell_tapped.connect(_on_cell_tapped)
	box.add_child(view)
	_tray = HBoxContainer.new()
	_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_tray)
	for plant in Garden.PLANTS:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(58, 56)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func():
			_selected = plant
			_refresh())
		_tray.add_child(b)


func _refresh() -> void:
	var state := controller.state
	view.show_state(state)
	var warnings := PackedInt32Array()
	if not state.is_over():
		for dead in state.forecast().all_withered():
			warnings.append(dead["cell"])
	view.set_warnings(warnings)
	var player := 0 if state.is_over() else state.to_move()
	if not state.is_over() and state.seeds_left(player, _selected) == 0:
		for plant in Garden.PLANTS:
			if state.seeds_left(player, plant) > 0:
				_selected = plant
				break
	for i in 6:
		var b: Button = _tray.get_child(i)
		var left := state.seeds_left(player, i + 1)
		b.text = "%s\n%d" % [Strings.t("common.plant_" + Garden.NAMES[i + 1]), left]
		b.disabled = left == 0
		b.set_pressed_no_signal(i + 1 == _selected)
	if not state.is_over():
		_status.text = Strings.t("board.status", {
			"season": state.season + 1, "player": state.to_move() + 1,
			"a": state.score[0], "b": state.score[1]})


func _on_cell_tapped(cell: int) -> void:
	if controller.state.is_over():
		return
	var gardener := controller.current_gardener() as HumanGardener
	if gardener != null:
		gardener.choose(Garden.move(_selected, cell, controller.state.config.cell_count()))


func _on_match_ended(winner: int) -> void:
	Save.add_finished_match(controller.record, winner)
	App.goto("result", {"record": controller.record})
