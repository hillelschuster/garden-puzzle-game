class_name MatchHeader
extends Control
## Top of the match screen: both gardeners with their scores, the season, and one dot for each
## planting of the season in the colour of whoever makes it.

var names: Array[String] = ["", ""]
var score: Array[int] = [0, 0]
var active := -1              ## whose turn it is (-1 = nobody)
var title := ""
var turns: Array[int] = []    ## the player of each planting this season
var done := 0                 ## plantings already made this season


func _init() -> void:
	custom_minimum_size = Vector2(0, 62)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var font := get_theme_default_font()
	for p in 2:
		var at := Vector2(24.0 if p == 0 else size.x - 24.0, 31.0)
		if p == active:
			draw_circle(at, 24.0, Palette.WARNING)
		PlantArt.draw_pot(self, at, 19.0, p)
		var x := 54.0 if p == 0 else size.x - 154.0
		var align := HORIZONTAL_ALIGNMENT_LEFT if p == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(font, Vector2(x, 22), names[p], align, 100.0, 13, Palette.MUTED)
		draw_string(font, Vector2(x, 50), str(score[p]), align, 100.0, 26, Palette.INK)
	draw_string(font, Vector2(size.x * 0.5 - 70.0, 24), title, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 16, Palette.INK)
	var step := 15.0
	var x0 := size.x * 0.5 - step * (turns.size() - 1) * 0.5
	for i in turns.size():
		var at := Vector2(x0 + step * i, 44.0)
		var ink := Palette.NIGHT if turns[i] == 0 else Palette.TERRA
		if i < done:
			draw_circle(at, 4.0, Color(ink, 0.3))
		elif i == done:
			draw_circle(at, 6.5, ink)
		else:
			draw_arc(at, 4.0, 0.0, TAU, 20, ink, 1.6)
