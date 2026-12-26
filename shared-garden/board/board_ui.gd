class_name BoardUi
## The few control styles the match and result screens add to the app theme: the enamel main
## button, cream cards lying on the paper, and a calm "not yet" look for a button that waits.

const SHADOW := Color(0.20, 0.12, 0.05, 0.11)   ## the soft warm shadow a card throws
const GOLD_RIM := Color8(214, 164, 62)          ## the warm rim of a chosen thing
const GOLD_LIGHT := Color(1.0, 0.80, 0.36, 0.42)

static var _enamel: Array[StyleBox] = []


## The one main button of a screen: deep blue enamel. While it waits (disabled) it is a quiet
## panel pressed into the paper with muted words, so the enamel always means "press me".
static func primary(button: Button) -> void:
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 50.0)
	button.clip_text = true
	if _enamel.is_empty():
		_enamel.append(UiTheme.enamel(Color8(66, 88, 160), Palette.NIGHT, Color8(24, 33, 70)))
		_enamel.append(UiTheme.enamel(Palette.NIGHT, Color8(30, 41, 84), Color8(20, 27, 58), true))
	button.add_theme_stylebox_override("normal", _enamel[0])
	button.add_theme_stylebox_override("hover", _enamel[0])
	button.add_theme_stylebox_override("pressed", _enamel[1])
	button.add_theme_stylebox_override("hover_pressed", _enamel[1])
	button.add_theme_stylebox_override("disabled", waiting())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Palette.CARD)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)
	button.add_theme_font_override("font", Type.sans_bold())


## A cream card button with a hairline edge and a soft shadow.
static func secondary(button: Button) -> void:
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 50.0)
	button.clip_text = true
	var normal := card()
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	normal.border_color = Palette.LINE.darkened(0.08)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 2)
	var down: StyleBoxFlat = normal.duplicate()
	down.bg_color = Palette.SOIL
	down.shadow_size = 2
	down.shadow_offset = Vector2(0, 1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("hover_pressed", down)
	button.add_theme_stylebox_override("disabled", waiting())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Palette.INK)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)


## A button that waits: pressed into the paper rather than lying on it, with no shadow.
static func waiting() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.SOIL, 0.5)
	box.border_color = Color(Palette.RULE, 0.38)
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTheme.CORNER)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.anti_aliasing = true
	return box


## A button that reads as a word on the page, for leaving.
static func word(button: Button) -> void:
	button.custom_minimum_size = Vector2(0, 36)  # as wide as its mark and word
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(key, Palette.MUTED)
	button.add_theme_color_override("font_pressed_color", Palette.INK)
	button.add_theme_color_override("font_hover_pressed_color", Palette.INK)
	button.add_theme_font_size_override("font_size", 13)
	Icons.on_button(button, "back", 16)
	button.add_theme_constant_override("h_separation", 5)


## A cream card lying on the paper: rounded, a hairline edge, a soft warm shadow below.
static func card() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.border_color = Palette.LINE
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTheme.CORNER)
	box.set_content_margin_all(10)
	box.shadow_color = SHADOW
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 3)
	box.anti_aliasing = true
	return box


## Light from the upper left on a card drawn by hand: a faint warm glow in its upper corner and
## a bright hairline along its top edge.
static func draw_light(ci: CanvasItem, rect: Rect2, strength := 1.0) -> void:
	var reach := maxf(rect.size.x, rect.size.y) * 0.7
	Shine.glow(ci, rect.position + rect.size * Vector2(0.2, 0.1), reach, Color(1.0, 0.99, 0.94, 0.6 * strength))
	var inset := float(UiTheme.CORNER)
	ci.draw_line(rect.position + Vector2(inset, 1.2), Vector2(rect.end.x - inset, rect.position.y + 1.2),
		Color(1, 1, 1, 0.75 * strength), 1.0, true)
