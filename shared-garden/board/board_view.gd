class_name BoardView
extends Control
## The bed on screen. Also used by replay, lessons and the daily puzzle, so keep the public
## functions and the signal. Board block owns how it looks.

signal cell_tapped(cell: int)

var _state: GardenState
var _warnings := PackedInt32Array()
var _highlight := PackedInt32Array()


func show_state(state: GardenState) -> void:
	_state = state
	queue_redraw()


## Cells that would wither if the season ended now.
func set_warnings(cells: PackedInt32Array) -> void:
	_warnings = cells
	queue_redraw()


## Cells to draw attention to (selection, lesson hints, mint preview).
func set_highlight(cells: PackedInt32Array) -> void:
	_highlight = cells
	queue_redraw()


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
		if k != Garden.EMPTY:
			PlantArt.draw_pot(self, r.get_center(), r.size.x * 0.43, _state.owner[c])
			PlantArt.draw_plant(self, k, r.get_center(), r.size.x * 0.28, _state.owner[c])
		if _warnings.has(c):
			PlantArt.draw_warning(self, r.position + r.size * Vector2(0.82, 0.18), r.size.x * 0.17)
		if _highlight.has(c):
			draw_rect(r, Palette.WARNING, false, 3.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _state == null or click == null:
		return
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		for c in _state.config.cell_count():
			if cell_rect(c).has_point(click.position):
				cell_tapped.emit(c)
				return
