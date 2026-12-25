class_name MatchHeader
extends Control
## Top of the match screen: both gardeners with their scores, the season, and one small pot for
## each planting of the season, in the pots of whoever makes it.

const EDGE := 4.0
const POT := 15.0

var names: Array[String] = ["", ""]
var score: Array[int] = [0, 0]
var active := -1              ## whose turn it is (-1 = nobody)
var title := ""
var note := ""                ## under the title, small ("2 of 4")
var season := -1              ## colours the title (-1 = plain ink)
var turns: Array[int] = []    ## the player of each planting this season
var done := 0                 ## plantings already made this season


func _init() -> void:
	custom_minimum_size = Vector2(0, 66)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var small := get_theme_default_font()
	var serif := Type.serif(600)
	var half := size.x * 0.5
	for p in 2:
		var left := p == 0
		var at := Vector2(EDGE + POT + 2.0 if left else size.x - EDGE - POT - 2.0, 40.0)
		if p == active:
			draw_arc(at, POT + 4.0, 0.0, TAU, 40, Palette.INK, 2.0, true)
		PlantArt.draw_pot(self, at, POT, p)
		var width := maxf(40.0, half - 66.0 - (EDGE + POT * 2.0 + 14.0))
		var x := EDGE + POT * 2.0 + 14.0 if left else size.x - EDGE - POT * 2.0 - 14.0 - width
		var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		draw_string(small, Vector2(x, 24), names[p], align, width, 12,
			Palette.INK if p == active else Palette.MUTED)
		draw_string(serif, Vector2(x, 54), str(score[p]), align, width, 34, Palette.INK)
	var ink := Palette.INK if season < 0 else Palette.season_ink(season)
	draw_string(serif, Vector2(half - 80.0, 22), title, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 21, ink)
	if not note.is_empty():
		draw_string(small, Vector2(half - 60.0, 38), note, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Palette.MUTED)
	var step := 14.0
	var x0 := half - step * (turns.size() - 1) * 0.5
	for i in turns.size():
		_draw_turn(Vector2(x0 + step * i, 54.0), turns[i], i)


## A planting still to come or made, drawn as the pot it goes in.
func _draw_turn(at: Vector2, player: int, i: int) -> void:
	var fade := 0.28 if i < done else 1.0
	var radius := 5.0 if i == done else 4.0
	if player == 0:
		draw_circle(at, radius, Color(Palette.NIGHT, fade), true, -1.0, true)
	else:
		draw_circle(at, radius, Color(Palette.CARD, fade), true, -1.0, true)
		draw_arc(at, radius - 0.6, 0.0, TAU, 24, Color(Palette.TERRA, fade), 1.6, true)
	if i == done:
		draw_arc(at, radius + 2.5, 0.0, TAU, 24, Palette.INK, 1.0, true)
