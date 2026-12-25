class_name BoardView
extends Control
## The bed on screen. Also used by replay, lessons and the daily puzzle, so keep the public
## functions and the signal. Board block owns how it looks.

signal cell_tapped(cell: int)

const Rewards := preload("res://rewards/rewards.gd")
const Looks := preload("res://rewards/looks.gd")
const BedLights := preload("res://rewards/bed_lights.gd")

const COMPOST_DOT := Color8(128, 96, 62)
const BED_EDGE := Color8(198, 180, 140)  ## the soil seen between the plots
const FRAME := 7.0                       ## the mat and rule around the bed
const POT := 0.465                       ## pot radius, in plot sides
const PLANT := 0.31                      ## plant radius, in plot sides
const DROP := 0.36                       ## seconds a planting takes to land

var _state: GardenState
var _warnings := PackedInt32Array()
var _highlight := PackedInt32Array()
var _spreads: Array[Dictionary] = []
var _preview := -1
var _dropping := -1          ## plot whose pot is still landing (-1 = none)
var _drop := 1.0             ## 0 = just let go, 1 = at rest
var _ghost := Control.new()  ## the seed not yet confirmed, drawn see-through
var _lights := BedLights.new()  ## the moving light of an unlocked garden look
var _marks := Control.new()  ## warnings and outlines, above the pieces


func _init() -> void:
	for layer in [_ghost, _marks]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
	add_child(_lights)
	move_child(_lights, _marks.get_index())  # warnings stay on top of the light
	_ghost.self_modulate = Color(1, 1, 1, 0.65)
	_ghost.draw.connect(_draw_ghost)
	_marks.draw.connect(_draw_marks)
	resized.connect(_redraw)
	set_process(false)


func show_state(state: GardenState) -> void:
	_state = state
	_redraw()


## Cells that would wither if the season ended now.
func set_warnings(cells: PackedInt32Array) -> void:
	_warnings = cells
	_redraw()


## Cells to draw attention to (selection, lesson hints, the last planting).
func set_highlight(cells: PackedInt32Array) -> void:
	_highlight = cells
	_redraw()


## The mint that would spread, as in SeasonReport.spreads ({from, to, player}).
func set_spreads(spreads: Array[Dictionary]) -> void:
	_spreads = spreads
	_redraw()


## The cell whose plant is still only a choice (-1 = none). The state shown must hold the plant.
func set_preview(cell: int) -> void:
	_preview = cell
	_redraw()


## The pot at this plot is set down: it falls the last bit, lands and shakes some soil loose.
func drop(cell: int) -> void:
	if cell < 0 or bool(Save.get_value("settings", "reduced_motion", false)):
		return
	_dropping = cell
	_drop = 0.0
	set_process(true)
	_redraw()


func _process(delta: float) -> void:
	var was := _drop
	_drop += minf(delta, 1.0 / 30.0) / DROP
	# The moment a planted pot (not one still being chosen) meets the soil.
	if was < 0.55 and _drop >= 0.55 and _dropping >= 0 and _dropping != _preview and _state != null:
		var plot := cell_rect(_dropping)
		Shine.burst(self, plot.get_center(), plot.size.x * 0.62)
	if _drop >= 1.0:
		_drop = 1.0
		_dropping = -1
		set_process(false)
	_redraw()


func warnings() -> PackedInt32Array:
	return _warnings


## Where a cell is, in this control's own coordinates.
func cell_rect(cell: int) -> Rect2:
	var n := _state.config.size if _state != null else 7
	var side := maxf(0.0, minf(size.x, size.y) - FRAME * 2.0)
	var gap := maxf(2.0, side * 0.008)
	var w := (side - gap * (n - 1)) / n
	var origin := (size - Vector2(side, side)) * 0.5
	@warning_ignore("integer_division")
	var at := Vector2(cell % n, cell / n)
	return Rect2(origin + at * (w + gap), Vector2(w, w))


## The whole bed of plots, without its frame.
func bed_rect() -> Rect2:
	var n := _state.config.cell_count() if _state != null else 49
	return cell_rect(0).merge(cell_rect(n - 1))


func _redraw() -> void:
	queue_redraw()
	_ghost.queue_redraw()
	_marks.queue_redraw()


## The frame carries the ink of the season the bed is in.
func _draw_frame() -> void:
	var bed := bed_rect()
	var look := Rewards.worn("bed")
	_lights.set_bed(bed, FRAME, look)
	if look == "field":
		var ink := Palette.season_ink(mini(_state.season, _state.config.seasons - 1))
		draw_rect(bed.grow(FRAME), Palette.CARD)
		draw_rect(bed.grow(FRAME - 0.5), ink, false, 1.0)
	else:
		Looks.draw_frame(self, look, bed, FRAME)
	draw_rect(bed.grow(2.0), BED_EDGE)


func _draw() -> void:
	if _state == null:
		return
	_draw_frame()
	var shade := _state.shaded_cells()
	for c in _state.config.cell_count():
		var r := cell_rect(c)
		var k := _state.kind[c]
		if k == Garden.POND:
			PlantArt.draw_pond(self, r)
			continue
		if k == Garden.EMPTY and _state.compost[c] == 1:
			PlantArt.draw_compost(self, r)
		else:
			PlantArt.draw_soil(self, r)
		if shade[c] == 1:
			PlantArt.draw_shade(self, r, 0.8)
		if k != Garden.EMPTY and c != _preview:
			_draw_piece(self, c, r)


func _draw_piece(ci: CanvasItem, cell: int, r: Rect2) -> void:
	var scale := 1.0
	if cell == _dropping:
		# Falls, presses a little into the soil, settles.
		if _drop < 0.55:
			scale = lerpf(1.45, 0.92, pow(_drop / 0.55, 2.0))
		else:
			scale = lerpf(0.92, 1.0, sin((_drop - 0.55) / 0.45 * PI * 0.5))
	ci.draw_set_transform(r.get_center(), 0.0, Vector2(scale, scale))
	PlantArt.draw_pot(ci, Vector2.ZERO, r.size.x * POT, _state.owner[cell])
	PlantArt.draw_plant(ci, _state.kind[cell], Vector2.ZERO, r.size.x * PLANT, _state.owner[cell])
	ci.draw_set_transform(Vector2.ZERO)


func _draw_ghost() -> void:
	if _state == null or _preview < 0 or _state.owner[_preview] < 0:
		return
	_draw_piece(_ghost, _preview, cell_rect(_preview))


func _draw_marks() -> void:
	if _state == null:
		return
	for spread in _spreads:
		_draw_creep(cell_rect(spread["from"]), cell_rect(spread["to"]))
	for c in _state.config.cell_count():
		# A seed on compost skips its next check: a small soil badge says so.
		if _state.exempt[c] == 1 and _state.owner[c] >= 0:
			var r := cell_rect(c)
			var at := r.position + r.size * Vector2(0.18, 0.18)
			_marks.draw_circle(at, r.size.x * 0.14, Palette.COMPOST)
			_marks.draw_circle(at, r.size.x * 0.07, COMPOST_DOT)
	for c in _highlight:
		_draw_corners(cell_rect(c), Palette.INK, 2.0)
	if _preview >= 0:
		_draw_corners(cell_rect(_preview).grow(1.0), Palette.TERRA, 3.0)
	for c in _warnings:
		var r := cell_rect(c)
		PlantArt.draw_warning(_marks, r.position + r.size * Vector2(0.82, 0.18), r.size.x * 0.17)
	_draw_landing()


## Printer's corner marks around a plot.
func _draw_corners(r: Rect2, ink: Color, width: float) -> void:
	var arm := r.size.x * 0.28
	var box := r.grow(-width * 0.5)
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at: Vector2 = box.position + box.size * corner
		var into := Vector2(1.0 - corner.x * 2.0, 1.0 - corner.y * 2.0)
		_marks.draw_polyline(PackedVector2Array([at + Vector2(arm * into.x, 0), at,
			at + Vector2(0, arm * into.y)]), ink, width)


## Where mint will creep: an arrow from the mint into the plot it takes.
func _draw_creep(from: Rect2, to: Rect2) -> void:
	var w := to.size.x
	var a := from.get_center()
	var b := to.get_center()
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var tip := a.lerp(b, 0.82)
	var head := PackedVector2Array([tip + along * w * 0.14, tip + side * w * 0.12, tip - side * w * 0.12])
	_marks.draw_line(a.lerp(b, 0.38), tip, Palette.CARD, maxf(4.0, w * 0.13), true)
	_marks.draw_line(a.lerp(b, 0.38), tip, Palette.GREEN, maxf(2.0, w * 0.06), true)
	_marks.draw_colored_polygon(head, Palette.GREEN)
	_marks.draw_polyline(PackedVector2Array([head[1], head[0], head[2]]), Palette.CARD, 1.0, true)


## The soil a landing pot throws up: a ring and a few crumbs, gone when it has settled.
func _draw_landing() -> void:
	if _dropping < 0 or _drop < 0.5:
		return
	var r := cell_rect(_dropping)
	var t := (_drop - 0.5) / 0.5
	var at := r.get_center()
	_marks.draw_arc(at, r.size.x * (0.46 + 0.3 * t), 0.0, TAU, 40,
		Color(COMPOST_DOT, 0.5 * (1.0 - t)), 1.5, true)
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0 + 0.4 + (0.25 if i % 2 == 0 else 0.0))
		_marks.draw_circle(at + way * r.size.x * (0.48 + (0.32 if i % 2 == 0 else 0.22) * t),
			r.size.x * (0.045 if i % 3 == 0 else 0.03) * (1.0 - t), COMPOST_DOT)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _state == null or click == null:
		return
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		for c in _state.config.cell_count():
			if cell_rect(c).has_point(click.position):
				cell_tapped.emit(c)
				return
