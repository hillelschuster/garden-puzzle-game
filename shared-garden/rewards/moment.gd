extends Control
## The moment after something was earned: stars that fall softly into place one by one in a warm
## light, what they were for, then the new look if one opened, and what comes next. A tap skips to
## the end; with reduced motion it is all still. It lies over the screen until "Continue".

const Rewards := preload("res://rewards/rewards.gd")
const Stars := preload("res://rewards/stars.gd")
const StarBar := preload("res://rewards/star_bar.gd")
const LookPicture := preload("res://rewards/look_picture.gd")

const NIGHT := Color8(20, 28, 58)
const MOST_STARS := 5    ## drawn; more are counted in the words
const MOST_LINES := 3
const START := 0.2      ## seconds before the first star starts to fall
const BETWEEN := 0.26    ## seconds between one star and the next
const FALL := 0.32       ## seconds a star takes to settle into place
const REVEAL := 0.4      ## seconds the new look takes to appear

var ids: Array = []
var before := 0          ## stars held before these
var look: Dictionary = {}
var use_button: Button
var continue_button: Button

var _stage: Control
var _reveal: Control
var _look_card_node: Control
var _swept := false
var _fade: Tween
var _time := 0.0
var _lit := 0


## Celebrates whatever is newly earned, over `screen`. Returns null if there is nothing new.
static func show_new(screen: Control) -> Control:
	Rewards.sync()
	var fresh := Rewards.unseen()
	if fresh.is_empty():
		return null
	var held := Rewards.count() - fresh.size()
	Rewards.mark_shown(fresh)
	return show_for(screen, fresh, held)


static func show_for(screen: Control, p_ids: Array, p_before: int) -> Control:
	var out: Control = load("res://rewards/moment.gd").new()
	out.ids = p_ids
	out.before = p_before
	out.name = "Moment"
	screen.add_child(out)
	return out


static func words_for(id: String) -> String:
	if id == Rewards.LESSONS:
		return Strings.t("rewards.earned_lessons")
	var parts := id.split(".")
	if parts[0] == "streak":
		return Strings.t("rewards.earned_streak", {"days": parts[1]})
	return Strings.t("rewards.earned_match",
		{"name": Strings.t("neighbours." + parts[0]), "goal": goal_words(parts[1])})


static func goal_words(goal: String) -> String:
	return Strings.t("rewards.goal_" + goal, {"points": Rewards.MARGIN})


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var after := before + ids.size()
	var opened := Rewards.unlocked_between(before, after)
	if not opened.is_empty():
		look = opened[-1]

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 330
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(column)

	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(330, 120)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	column.add_child(_stage)
	Shine.rays(_stage, Vector2(165, 62), 150.0)

	var title := _line(column, Strings.t("rewards.earned_one" if ids.size() == 1 else "rewards.earned_many",
		{"count": ids.size()}), 28, Stars.GOLD_LIGHT)
	title.add_theme_font_override("font", Type.serif(600))
	Shine.sweep(title, _landed(mini(ids.size(), MOST_STARS) - 1))
	for i in mini(ids.size(), MOST_LINES):
		_line(column, words_for(ids[i]), 14, Palette.PAPER)
	if ids.size() > MOST_LINES:
		_line(column, Strings.t("rewards.and_more", {"count": ids.size() - MOST_LINES}), 13,
			Color(Palette.PAPER, 0.7))

	if not look.is_empty():
		_reveal = VBoxContainer.new()
		_reveal.add_theme_constant_override("separation", 8)
		_reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(_reveal)
		var holder := CenterContainer.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reveal.add_child(holder)
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", _look_card())
		holder.add_child(card)
		var halo := LookPicture.new(look["id"], look["kind"])
		halo.custom_minimum_size = Vector2(150, 112)
		card.add_child(halo)
		_look_card_node = card
		_line(_reveal, Strings.t("rewards.new_look", {"name": Strings.t("rewards.look_" + look["id"])}),
			17, Palette.PAPER)
		use_button = _button(_reveal, Strings.t("rewards.use"), true)
		use_button.pressed.connect(func():
			Feedback.play(&"bloom")
			Rewards.wear(look["id"])
			use_button.text = Strings.t("rewards.using")
			use_button.disabled = true
			halo.queue_redraw())

	_line(column, "%s. %s" % [Strings.t("rewards.stars", {"count": after, "total": Rewards.all_ids().size()}),
		StarBar.next_line(after)], 13, Color(Palette.PAPER, 0.75))
	continue_button = _button(column, Strings.t("rewards.continue"), false)
	continue_button.pressed.connect(func():
		Feedback.play(&"tap")
		queue_free())

	if Shine.calm():
		_time = 10.0
	else:
		modulate.a = 0.0
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", 1.0, 0.25)
	_show_reveal()


## Every star already lit and the look shown (for the screen pictures, and a tap to skip).
func skip_ahead() -> void:
	_time = maxf(_time, 10.0)
	_lit = mini(ids.size(), MOST_STARS)
	_swept = true
	if _fade != null:
		_fade.kill()
	modulate.a = 1.0
	_show_reveal()


## A tap on the dark (not on a button) skips to the end; a second one does nothing.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _time < _done():
		skip_ahead()
		accept_event()


func _process(delta: float) -> void:
	_time += delta
	var most := mini(ids.size(), MOST_STARS)
	while _lit < most and _time >= _landed(_lit):
		Feedback.play(&"bloom", 1.0 + 0.12 * _lit)
		Shine.burst(_stage, _star_at(_lit), _radius() * 0.9)
		_lit += 1
	_show_reveal()
	_stage.queue_redraw()
	queue_redraw()


## When star `i` lands, in seconds from the start.
func _landed(i: int) -> float:
	return START + BETWEEN * i + FALL


## When everything has arrived.
func _done() -> float:
	return _landed(mini(ids.size(), MOST_STARS) - 1) + 0.25 + REVEAL


func _show_reveal() -> void:
	if _reveal == null:
		return
	var from := _landed(mini(ids.size(), MOST_STARS) - 1) + 0.25
	var t := clampf((_time - from) / REVEAL, 0.0, 1.0)
	_reveal.modulate.a = smoothstep(0.0, 1.0, t)
	if t > 0.0 and not _swept and not Shine.calm() and _look_card_node != null:
		_swept = true
		Shine.sweep(_look_card_node, 0.1)


## Deep night with a warm light rising behind the stars.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.985))
	var at := _stage.global_position - global_position + _stage.size * 0.5
	BedArt.draw_glow(self, at, size.x * 0.95, Color(0.95, 0.62, 0.28, 0.16))
	BedArt.draw_glow(self, at, size.x * 0.45, Color(1.0, 0.82, 0.48, 0.14))


func _radius() -> float:
	var count := mini(ids.size(), MOST_STARS)
	return 36.0 if count <= 2 else (30.0 if count <= 4 else 25.0)


func _star_at(i: int) -> Vector2:
	var middle := i - (mini(ids.size(), MOST_STARS) - 1) * 0.5
	return _stage.custom_minimum_size * 0.5 + Vector2(middle * _radius() * 2.3, absf(middle) * _radius() * 0.18)


func _draw_stage() -> void:
	var radius := _radius()
	for i in mini(ids.size(), MOST_STARS):
		var at := _star_at(i)
		var age := _time - _landed(i)
		if age < -FALL:
			# Still to come: a faint outline where it will land.
			Stars.star(_stage, at, radius * 0.82, false, Color(Stars.GOLD_LIGHT, 0.22))
			continue
		if age < 0.0:
			# Falling softly into place, growing clearer as it comes.
			var t := 1.0 + age / FALL
			var eased := 1.0 - pow(1.0 - t, 3.0)
			var drop := at - Vector2(0, radius * 0.9 * (1.0 - eased))
			Stars.star(_stage, at, radius * 0.82, false, Color(Stars.GOLD_LIGHT, 0.22 * (1.0 - t)))
			Shine.glow(_stage, drop, radius * 1.4, Color(Shine.WARM, 0.25 * eased))
			_star(drop, radius * (1.18 - 0.18 * eased), eased)
			continue
		# Landed: a warm bloom that settles to a steady glow, and now and then a glint.
		var bloom := exp(-age * 4.0)
		Shine.glow(_stage, at, radius * (1.7 + 0.5 * bloom), Color(Shine.WARM, 0.42 + 0.4 * bloom))
		_star(at, radius * (1.0 + 0.05 * bloom), 1.0)
		var flash := Stars.twinkle(_time, i * 0.23, 3.2)
		Shine.spark(_stage, at + Vector2(radius * 0.45, -radius * 0.55), radius * 0.8 * flash, Color(1, 1, 1, flash))


func _star(at: Vector2, radius: float, alpha: float) -> void:
	Icons.draw(_stage, "star", at, radius * 1.2, false, Color(1, 1, 1, alpha))


## The card the new look is shown on: cream, a rim of gold, a little warm light round it.
func _look_card() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.set_corner_radius_all(UiTheme.CORNER)
	box.border_color = Color8(212, 160, 58)
	box.set_border_width_all(2)
	box.shadow_color = Color(Shine.GOLD, 0.35)
	box.shadow_size = 14
	box.anti_aliasing = true
	box.set_content_margin_all(8)
	return box


func _line(parent: Control, text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, gold: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 48
	if gold:
		# Gold enamel: the one button that matters here.
		var up := UiTheme.enamel(Color8(255, 222, 128), Color8(222, 158, 44), Color8(150, 98, 20))
		var down := UiTheme.enamel(Color8(230, 170, 52), Color8(200, 138, 34), Color8(130, 84, 16), true)
		for state in ["normal", "hover", "focus"]:
			button.add_theme_stylebox_override(state, up)
		button.add_theme_stylebox_override("pressed", down)
		button.add_theme_stylebox_override("disabled", down)
	else:
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var box := BoardUi.card()
			box.bg_color = Palette.CARD.darkened(0.08) if state == "pressed" else Palette.CARD
			box.border_color = Palette.LINE
			box.anti_aliasing = true
			button.add_theme_stylebox_override(state, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(key, Palette.INK)
	parent.add_child(button)
	return button
