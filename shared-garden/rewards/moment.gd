extends Control
## The moment after something was earned: stars that light one by one, what they were for, a new
## look if one opened, and what comes next. It lies over the screen until "Continue".

const Rewards := preload("res://rewards/rewards.gd")
const Shine := preload("res://rewards/shine.gd")
const StarBar := preload("res://rewards/star_bar.gd")
const LookPicture := preload("res://rewards/look_picture.gd")

const NIGHT := Color8(20, 28, 58)
const MOST_STARS := 5    ## drawn; more are counted in the words
const MOST_LINES := 3
const BETWEEN := 0.32    ## seconds between one star lighting and the next

var ids: Array = []
var before := 0          ## stars held before these
var look: Dictionary = {}
var use_button: Button
var continue_button: Button

var _stage: Control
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
	add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 330
	column.add_theme_constant_override("separation", 8)
	centre.add_child(column)

	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(330, 120)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	column.add_child(_stage)

	var title := _line(column, Strings.t("rewards.earned_one" if ids.size() == 1 else "rewards.earned_many",
		{"count": ids.size()}), 28, Shine.GOLD_LIGHT)
	title.add_theme_font_override("font", Type.serif(600))
	for i in mini(ids.size(), MOST_LINES):
		_line(column, words_for(ids[i]), 14, Palette.PAPER)
	if ids.size() > MOST_LINES:
		_line(column, Strings.t("rewards.and_more", {"count": ids.size() - MOST_LINES}), 13,
			Color(Palette.PAPER, 0.7))

	if not look.is_empty():
		var halo := LookPicture.new(look["id"], look["kind"])
		halo.custom_minimum_size = Vector2(330, 104)
		column.add_child(halo)
		_line(column, Strings.t("rewards.new_look", {"name": Strings.t("rewards.look_" + look["id"])}),
			17, Palette.PAPER)
		use_button = _button(column, Strings.t("rewards.use"), Shine.GOLD, Palette.INK)
		use_button.pressed.connect(func():
			Feedback.play(&"bloom")
			Rewards.wear(look["id"])
			use_button.text = Strings.t("rewards.using")
			use_button.disabled = true
			halo.queue_redraw())

	_line(column, "%s. %s" % [Strings.t("rewards.stars", {"count": after, "total": Rewards.all_ids().size()}),
		StarBar.next_line(after)], 13, Color(Palette.PAPER, 0.75))
	continue_button = _button(column, Strings.t("rewards.continue"), Palette.CARD, Palette.INK)
	continue_button.pressed.connect(func():
		Feedback.play(&"tap")
		queue_free())

	if not Shine.still():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


## Every star already lit (for the screen pictures).
func skip_ahead() -> void:
	_time = 10.0


func _process(delta: float) -> void:
	_time += delta
	var due := mini(int((_time - 0.25) / BETWEEN) + 1, mini(ids.size(), MOST_STARS)) if _time >= 0.25 else 0
	if Shine.still():
		due = mini(ids.size(), MOST_STARS)
	while _lit < due:
		Feedback.play(&"bloom", 1.0 + 0.12 * _lit)
		_lit += 1
	_stage.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.96))


func _draw_stage() -> void:
	var count := mini(ids.size(), MOST_STARS)
	var radius := 38.0 if count <= 2 else (30.0 if count <= 4 else 26.0)
	var centre := _stage.size * 0.5
	var time := 0.0 if Shine.still() else _time
	Shine.rays(_stage, centre, 150.0, time)
	Shine.glow(_stage, centre, 120.0, Color(Shine.GOLD, 0.35))
	for i in count:
		var at := centre + Vector2((i - (count - 1) * 0.5) * radius * 2.15,
			absf(i - (count - 1) * 0.5) * radius * 0.18)
		var age := time - 0.25 - BETWEEN * i
		var scale := 1.0
		if not Shine.still():
			if age <= 0.0:
				Shine.star(_stage, at, radius * 0.8, false, Color(Shine.GOLD_LIGHT, 0.25))
				continue
			# Arrives large, dips a little, settles.
			scale = 1.0 + 0.7 * maxf(0.0, 1.0 - age / 0.22) - 0.1 * sin(clampf((age - 0.22) / 0.18, 0.0, 1.0) * PI)
			var burst := clampf(age / 0.5, 0.0, 1.0)
			_stage.draw_arc(at, radius * (1.0 + burst), 0.0, TAU, 48, Color(Shine.GOLD_LIGHT, 1.0 - burst), 2.0, true)
		Shine.glow(_stage, at, radius * 1.7, Color(Shine.GOLD_LIGHT, 0.55))
		Shine.star(_stage, at, radius * scale, true)
		Shine.glint(_stage, at + Vector2(radius * 0.45, -radius * 0.55), radius * 0.45,
			Shine.twinkle(time, i * 0.23, 2.2), Color.WHITE)


func _line(parent: Control, text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, ground: Color, ink: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 48
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := BoardUi.card()
		box.bg_color = ground.darkened(0.1) if state == "pressed" else ground
		box.border_color = Shine.GOLD_DEEP
		button.add_theme_stylebox_override(state, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(key, ink)
	parent.add_child(button)
	return button
