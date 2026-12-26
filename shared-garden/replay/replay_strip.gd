extends Control
## The year as one thin line: a grain under it for each planting in the gardener's colour, a
## small leaf where a season ends, a cream knob on the moment shown. Tap or drag to jump.

signal picked(step: int)

const Steps := preload("res://replay/replay_steps.gd")
const MARGIN := 12.0

var _steps: Array[Dictionary] = []
var _current := 0
var _dragging := false


func _init() -> void:
	custom_minimum_size = Vector2(0, 34)
	resized.connect(queue_redraw)


func set_steps(steps: Array[Dictionary]) -> void:
	_steps = steps
	_current = 0
	queue_redraw()


func set_current(step: int) -> void:
	_current = step
	queue_redraw()


## Where a step sits, left to right.
func x_of(step: int) -> float:
	return MARGIN + _span() * step / maxf(1.0, _steps.size() - 1.0)


func step_at(x: float) -> int:
	return clampi(roundi((x - MARGIN) / _span() * (_steps.size() - 1)), 0, maxi(0, _steps.size() - 1))


func _span() -> float:
	return maxf(1.0, size.x - MARGIN * 2.0)


func _draw() -> void:
	if _steps.is_empty():
		return
	var y := size.y * 0.5
	var start := Vector2(MARGIN, y)
	var end := Vector2(size.x - MARGIN, y)
	var now := Vector2(x_of(_current), y)
	# A thin groove pressed into the paper, then the part already watched, filled in leaf green.
	draw_line(start + Vector2(0, 1), end + Vector2(0, 1), Color(1, 1, 1, 0.7), 3.0, true)
	draw_line(start, end, Color(Palette.RULE, 0.55), 3.0, true)
	if now.x > start.x:
		draw_line(start, now, Palette.GREEN, 3.0, true)
		draw_line(start + Vector2(0, -0.8), now + Vector2(0, -0.8), Color(1, 1, 1, 0.25), 1.0, true)
	for i in _steps.size():
		var step := _steps[i]
		var at := Vector2(x_of(i), y)
		var seen := i <= _current
		match step["kind"]:
			Steps.PLANT:
				# A grain for each planting, in the colour of whoever planted it.
				var ink: Color = Palette.NIGHT if step["player"] == 0 else Palette.TERRA
				if not seen:
					ink = Color(ink, 0.35)
				draw_circle(at + Vector2(0, 7.5), 1.6, ink, true, -1.0, true)
			Steps.SEASON:
				_draw_season_mark(at, step["season"], seen)
	_draw_knob(now)


## Where a season ends: a small painted leaf standing on the line, in the season's colour.
func _draw_season_mark(at: Vector2, season: int, seen: bool) -> void:
	var ink: Color = Palette.season_ink(season)
	var fade := 1.0 if seen else 0.45
	var tip := at + Vector2(0, -9.0)
	var leaf := PackedVector2Array()
	for k in 9:  # up the right side, then down the left
		var u := k / 8.0
		leaf.append(at.lerp(tip, u) + Vector2(3.4 * sin(PI * pow(u, 0.8)), 0))
	for k in range(7, 0, -1):
		var u := k / 8.0
		leaf.append(at.lerp(tip, u) - Vector2(3.4 * sin(PI * pow(u, 0.8)), 0))
	draw_colored_polygon(leaf, Color(ink, fade))
	draw_line(at + Vector2(0, -1.0), tip + Vector2(0, 2.0), Color(1, 1, 1, 0.45 * fade), 1.0, true)
	draw_circle(at, 2.2, Color(ink, fade), true, -1.0, true)


## The moment shown: a small cream knob lying on the line, lit from the upper left.
func _draw_knob(at: Vector2) -> void:
	BedArt.draw_contact_shadow(self, at, 8.5, 0.8)
	draw_circle(at, 8.0, Palette.CARD, true, -1.0, true)
	draw_circle(at + Vector2(0.8, 0.8), 6.4, Color(Palette.SOIL, 0.8), true, -1.0, true)
	draw_circle(at - Vector2(0.6, 0.6), 6.0, Palette.CARD, true, -1.0, true)
	draw_arc(at, 7.6, 0.0, TAU, 32, Palette.INK, 1.4, true)
	draw_circle(at, 2.6, Palette.GREEN, true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_dragging = click.pressed
		if click.pressed:
			_pick(click.position.x)
	elif motion != null and _dragging:
		_pick(motion.position.x)


func _pick(x: float) -> void:
	if _steps.is_empty():
		return
	var step := step_at(x)
	if step != _current:
		picked.emit(step)
