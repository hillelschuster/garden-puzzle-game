class_name BoardUi
## The few control styles the match and result screens add to the app theme.


static func primary(button: Button) -> void:
	_style(button, Palette.NIGHT, Palette.PAPER, Palette.NIGHT)


static func secondary(button: Button) -> void:
	_style(button, Palette.CARD, Palette.INK, Palette.RULE)


## A button that reads as a word on the page, for leaving.
static func word(button: Button) -> void:
	button.custom_minimum_size = Vector2(0, 36)  # as wide as its mark and word
	button.add_theme_constant_override("h_separation", 0)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Palette.MUTED)
	button.add_theme_font_size_override("font_size", 13)
	button.icon = UiTheme._icon(16, '<path d="M10 3 L5 8 L10 13" fill="none" stroke="#656555" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>')


static func card() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.border_color = Palette.LINE
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTheme.CORNER)
	box.set_content_margin_all(10)
	return box


static func _style(button: Button, ground: Color, ink: Color, edge: Color) -> void:
	button.custom_minimum_size.y = 50
	button.clip_text = true
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := card()
		box.bg_color = ground
		box.border_color = edge
		if state == "pressed":
			box.bg_color = ground.darkened(0.12)
		if state == "disabled":
			# Not ready yet: an outline only, so the filled button means "press me".
			box.bg_color = Color.TRANSPARENT
			box.border_color = Palette.RULE
		button.add_theme_stylebox_override(state, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_color_override("font_disabled_color", Palette.MUTED)
