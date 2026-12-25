extends Control
## A picture of one look: a dark and a light pot wearing the trim, or a corner of the garden in
## its frame with its lights.

const Looks := preload("res://rewards/looks.gd")
const Shine := preload("res://rewards/shine.gd")

var id := "plain"
var kind := "pot"
var dim := false   ## still locked


func _init(p_id := "plain", p_kind := "pot", p_dim := false) -> void:
	id = p_id
	kind = p_kind
	dim = p_dim
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(56, 56)
	set_process(not dim and not Shine.still() and kind == "bed" and Looks.is_lit(id))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	if kind == "pot":
		var radius := side * 0.33
		# The dark pot and the light one, the light one in front.
		var shown := [[size * 0.5 + Vector2(-radius * 0.62, -radius * 0.25), 0],
			[size * 0.5 + Vector2(radius * 0.62, radius * 0.25), 1]]
		var was: Array[bool] = Looks.trimmed.duplicate()
		Looks.trimmed.assign([false, false])
		for pot in shown:
			PlantArt.draw_pot(self, pot[0], radius, pot[1])
			Looks.draw_trim(self, id, pot[0], radius)
			PlantArt.draw_plant(self, Garden.ROSE, pot[0], radius * 0.66, pot[1])
		Looks.trimmed.assign(was)
	else:
		var mat := side * 0.1
		var square := side - mat * 2.0
		var bed := Rect2((size - Vector2(square, square)) * 0.5, Vector2(square, square))
		if id == "field":
			draw_rect(bed.grow(mat), Palette.CARD)
			draw_rect(bed.grow(mat - 0.5), Palette.season_ink(0), false, 1.0)
		else:
			Looks.draw_frame(self, id, bed, mat)
		var half := square * 0.5
		for i in 4:
			var cell := Rect2(bed.position + Vector2(i % 2, i / 2) * half, Vector2(half, half)).grow(-0.5)
			PlantArt.draw_soil(self, cell)
		if not dim:
			Looks.draw_lights(self, id, bed, mat, Shine.clock() + 1.3)
