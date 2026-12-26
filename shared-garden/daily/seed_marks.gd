extends Control
## Under the puzzle's name: one mark for each of the day's plantings. A seed still to plant, the
## next one lit softly; a planted seed shows as your dark pot with its plant. Once the day is
## solved all three pots stand in warm light.

const Art := preload("res://daily/daily_art.gd")
const STEP := 31.0
const RADIUS := 11.0

var count := 3
var planted: Array[int] = []    ## the plant of each planting made so far
var active := true              ## a seed is waiting to be planted
var solved := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func show_marks(p_planted: Array[int], p_active: bool, p_solved: bool) -> void:
	planted = p_planted
	active = p_active
	solved = p_solved
	queue_redraw()


## Where the mark of planting `i` sits.
func mark_center(i: int) -> Vector2:
	return Vector2(size.x * 0.5 + STEP * (i - (count - 1) * 0.5), size.y - RADIUS - 3.0)


func _draw() -> void:
	for i in count:
		var at := mark_center(i)
		if i < planted.size():
			if solved:
				BedArt.draw_glow(self, at, RADIUS * 2.4, Color(1.0, 0.80, 0.36, 0.55))
			BedArt.draw_contact_shadow(self, at, RADIUS, 0.8)
			PlantArt.draw_pot(self, at, RADIUS, 0)
			PlantArt.draw_plant(self, planted[i], at, RADIUS * 0.66, 0)
		else:
			if active and i == planted.size():
				BedArt.draw_glow(self, at, RADIUS * 2.2, Color(1.0, 0.84, 0.45, 0.50))
			Art.draw_seed(self, at, RADIUS * 1.9, 1.0 if active else 0.55)
