class_name BoardView
extends Control
## The bed on screen. Also used by replay, lessons and the daily puzzle, so keep the public
## functions and the signal. Board block owns how it looks.

signal cell_tapped(cell: int)

const COMPOST_DOT := Color8(128, 96, 62)

var _state: GardenState
var _warnings := PackedInt32Array()
var _highlight := PackedInt32Array()
var _spreads: Array[Dictionary] = []
var _preview := -1
var _ghost := Control.new()  ## the seed not yet confirmed, drawn see-through
var _marks := Control.new()  ## warnings and outlines, above the pieces


func _init() -> void:
	for layer in [_ghost, _marks]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
	_ghost.self_modulate = Color(1, 1, 1, 0.65)
	_ghost.draw.connect(_draw_ghost)
	_marks.draw.connect(_draw_marks)
	resized.connect(_redraw)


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


func warnings() -> PackedInt32Array:
	return _warnings


## Where a cell is, in this control's own coordinates.
func cell_rect(cell: int) -> Rect2:
	var n := _state.config.size if _state != null else 7
	var side := minf(size.x, size.y)
	var gap := side * 0.012
	var w := (side - gap * (n - 1)) / n
	var origin := (size - Vector2(side, side)) * 0.5
	@warning_ignore("integer_division")
	var at := Vector2(cell % n, cell / n)
	return Rect2(origin + at * (w + gap), Vector2(w, w))


func _redraw() -> void:
	queue_redraw()
	_ghost.queue_redraw()
	_marks.queue_redraw()


func _draw() -> void:
	if _state == null:
		return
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
			PlantArt.draw_shade(self, r)
		if k != Garden.EMPTY and c != _preview:
			_draw_piece(self, c, r)


func _draw_piece(ci: CanvasItem, cell: int, r: Rect2) -> void:
	PlantArt.draw_pot(ci, r.get_center(), r.size.x * 0.43, _state.owner[cell])
	PlantArt.draw_plant(ci, _state.kind[cell], r.get_center(), r.size.x * 0.28, _state.owner[cell])


func _draw_ghost() -> void:
	if _state == null or _preview < 0 or _state.owner[_preview] < 0:
		return
	_draw_piece(_ghost, _preview, cell_rect(_preview))


func _draw_marks() -> void:
	if _state == null:
		return
	for spread in _spreads:
		var from: int = spread["from"]
		var to: int = spread["to"]
		var a := cell_rect(from).get_center()
		var b := cell_rect(to).get_center()
		var w := cell_rect(to).size.x
		_marks.draw_line(a.lerp(b, 0.4), a.lerp(b, 0.85), Palette.GREEN, maxf(2.0, w * 0.07))
		_marks.draw_circle(b, w * 0.11, Palette.GREEN)
	for c in _state.config.cell_count():
		# A seed on compost skips its next check: a small soil badge says so.
		if _state.exempt[c] == 1 and _state.owner[c] >= 0:
			var r := cell_rect(c)
			var at := r.position + r.size * Vector2(0.18, 0.18)
			_marks.draw_circle(at, r.size.x * 0.14, Palette.COMPOST)
			_marks.draw_circle(at, r.size.x * 0.07, COMPOST_DOT)
	for c in _highlight:
		_marks.draw_rect(cell_rect(c).grow(-1.0), Palette.INK, false, 2.0)
	if _preview >= 0:
		_marks.draw_rect(cell_rect(_preview).grow(-1.0), Palette.TERRA, false, 3.0)
	for c in _warnings:
		var r := cell_rect(c)
		PlantArt.draw_warning(_marks, r.position + r.size * Vector2(0.82, 0.18), r.size.x * 0.17)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _state == null or click == null:
		return
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		for c in _state.config.cell_count():
			if cell_rect(c).has_point(click.position):
				cell_tapped.emit(c)
				return
