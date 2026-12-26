extends Control
## A finished match again, one moment at a time, and the season clip to send.
## open() takes {"record": MatchRecord} and may take {"step": int} to start further in.

const Steps := preload("res://replay/replay_steps.gd")
const Strip := preload("res://replay/replay_strip.gd")
const Clip := preload("res://replay/season_clip.gd")
const Looks := preload("res://rewards/looks.gd")
const Look := preload("res://online/online_look.gd")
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
var picture: Control             ## beside the words: what was planted, or the season's mark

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
	picture.queue_redraw()
	_refresh_buttons()


## What happened at a step, in words.
func describe(at: int) -> String:
	var step := steps[at]
	match step["kind"]:
		Steps.PLANT:
			var who := BoardText.seat_name(record.seats, step["player"])
			if step["cell"] < 0:
				return Strings.t("board.passes", {"name": who})
			return Strings.t("replay.planted", {"name": who, "plant": BoardText.a_plant(step["plant"])})
		Steps.SEASON:
			var report: SeasonReport = step["report"]
			var count := report.all_withered().size()
			var line := Strings.t("board.turned_none" if count == 0 else "board.turned",
				{"season": report.season + 1, "count": count})
			if at == steps.size() - 1 and report.after.is_over():
				line += " " + BoardText.win_line(record.seats, report.after.winner())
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
	Icons.on_button(play_button, mark, 20)


## The moment's picture: the plant in its gardener's pot, a season's leaf, or a sprout at the start.
func _draw_picture() -> void:
	if steps.is_empty():
		return
	var step := steps[index]
	var at := picture.size * 0.5
	var r := picture.size.x * 0.5
	match step["kind"]:
		Steps.PLANT:
			if step["cell"] < 0:
				Icons.draw(picture, "seed", at, r * 0.8)
				return
			BedArt.draw_contact_shadow(picture, at, r * 0.9, 0.8)
			PlantArt.draw_pot(picture, at, r * 0.9, step["player"])
			PlantArt.draw_plant(picture, step["plant"], at, r * 0.62, step["player"])
		Steps.SEASON:
			var season: int = step["season"]
			BedArt.draw_glow(picture, at, r * 1.4, Color(Palette.season_ink(season), 0.25))
			Icons.draw(picture, "sun", at, r * 0.85)
		_:
			Icons.draw(picture, "sprout", at, r * 0.85)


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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	picture = Control.new()
	picture.custom_minimum_size = Vector2(46, 46)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(_draw_picture)
	row.add_child(picture)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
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

	# The player: the year as a line, and under it step back, play, step on.
	var player := PanelContainer.new()
	var paper := BoardUi.card()
	paper.content_margin_top = 4
	paper.content_margin_bottom = 10
	paper.shadow_color = UiTheme.SHADOW
	paper.shadow_size = 8
	paper.shadow_offset = Vector2(0, 2)
	paper.anti_aliasing = true
	player.add_theme_stylebox_override("panel", paper)
	box.add_child(player)
	var deck := VBoxContainer.new()
	deck.add_theme_constant_override("separation", 2)
	player.add_child(deck)
	strip = Strip.new()
	strip.picked.connect(_on_picked)
	deck.add_child(strip)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 14)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	deck.add_child(controls)
	previous_button = _round(controls, "replay.previous", "back", _on_previous)
	play_button = _button(controls, "replay.play", func(): set_playing(not playing))
	_pill(play_button)
	next_button = _round(controls, "replay.next", "next", _on_next)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	box.add_child(bottom)
	var back := _button(bottom, "common.back", func(): App.back())
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 104
	Icons.on_button(back, "back", 18)
	share_button = _button(bottom, "replay.share", share_clip)
	BoardUi.primary(share_button)
	Icons.on_button(share_button, "share", 22, true)
	Look.center_icon(share_button)
	Look.center_icon(back)


## A round button holding only a painted mark; its name is kept for screen readers.
func _round(parent: Control, key: String, mark: String, action: Callable) -> Button:
	var button := Button.new()
	button.tooltip_text = Strings.t(key)
	button.custom_minimum_size = Vector2(48, 48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.icon = Icons.sized(mark, 20)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	_dress(button, 24)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := button.get_theme_stylebox(state)
		box.content_margin_left = 0
		box.content_margin_right = 0
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## The middle button of the player: a wide cream pill.
func _pill(button: Button) -> void:
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(136, 48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_constant_override("h_separation", 10)
	_dress(button, 24)


## Cream, round-cornered, a hairline edge and a soft shadow; pressed sinks into the paper, and
## a button that cannot be used fades.
func _dress(button: Button, corner: int) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Palette.CARD
		box.border_color = Palette.LINE.darkened(0.08)
		box.set_border_width_all(1)
		box.set_corner_radius_all(corner)
		box.content_margin_left = 16
		box.content_margin_right = 22
		box.anti_aliasing = true
		box.shadow_color = UiTheme.SHADOW
		box.shadow_size = 5
		box.shadow_offset = Vector2(0, 2)
		if state.contains("pressed"):
			box.bg_color = Palette.SOIL
			box.shadow_size = 1
			box.shadow_offset = Vector2(0, 0)
		elif state == "disabled":
			box.bg_color = Color(Palette.CARD, 0.5)
			box.border_color = Color(Palette.LINE, 0.6)
			box.shadow_size = 0
		elif state == "focus":
			box.draw_center = false
			box.border_color = Color.TRANSPARENT
			box.shadow_size = 0
		button.add_theme_stylebox_override(state, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Palette.INK)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.35))


func _button(parent: Control, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = Strings.t(key)
	BoardUi.secondary(button)
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button
