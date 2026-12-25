extends Control
## A finished match again, one moment at a time, and the season clip to send.
## open() takes {"record": MatchRecord} and may take {"step": int} to start further in.

const Steps := preload("res://replay/replay_steps.gd")
const Strip := preload("res://replay/replay_strip.gd")
const Clip := preload("res://replay/season_clip.gd")
const Looks := preload("res://rewards/looks.gd")
const PLAY_PAUSE := 0.6   ## seconds between plantings while playing
const CLIP_PATH := "user://clips/shared-garden.gif"

var record: MatchRecord
var steps: Array[Dictionary] = []
var index := 0
var playing := false
var view: BoardView
var header: MatchHeader
var strip: Strip
var info: Label
var where: Label
var previous_button: Button
var play_button: Button
var next_button: Button
var share_button: Button
var status: Label

var _animator: SeasonAnimator
var _wait := 0.0
var _clip: Clip
var _made := false  ## the clip of this match is already saved


func open(params: Dictionary) -> void:
	record = params.get("record")
	Looks.dress(record.seats if record != null else [])
	_build()
	if record == null:
		info.text = Strings.t("replay.no_match")
		for button in [previous_button, play_button, next_button, share_button]:
			button.disabled = true
		return
	steps = Steps.build(record)
	strip.set_steps(steps)
	show_step(int(params.get("step", 0)))


func is_turning() -> bool:
	return _animator != null


## Jumps to a moment without movement.
func show_step(step: int) -> void:
	if steps.is_empty():
		return
	_stop_turn()
	if _clip == null:
		status.visible = false
	index = clampi(step, 0, steps.size() - 1)
	_wait = PLAY_PAUSE
	_refresh()


## The next moment; a season turns in front of you.
func step_forward() -> void:
	if steps.is_empty() or index >= steps.size() - 1:
		return
	var next := steps[index + 1]
	if next["kind"] != Steps.SEASON:
		show_step(index + 1)
		if next["cell"] >= 0:
			view.drop(next["cell"])
			Feedback.play(&"plant")
		return
	_stop_turn()
	index += 1
	_refresh()
	_turn(next["report"])


func set_playing(on: bool) -> void:
	if on and index >= steps.size() - 1:
		show_step(0)
	playing = on
	_wait = 0.0 if on else PLAY_PAUSE
	_refresh_buttons()


func _process(delta: float) -> void:
	if not playing or is_turning():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if index >= steps.size() - 1:
		set_playing(false)
		return
	step_forward()
	_wait = PLAY_PAUSE


func _turn(report: SeasonReport) -> void:
	var animator := SeasonAnimator.new()
	# On a short phone there is no gap over the bed, so the turn's strip lies over the header:
	# then it must show the scores itself.
	animator.show_tally = view.cell_rect(0).position.y < 26.0
	_animator = animator
	add_child(animator)
	for p in 2:
		header.score[p] = report.score_before[p]
	header.queue_redraw()
	view.show_state(report.before)
	animator.score_landed.connect(_on_score_landed.bind(animator))
	await animator.play(view, report)
	animator.queue_free()
	if _animator == animator:
		_animator = null
		_wait = PLAY_PAUSE
	# A turn that was cut short has drawn its own ending: draw the moment now shown again.
	if not is_turning():
		_refresh()


func _stop_turn() -> void:
	if _animator != null:
		_animator.skip()
		_animator = null


func _on_score_landed(player: int, points: int, from: SeasonAnimator) -> void:
	if from != _animator:
		return
	header.score[player] += points
	header.queue_redraw()


func _on_tapped(_cell: int) -> void:
	if _animator != null:
		_animator.skip()


func _on_previous() -> void:
	set_playing(false)
	show_step(index - 1)


func _on_next() -> void:
	set_playing(false)
	step_forward()


func _on_picked(step: int) -> void:
	set_playing(false)
	show_step(step)


# ---- drawing -----------------------------------------------------------------

func _refresh() -> void:
	var step := steps[index]
	var state: GardenState = step["state"]
	var config := state.config
	var season := mini(step["season"], config.seasons - 1)

	var shown := state
	if step["kind"] == Steps.SEASON and is_turning():
		shown = step["report"].before
	view.show_state(shown)
	var warnings := PackedInt32Array()
	var highlight := PackedInt32Array()
	if step["kind"] == Steps.PLANT:
		for dead in state.forecast().all_withered():
			warnings.append(dead["cell"])
		if step["cell"] >= 0:
			highlight.append(step["cell"])
	view.set_warnings(warnings)
	view.set_highlight(highlight)

	for p in 2:
		header.names[p] = BoardText.seat_name(record.seats, p)
		if not is_turning():
			header.score[p] = state.score[p]
	header.season = season
	header.title = Strings.t("board.season_%d" % (season % 4))
	header.note = Strings.t("board.season_of", {"season": season + 1, "total": config.seasons})
	var turns: Array[int] = []
	for i in config.plantings_per_season():
		turns.append(state.player_at(season, i))
	header.turns = turns
	header.done = step["done"]
	header.queue_redraw()

	info.text = describe(index)
	var total := record.moves.size()
	match step["kind"]:
		Steps.SEASON:
			where.text = Strings.t("replay.season_end", {"season": season + 1})
		Steps.PLANT:
			where.text = Strings.t("replay.move", {"move": step["move"], "total": total})
		_:
			where.text = Strings.t("replay.opening")
	strip.set_current(index)
	_refresh_buttons()


## What happened at a step, in words.
func describe(at: int) -> String:
	var step := steps[at]
	match step["kind"]:
		Steps.PLANT:
			var who := BoardText.seat_name(record.seats, step["player"])
			if step["cell"] < 0:
				return Strings.t("board.passes", {"name": who})
			return Strings.t("replay.planted",
				{"name": who, "plant": BoardText.plant_name(step["plant"]).to_lower()})
		Steps.SEASON:
			var report: SeasonReport = step["report"]
			var count := report.all_withered().size()
			var line := Strings.t("board.turned_none" if count == 0 else "board.turned",
				{"season": report.season + 1, "count": count})
			if at == steps.size() - 1 and report.after.is_over():
				line += " " + BoardText.win_line(record.seats, report.after.winner()) + "."
			return line
	return Strings.t("replay.start")


func _refresh_buttons() -> void:
	if steps.is_empty():
		return
	previous_button.disabled = index <= 0
	next_button.disabled = index >= steps.size() - 1
	var key := "replay.play"
	if playing:
		key = "replay.pause"
	elif index >= steps.size() - 1:
		key = "replay.again"
	play_button.text = Strings.t(key)
	var mark: String = {"replay.play": "play", "replay.pause": "pause", "replay.again": "again"}[key]
	Icons.on_button(play_button, mark, 18)


# ---- the season clip ---------------------------------------------------------

## Draws the clip, saves it and opens the phone's share sheet. Sharing again reuses the file.
func share_clip() -> void:
	if _clip != null or record == null:
		return
	set_playing(false)
	if not _made:
		share_button.disabled = true
		_clip = Clip.new()
		add_child(_clip)
		_clip.progressed.connect(_on_progress)
		_on_progress(0.0)
		var bytes: PackedByteArray = await _clip.make(record)
		_clip.queue_free()
		_clip = null
		share_button.disabled = false
		_made = not bytes.is_empty() and _save(bytes)
	if not _made:
		_say("replay.failed")
		return
	var sent := Share.file(CLIP_PATH, "image/gif", Strings.t("replay.share_message"))
	_say("replay.sent" if sent else "replay.unavailable")


func _on_progress(part: float) -> void:
	_say("replay.making", {"percent": int(part * 100.0)})


func _say(key: String, args: Dictionary = {}) -> void:
	status.text = Strings.t(key, args)
	status.visible = true


func _save(bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(CLIP_PATH.get_base_dir())
	var file := FileAccess.open(CLIP_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.close()
	return true


# ---- layout ------------------------------------------------------------------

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
	box.add_child(header)

	view = BoardView.new()
	view.custom_minimum_size = Vector2(280, 280)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.cell_tapped.connect(_on_tapped)
	box.add_child(view)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", BoardUi.card())
	panel.custom_minimum_size.y = 76
	box.add_child(panel)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(lines)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 14)
	lines.add_child(info)
	where = Label.new()
	where.add_theme_font_size_override("font_size", 12)
	where.add_theme_color_override("font_color", Palette.MUTED)
	lines.add_child(where)
	status = Label.new()  # how the clip is getting on; hidden until there is something to say
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", Palette.TERRA)
	status.visible = false
	lines.add_child(status)

	strip = Strip.new()
	strip.picked.connect(_on_picked)
	box.add_child(strip)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	box.add_child(controls)
	previous_button = _button(controls, "replay.previous", _on_previous)
	Icons.on_button(previous_button, "back", 18)
	play_button = _button(controls, "replay.play", func(): set_playing(not playing))
	next_button = _button(controls, "replay.next", _on_next)
	Icons.on_button(next_button, "next", 18)
	next_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for button in [previous_button, play_button, next_button]:
		_narrow(button)  # three in a row: the words need the room beside the icons

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	box.add_child(bottom)
	var back := _button(bottom, "common.back", func(): App.back())
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 104
	share_button = _button(bottom, "replay.share", share_clip)
	BoardUi.primary(share_button)
	Icons.on_button(share_button, "share", 22, true)


func _narrow(button: Button) -> void:
	button.add_theme_constant_override("h_separation", 4)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_left = 4
		box.content_margin_right = 4
		button.add_theme_stylebox_override(state, box)


func _button(parent: Control, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = Strings.t(key)
	BoardUi.secondary(button)
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button
