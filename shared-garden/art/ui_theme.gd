class_name UiTheme
## The one theme of the app. Art block: fonts and every control style go here,
## so no screen shows an engine-default control.


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Palette.INK)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.MUTED)
	for entry in [["normal", Palette.CARD], ["hover", Palette.CARD], ["pressed", Palette.WARNING], ["disabled", Palette.SOIL]]:
		var box := StyleBoxFlat.new()
		box.bg_color = entry[1]
		box.set_corner_radius_all(14)
		box.set_content_margin_all(10)
		theme.set_stylebox(entry[0], "Button", box)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return theme
