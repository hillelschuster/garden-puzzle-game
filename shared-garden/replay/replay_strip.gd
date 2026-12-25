extends Control
## The year as one line: a dot for each planting in the gardener's colour, a diamond where a
## season turns, a ring on the moment shown. Tap or drag to jump.

signal picked(step: int)

const Steps := preload("res://replay/replay_steps.gd")
const MARGIN := 12.0

var _steps: Array[Dictionary] = []
var _current := 0
var _dragging := false


func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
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
	draw_line(Vector2(MARGIN, y), Vector2(size.x - MARGIN, y), Palette.LINE, 2.0)
	for i in _steps.size():
		var step := _steps[i]
		var at := Vector2(x_of(i), y)
		var faded := 1.0 if i <= _current else 0.4
		match step["kind"]:
			Steps.PLANT:
				var ink := Palette.NIGHT if step["player"] == 0 else Palette.TERRA
				draw_circle(at, 3.5, Color(ink, faded))
			Steps.SEASON:
				var r := 6.0
				draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0),
					at + Vector2(0, r), at + Vector2(-r, 0)]), Color(Palette.GREEN, faded))
			_:
				draw_circle(at, 3.5, Palette.MUTED)
	draw_arc(Vector2(x_of(_current), y), 9.0, 0.0, TAU, 32, Palette.INK, 2.5, true)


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
