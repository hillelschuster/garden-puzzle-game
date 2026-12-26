class_name MatchHeader
extends Control
## Top of the match screen: both gardeners with their pots and scores, the season with a small
## painted mark for each season of the year, and one small pot for each planting of the season,
## in the pots of whoever makes it. The gardener whose turn it is has warm light round the pot.

const EDGE := 4.0
const POT := 16.0
const MARK := 6.0       ## radius of a season mark
const MARK_STEP := 23.0
const TURN_STEP := 15.0

var names: Array[String] = ["", ""]
var score: Array[int] = [0, 0]
var active := -1              ## whose turn it is (-1 = nobody)
var title := ""
var note := ""                ## "Season 2 of 4"; drawn only when there are no season marks
var season := -1              ## colours the title (-1 = plain ink)
var seasons := 4              ## how many season marks (0 = none)
var turns: Array[int] = []    ## the player of each planting this season
var done := 0                 ## plantings already made this season

var _seen: Array[int] = [-1, -1]     ## the scores last drawn
var _pulse: Array[float] = [0.0, 0.0]  ## 1 as points arrive, falling to 0


func _init() -> void:
	custom_minimum_size = Vector2(0, 72)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_process(false)


func _process(delta: float) -> void:
	for p in 2:
		_pulse[p] = maxf(0.0, _pulse[p] - delta / 0.5)
	if _pulse[0] == 0.0 and _pulse[1] == 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var small := Type.label()
	var serif := Type.serif(600)
	var half := size.x * 0.5
	for p in 2:
		var left := p == 0
		var at := Vector2(EDGE + POT + 4.0 if left else size.x - EDGE - POT - 4.0, 41.0)
		if p == active:
			Shine.glow(self, at, POT * 2.3, Color(Shine.GOLD, 0.42))
			draw_arc(at, POT + 4.5, 0.0, TAU, 48, Color(BoardUi.GOLD_RIM, 0.9), 1.6, true)
		BedArt.draw_contact_shadow(self, at, POT, 0.8)
		PlantArt.draw_pot(self, at, POT, p)
		var inner := EDGE + POT * 2.0 + 16.0
		var width := maxf(40.0, half - 72.0 - inner)
		var x := inner if left else size.x - inner - width
		var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		# Small capitals, made smaller (or left in plain letters) so a long name is never cut.
		var name_text: String = names[p].to_upper()
		var name_size := 10
		while name_size > 8 and small.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > width:
			name_size -= 1
		if small.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > width:
			name_text = names[p]
		draw_string(small, Vector2(x, 22), name_text, align, width, name_size,
			Palette.INK if p == active else Palette.MUTED)
		if _seen[p] >= 0 and score[p] > _seen[p] and not Shine.calm():
			_pulse[p] = 1.0
			set_process(true)
		_seen[p] = score[p]
		var figure := 36 + int(7.0 * _pulse[p])
		if _pulse[p] > 0.0:
			var number := serif.get_string_size(str(score[p]), HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
			var middle := Vector2(x + number * 0.5 if left else x + width - number * 0.5, 46)
			Shine.glow(self, middle, 30.0 + 8.0 * _pulse[p], Color(Shine.GOLD, 0.7 * _pulse[p]))
			Shine.spark(self, middle + Vector2(number * 0.5 + 6.0, -14.0), 14.0 * sin(_pulse[p] * PI), Shine.GOLD)
		draw_string(serif, Vector2(x, 59), str(score[p]), align, width, figure, Palette.INK)
	var ink := Palette.INK if season < 0 else Palette.season_ink(season)
	draw_string(serif, Vector2(half - 80.0, 22), title, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 22, ink)
	var marks := seasons > 0 and not turns.is_empty()
	if marks:
		_draw_seasons(Vector2(half, 37.5))
	elif not note.is_empty():
		draw_string(get_theme_default_font(), Vector2(half - 60.0, 39), note, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Palette.MUTED)
	var x0 := half - TURN_STEP * (turns.size() - 1) * 0.5
	for i in turns.size():
		_draw_turn(Vector2(x0 + TURN_STEP * i, 58.0), turns[i], i)


## The year as four small painted marks joined by a fine line: seasons gone are soft, the season
## now is full and sits on a small cream disc, seasons to come are faint.
func _draw_seasons(centre: Vector2) -> void:
	var x0 := centre.x - MARK_STEP * (seasons - 1) * 0.5
	if seasons > 1:
		draw_line(Vector2(x0, centre.y), Vector2(x0 + MARK_STEP * (seasons - 1), centre.y),
			Color(Palette.RULE, 0.35), 1.0, true)
	for i in seasons:
		var at := Vector2(x0 + MARK_STEP * i, centre.y)
		var kind := i % 4
		var ink := Palette.season_ink(kind)
		if i == season:
			draw_circle(at + Vector2(0.4, 1.0), MARK + 4.0, Color(BoardUi.SHADOW, 0.9), true, -1.0, true)
			draw_circle(at, MARK + 4.0, Palette.CARD, true, -1.0, true)
			draw_arc(at, MARK + 4.0, 0.0, TAU, 32, Color(ink, 0.6), 1.0, true)
			_draw_mark(at, kind, MARK, ink)
		else:
			draw_circle(at, MARK + 1.0, Palette.PAPER, true, -1.0, true)  # breaks the line
			var color := Color(ink, 0.85) if i < season else Color(Palette.RULE, 0.75)
			_draw_mark(at, kind, MARK * 0.88, color)


## One season's mark: a sprout, the sun, a falling leaf, a snowflake.
func _draw_mark(at: Vector2, kind: int, r: float, color: Color) -> void:
	match kind:
		0:  # spring: a sprout with two leaves
			draw_line(at + Vector2(0, r), at + Vector2(0, -r * 0.1), color, maxf(1.0, r * 0.22), true)
			draw_colored_polygon(_leaf(at + Vector2(0, -r * 0.05), Vector2(-1.0, -0.75), r * 1.0, r * 0.45), color)
			draw_colored_polygon(_leaf(at + Vector2(0, -r * 0.05), Vector2(1.0, -0.9), r * 1.05, r * 0.45), color)
		1:  # summer: the sun
			draw_circle(at, r * 0.5, color, true, -1.0, true)
			for k in 8:
				var way := Vector2.from_angle(TAU * k / 8.0)
				draw_line(at + way * r * 0.72, at + way * r * 1.05, color, maxf(1.0, r * 0.2), true)
		2:  # autumn: a leaf, turned as it falls
			var leaf := _leaf(at + Vector2(-r * 0.75, r * 0.75), Vector2(1.0, -1.0), r * 2.1, r * 0.8)
			draw_colored_polygon(leaf, color)
			draw_line(at + Vector2(-r * 0.6, r * 0.6), at + Vector2(r * 0.55, -r * 0.55),
				Color(Palette.CARD, color.a * 0.8), maxf(0.8, r * 0.14), true)
		_:  # winter: a snowflake
			for k in 3:
				var way := Vector2.from_angle(PI * k / 3.0 + PI * 0.5)
				draw_line(at - way * r, at + way * r, color, maxf(1.0, r * 0.2), true)
			draw_circle(at, r * 0.22, color, true, -1.0, true)


## A pointed leaf from `base` along `way`, `length` long and `width` wide.
func _leaf(base: Vector2, way: Vector2, length: float, width: float) -> PackedVector2Array:
	var d := way.normalized()
	var side := Vector2(-d.y, d.x)
	var points := PackedVector2Array()
	for k in 9:
		var t: float = float(k) / 8.0
		points.append(base + d * length * t + side * width * 0.5 * sin(t * PI))
	for k in range(7, 0, -1):
		var t: float = float(k) / 8.0
		points.append(base + d * length * t - side * width * 0.5 * sin(t * PI))
	return points


## A planting still to come or made, drawn as the pot it goes in.
func _draw_turn(at: Vector2, player: int, i: int) -> void:
	var now := i == done
	var radius := 5.4 if now else 4.2
	if now:
		Shine.glow(self, at, radius * 2.6, Color(Shine.GOLD, 0.38))
	if i < done:
		# Made already: a soft ghost of the pot.
		draw_circle(at, radius, Color(Palette.NIGHT if player == 0 else Palette.RULE, 0.22), true, -1.0, true)
		return
	PlantArt.draw_pot(self, at, radius, player)
	if now:
		draw_arc(at, radius + 2.6, 0.0, TAU, 28, Color(BoardUi.GOLD_RIM, 0.95), 1.2, true)
