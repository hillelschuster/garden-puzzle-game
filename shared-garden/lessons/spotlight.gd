extends Control
## The light that says "tap here". Over a BoardView: the rest of the bed sinks into a gentle
## shade while the plot to tap breathes with warm light, and the plots a hive reaches are washed
## gold. Around a button: a soft breathing halo of gold, drawn behind the button.
## Added as a child of what it lights. With reduced motion the light stays still.

const GOLD := Color(1.0, 0.80, 0.30)
const CREAM := Color(1.0, 0.96, 0.84)
const DIM := Color(0.13, 0.08, 0.04)   ## the warm dark laid over the rest of the bed
const DIM_ALPHA := 0.30
const PERIOD := 1.8                    ## one slow breath, in seconds
const FADE := 0.25                     ## the shade comes and goes in this long

var view: BoardView          ## set when lighting plots; null = light the parent button
var side := 7                ## plots along one side of the bed
var target := -1             ## the plot to tap (-1 = none)
var reach := PackedInt32Array()  ## plots washed with light
var on := false              ## for a button: lit or not
var _time := 0.0
var _dim := 0.0              ## 0 = the bed in full light, 1 = all but the target shaded


func _init(p_view: BoardView = null) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_behind_parent = view == null  # a button's halo spills out from behind it


func light_plot(cell: int, near := PackedInt32Array()) -> void:
	target = cell
	reach = near
	if _calm():
		_dim = 1.0 if target >= 0 else 0.0
	_wake()


func light(value: bool) -> void:
	on = value
	_wake()


## How far the rest of the bed is shaded, 0 to 1.
func dim() -> float:
	return _dim


func _calm() -> bool:
	return bool(Save.get_value("settings", "reduced_motion", false))


func _wake() -> void:
	var fading := absf(_dim - (1.0 if target >= 0 else 0.0)) > 0.001
	set_process(not _calm() and (target >= 0 or on or fading))
	queue_redraw()


func _ready() -> void:
	_wake()


func _process(delta: float) -> void:
	_time = fmod(_time + delta, PERIOD)
	var want := 1.0 if target >= 0 else 0.0
	_dim = move_toward(_dim, want, delta / FADE)
	if target < 0 and not on and _dim == 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var breath := 0.5 - 0.5 * cos(_time / PERIOD * TAU)
	if _calm():
		breath = 0.6
	if view != null:
		_draw_bed(breath)
	elif on:
		_draw_halo(Rect2(Vector2.ZERO, size), breath)


func _draw_bed(breath: float) -> void:
	var lit := PackedInt32Array(reach)
	if target >= 0:
		lit.append(target)
	if _dim > 0.0:
		_draw_shade(lit)
	for c in reach:
		var r := view.cell_rect(c)
		_round(r, Color(GOLD, 0.13), true, 0.0)
		_round(r.grow(-1.0), Color(GOLD, 0.42), false, maxf(1.0, r.size.x * 0.025))
	if target >= 0:
		_draw_target(view.cell_rect(target), breath)


## A warm dark over every part of the soil but the lit plots. The bed is cut into tiles that meet
## halfway across the soil between plots, so the shade lies even, with no seams.
func _draw_shade(lit: PackedInt32Array) -> void:
	var n := side
	var soil := view.soil_rect()
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	xs.append(soil.position.x)
	ys.append(soil.position.y)
	for i in range(1, n):
		var before := view.cell_rect(i - 1)
		var after := view.cell_rect(i)
		xs.append((before.end.x + after.position.x) * 0.5)
		var above := view.cell_rect((i - 1) * n)
		var below := view.cell_rect(i * n)
		ys.append((above.end.y + below.position.y) * 0.5)
	xs.append(soil.end.x)
	ys.append(soil.end.y)
	var ink := Color(DIM, DIM_ALPHA * _ease(_dim))
	for row in n:
		for col in n:
			if not lit.has(row * n + col):
				draw_rect(Rect2(xs[col], ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row]), ink)


## The plot to tap: warm light pooled in the soil, a soft halo round it and a bright rim.
func _draw_target(plot: Rect2, breath: float) -> void:
	var c := plot.get_center()
	var w := plot.size.x
	var shown := maxf(_ease(_dim), 0.35)
	# Light spilling onto the soil round the plot, and pooled warm in it.
	BedArt.draw_glow(self, c, w * (1.30 + 0.15 * breath), Color(GOLD, (0.42 + 0.20 * breath) * shown))
	_round(plot, Color(GOLD, (0.20 + 0.10 * breath) * shown), true, 0.0)
	BedArt.draw_glow(self, c + Vector2(-w * 0.10, -w * 0.12), w * 0.62,
		Color(CREAM, (0.50 + 0.15 * breath) * shown))
	var rim := maxf(2.0, w * 0.06)
	_round(plot.grow(rim * (1.5 + 0.6 * breath)), Color(GOLD, 0.26 + 0.14 * breath), false, rim * 2.4)
	_round(plot.grow(rim * 0.3), Color(1.0, 0.84, 0.36), false, rim)
	_round(plot.grow(-rim * 0.5), Color(CREAM, 0.60 + 0.25 * breath), false, maxf(1.0, rim * 0.45))
	# A small spark on the upper right corner, catching the light.
	var corner := plot.position + Vector2(plot.size.x - w * 0.06, w * 0.06)
	Shine.spark(self, corner, w * (0.30 + 0.14 * breath), Color(1, 1, 1, 0.9))


## Behind a button: a rim of gold and light spilling softly round it.
func _draw_halo(r: Rect2, breath: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(GOLD, 0.95)
	box.set_corner_radius_all(UiTheme.CORNER + 3)
	box.corner_detail = 8
	box.anti_aliasing = true
	box.shadow_color = Color(GOLD, 0.30 + 0.22 * breath)
	box.shadow_size = int(6.0 + 7.0 * breath)
	draw_style_box(box, r.grow(2.0 + 1.0 * breath))


func _round(r: Rect2, ink: Color, fill: bool, width: float) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = fill
	box.bg_color = ink
	box.set_corner_radius_all(int(r.size.x * 0.16))
	box.corner_detail = 6
	box.anti_aliasing = true
	if not fill:
		box.border_color = ink
		box.set_border_width_all(maxi(1, int(round(width))))
	draw_style_box(box, r)


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
