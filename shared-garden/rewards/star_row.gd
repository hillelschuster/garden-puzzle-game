extends Control
## Three small stars: the goals against one neighbour.

const Stars := preload("res://rewards/stars.gd")

var earned: Array = [false, false, false]
var radius := 8.0


func _init(p_earned: Array = [false, false, false], p_radius := 8.0) -> void:
	earned = p_earned
	radius = p_radius
	custom_minimum_size = Vector2(radius * 7.4, radius * 2.4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	for i in 3:
		var at := Vector2(size.x * 0.5 + (i - 1) * radius * 2.4, size.y * 0.5 + radius * 0.08)
		Stars.star(self, at, radius, earned[i])
