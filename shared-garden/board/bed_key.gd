extends Control
## The key to the bed, drawn so it needs no sentence: the warning badge "Will die", and a small
## plot of worked soil under the brushed blue shade "Shade". It draws what the bed itself draws.

const HEIGHT := 22.0
const SIZE := 12
const PLOT := 18.0


func _init() -> void:
	custom_minimum_size = Vector2(160, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var font := get_theme_default_font()
	var middle := HEIGHT * 0.5
	BedArt.draw_glow(self, Vector2(9.0, middle), 13.0, Color(1.0, 0.8, 0.25, 0.35))
	PlantArt.draw_warning(self, Vector2(9.0, middle), 8.5)
	var words := Strings.t("board.key_dies")
	draw_string(font, Vector2(23.0, middle + 4.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Palette.MUTED)
	var x := 23.0 + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 18.0
	var plot := Rect2(x, middle - PLOT * 0.5, PLOT, PLOT)
	BedArt.draw_plot_shadow(self, plot)
	PlantArt.draw_soil(self, plot, 3)
	PlantArt.draw_shade(self, plot)
	draw_string(font, Vector2(x + PLOT + 6.0, middle + 4.5), Strings.t("board.key_shade"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Palette.MUTED)
