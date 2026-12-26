class_name BoardView
extends Control
## The bed on screen. Also used by replay, lessons and the daily puzzle, so keep the public
## functions and the signal. Board block owns how it looks.

signal cell_tapped(cell: int)

const Rewards := preload("res://rewards/rewards.gd")
const Looks := preload("res://rewards/looks.gd")
const BedLights := preload("res://rewards/bed_lights.gd")

const COMPOST_DOT := Color8(128, 96, 62)
const FRAME := 7.0                       ## room round the plots, for overlays drawn over the bed
const RAIL := 0.036                      ## the wooden rail, as a share of the bed's side
const PAD := 0.012                       ## soil between the rail and the plots, share of the inside
const GAP := 0.013                       ## soil between plots, share of the inside
const POT := 0.41                        ## pot radius, in plot sides
const PLANT := 0.275                     ## plant radius, in plot sides
const GOLD_LIGHT := Color(1.0, 0.86, 0.45)
const WARN_RING := Color8(255, 196, 52)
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
	var inner := soil_rect()
	var pad := inner.size.x * PAD
	var gap := maxf(2.0, inner.size.x * GAP)
	var w := (inner.size.x - pad * 2.0 - gap * (n - 1)) / n
	@warning_ignore("integer_division")
	var at := Vector2(cell % n, cell / n)
	return Rect2(inner.position + Vector2(pad, pad) + at * (w + gap), Vector2(w, w))


## The soil inside the wooden rail.
func soil_rect() -> Rect2:
	var side := maxf(0.0, minf(size.x, size.y))
	var rail := side * RAIL
	var origin := (size - Vector2(side, side)) * 0.5
	return Rect2(origin, Vector2(side, side)).grow(-rail)


## The whole bed of plots, without its frame.
func bed_rect() -> Rect2:
	var n := _state.config.cell_count() if _state != null else 49
	return cell_rect(0).merge(cell_rect(n - 1))


func _redraw() -> void:
	queue_redraw()
	_ghost.queue_redraw()
	_marks.queue_redraw()


## The wooden bed, its soil and the shadow it throws. An unlocked garden look dresses the rail.
func _draw_frame() -> void:
	var bed := bed_rect()
	var inner := soil_rect()
	var mat := bed.position.x - inner.position.x + BedArt.rail_width(inner.size.x)
	var look := Rewards.worn("bed")
	_lights.set_bed(bed, mat, look)
	BedArt.draw_bed(self, inner)
	if look != "field":
		Looks.draw_frame(self, look, bed, mat)


func _draw() -> void:
	if _state == null:
		return
	_draw_frame()
	var count := _state.config.cell_count()
	for c in count:
		BedArt.draw_plot_shadow(self, cell_rect(c))
	var shade := _state.shaded_cells()
	for c in count:
		var r := cell_rect(c)
		var k := _state.kind[c]
		if k == Garden.POND:
			PlantArt.draw_pond(self, r)
			continue
		if k == Garden.EMPTY and _state.compost[c] == 1:
			PlantArt.draw_compost(self, r, c)
		else:
			PlantArt.draw_soil(self, r, c)
		if shade[c] == 1:
			PlantArt.draw_shade(self, r)
	BedArt.draw_season_light(self, soil_rect(), mini(_state.season, _state.config.seasons - 1))
	for c in count:
		if _state.kind[c] != Garden.EMPTY and _state.kind[c] != Garden.POND and c != _preview:
			_draw_piece(self, c, cell_rect(c))


func _draw_piece(ci: CanvasItem, cell: int, r: Rect2) -> void:
	var scale := 1.0
	if cell == _dropping:
		# Falls, presses a little into the soil, settles.
		if _drop < 0.55:
			scale = lerpf(1.45, 0.92, pow(_drop / 0.55, 2.0))
		else:
			scale = lerpf(0.92, 1.0, sin((_drop - 0.55) / 0.45 * PI * 0.5))
	if scale <= 1.0:
		BedArt.draw_contact_shadow(ci, r.get_center(), r.size.x * POT)
	else:  # still in the air: the shadow is fainter and further off
		BedArt.draw_contact_shadow(ci, r.get_center() + Vector2(1, 2) * (scale - 1.0) * r.size.x * 0.3,
			r.size.x * POT, clampf(1.6 - scale, 0.2, 1.0))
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
		_draw_outline(cell_rect(c), Palette.CARD, 0.75)
	if _preview >= 0:
		_draw_outline(cell_rect(_preview), GOLD_LIGHT, 1.0)
	for c in _warnings:
		var r := cell_rect(c)
		if _state.kind[c] != Garden.EMPTY:
			_marks.draw_arc(r.get_center(), r.size.x * (POT + 0.02), 0.0, TAU, 48, Color(WARN_RING, 0.9),
				maxf(1.5, r.size.x * 0.035), true)
		var at := r.position + r.size * Vector2(0.84, 0.16)
		BedArt.draw_glow(_marks, at, r.size.x * 0.36, Color(1.0, 0.78, 0.2, 0.55))
		PlantArt.draw_warning(_marks, at, r.size.x * 0.16)
	_draw_landing()


## A soft line of light round a plot: the plot being chosen, or one a lesson points to.
func _draw_outline(r: Rect2, light: Color, strength: float) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_corner_radius_all(int(r.size.x * 0.14))
	box.corner_detail = 6
	box.anti_aliasing = true
	var w := maxf(2.0, r.size.x * 0.05)
	box.set_border_width_all(int(w * 2.4))
	box.border_color = Color(light, 0.28 * strength)
	_marks.draw_style_box(box, r.grow(w * 1.2))
	box.set_border_width_all(int(maxf(2.0, w)))
	box.border_color = Color(light, 0.95 * strength)
	_marks.draw_style_box(box, r.grow(w * 0.2))


## Where mint will creep: a mint runner reaching from the mint toward the plot it takes, with two
## small leaves and a leaf for a tip, so the way it goes is plain at a glance.
func _draw_creep(from: Rect2, to: Rect2) -> void:
	var w := to.size.x
	var a := from.get_center()
	var b := to.get_center()
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var start := a.lerp(b, 0.36)
	var tip := a.lerp(b, 0.80)
	var points := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		points.append(start.lerp(tip, t) + side * sin(t * PI) * w * 0.07)
	var shadow := PackedVector2Array()
	for point in points:
		shadow.append(point + Vector2(1.0, 1.6))
	_marks.draw_polyline(shadow, Color(0.13, 0.08, 0.03, 0.30), maxf(3.0, w * 0.11), true)
	_marks.draw_polyline(points, Color8(46, 112, 66), maxf(2.5, w * 0.075), true)
	_marks.draw_polyline(points, Color8(150, 205, 132, 200), maxf(1.0, w * 0.025), true)
	for t in [0.35, 0.65]:
		var at: Vector2 = points[int(t * 12)]
		var turn := 1.0 if t < 0.5 else -1.0
		_creep_leaf(at, (along * 0.55 + side * turn).normalized(), w * 0.17, w * 0.09)
	_creep_leaf(tip - along * w * 0.03, along, w * 0.24, w * 0.15)


func _creep_leaf(base: Vector2, way: Vector2, length: float, width: float) -> void:
	var side := way.orthogonal()
	var outline := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		outline.append(base + way * length * t + side * width * 0.5 * sin(t * PI))
	for i in range(7, 0, -1):
		var t := i / 8.0
		outline.append(base + way * length * t - side * width * 0.5 * sin(t * PI))
	var shadow := PackedVector2Array()
	for point in outline:
		shadow.append(point + Vector2(0.8, 1.2))
	_marks.draw_colored_polygon(shadow, Color(0.13, 0.08, 0.03, 0.28))
	_marks.draw_colored_polygon(outline, Color8(68, 140, 84))
	_marks.draw_line(base, base + way * length * 0.85, Color8(170, 220, 150, 210), maxf(1.0, width * 0.14), true)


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
