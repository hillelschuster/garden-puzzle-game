extends Control
## The key to the bed, drawn so it needs no sentence: the warning mark "Will die", and a shaded
## plot "Shade". It draws what the bed itself draws.

const HEIGHT := 18.0
const SIZE := 12


func _init() -> void:
	custom_minimum_size = Vector2(150, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var font := get_theme_default_font()
	var middle := HEIGHT * 0.5
	PlantArt.draw_warning(self, Vector2(8.0, middle), 8.0)
	var words := Strings.t("board.key_dies")
	draw_string(font, Vector2(21.0, middle + 4.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Palette.MUTED)
	var x := 21.0 + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 16.0
	var plot := Rect2(x, middle - 8.0, 16.0, 16.0)
	PlantArt.draw_soil(self, plot)
	PlantArt.draw_shade(self, plot)
	draw_string(font, Vector2(x + 22.0, middle + 4.5), Strings.t("board.key_shade"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Palette.MUTED)
