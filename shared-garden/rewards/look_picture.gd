extends Control
## A picture of one look: a dark and a light pot wearing the trim, or a corner of the garden in
## its frame with its lights.

const Looks := preload("res://rewards/looks.gd")
const Stars := preload("res://rewards/stars.gd")

var id := "plain"
var kind := "pot"
var dim := false   ## still locked


func _init(p_id := "plain", p_kind := "pot", p_dim := false) -> void:
	id = p_id
	kind = p_kind
	dim = p_dim
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(56, 56)
	set_process(not dim and not Shine.calm() and kind == "bed" and Looks.is_lit(id))
	if dim:
		# The look is faded; the lock over it is not.
		self_modulate = Color(1, 1, 1, 0.45)
		var lock := Control.new()
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lock.draw.connect(func(): Icons.draw(lock, "lock", lock.size * 0.5, 12.0))
		add_child(lock)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var was: Array[bool] = Looks.trimmed.duplicate()
	Looks.trimmed.assign([false, false])
	if kind == "pot":
		var radius := side * 0.29
		# The dark pot and the light one, the light one in front.
		var shown := [[size * 0.5 + Vector2(-radius * 0.62, -radius * 0.25), 0],
			[size * 0.5 + Vector2(radius * 0.62, radius * 0.25), 1]]
		for pot in shown:
			PlantArt.draw_pot(self, pot[0], radius, pot[1])
			Looks.draw_trim(self, id, pot[0], radius)
			PlantArt.draw_plant(self, Garden.ROSE, pot[0], radius * 0.66, pot[1])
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
			if i == 0 or i == 3:
				var owner := 0 if i == 0 else 1
				PlantArt.draw_pot(self, cell.get_center(), half * 0.45, owner)
				PlantArt.draw_plant(self, Garden.ROSE if i == 0 else Garden.SUNFLOWER, cell.get_center(),
					half * 0.3, owner)
		if not dim:
			Looks.draw_lights(self, id, bed, mat, Stars.clock() + 1.3, 2.2)
	Looks.trimmed.assign(was)
