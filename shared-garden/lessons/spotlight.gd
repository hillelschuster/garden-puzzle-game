extends Control
## The light that says "tap here": a slow gold glow around one plot of a BoardView or around a
## button, and a soft wash over the plots a hive can reach. Added as a child of what it lights.
## It stays still when reduced motion is on.

const GOLD := Palette.SUN
const PERIOD := 1.4

var view: BoardView          ## set when lighting plots; null = light the whole parent
var target := -1             ## the plot to tap (-1 = none)
var reach := PackedInt32Array()  ## plots washed with light
var on := false              ## for a button: lit or not
var _time := 0.0


func _init(p_view: BoardView = null) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func light_plot(cell: int, near := PackedInt32Array()) -> void:
	target = cell
	reach = near
	_wake()


func light(value: bool) -> void:
	on = value
	_wake()


func _wake() -> void:
	var moving := not bool(Save.get_value("settings", "reduced_motion", false))
	set_process(moving and (target >= 0 or on))
	queue_redraw()


func _ready() -> void:
	_wake()


func _process(delta: float) -> void:
	_time = fmod(_time + delta, PERIOD)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 - 0.5 * cos(_time / PERIOD * TAU)
	if view != null:
		for c in reach:
			var r := view.cell_rect(c)
			draw_rect(r, Color(GOLD, 0.22))
			draw_rect(r.grow(-1.0), Color(GOLD, 0.65), false, 1.0)
		if target >= 0:
			var plot := view.cell_rect(target)
			draw_rect(plot, Color(GOLD, 0.22 + 0.22 * pulse))
			_glow(plot, pulse)
	elif on:
		_glow(Rect2(Vector2.ZERO, size), pulse)


## A bright edge with light spilling outwards.
func _glow(r: Rect2, pulse: float) -> void:
	for i in 5:
		draw_rect(r.grow(2.0 + i * (1.5 + pulse)), Color(GOLD, 0.5 - 0.09 * i), false, 2.0)
	draw_rect(r.grow(1.0), GOLD, false, 3.0)
	draw_rect(r.grow(-1.5), Color(1, 1, 0.92, 0.9), false, 1.0)
