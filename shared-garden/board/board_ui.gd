class_name BoardUi
## The few control styles the match and result screens add to the app theme.


static func primary(button: Button) -> void:
	_style(button, Palette.NIGHT, Palette.PAPER)


static func secondary(button: Button) -> void:
	_style(button, Palette.CARD, Palette.INK)


static func card() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.set_corner_radius_all(14)
	box.set_content_margin_all(10)
	return box


static func _style(button: Button, ground: Color, ink: Color) -> void:
	button.custom_minimum_size.y = 52
	button.clip_text = true
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := card()
		box.bg_color = Color(ground, 0.8) if state == "disabled" else ground
		box.set_corner_radius_all(26)
		button.add_theme_stylebox_override(state, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(key, ink)
