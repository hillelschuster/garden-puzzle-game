extends Control
## The title page's plate: the six kinds of the garden as specimens, each with its name and
## what it does, inside a double rule.

const COLUMNS := 3
const ROW := 100.0
const PAD := 10.0


func _init() -> void:
	custom_minimum_size = Vector2(300, ROW * 2 + PAD * 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.CARD)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Palette.RULE, false, 1.0)
	draw_rect(Rect2(Vector2(4.5, 4.5), size - Vector2(9, 9)), Palette.LINE, false, 1.0)
	var width := (size.x - PAD * 2) / COLUMNS
	var name_font := Type.serif(600)
	var role_font := Type.italic()
	for i in Garden.PLANTS.size():
		var plant: int = Garden.PLANTS[i]
		@warning_ignore("integer_division")
		var at := Vector2(PAD + width * (i % COLUMNS), PAD + ROW * (i / COLUMNS))
		PlantArt.draw_plant(self, plant, at + Vector2(width * 0.5, 34), 25.0, 1)
		draw_string(name_font, at + Vector2(0, 77), BoardText.plant_name(plant),
			HORIZONTAL_ALIGNMENT_CENTER, width, 17, Palette.INK)
		draw_string(role_font, at + Vector2(0, 92), Strings.t("shell.role_" + Garden.NAMES[plant]),
			HORIZONTAL_ALIGNMENT_CENTER, width, 14, Palette.MUTED)
	# Hairlines between the specimens, as on a printed plate.
	for column in range(1, COLUMNS):
		var x := roundf(PAD + width * column) + 0.5
		draw_line(Vector2(x, PAD + 6), Vector2(x, size.y - PAD - 6), Palette.LINE, 1.0)
	var y := roundf(PAD + ROW) + 0.5
	draw_line(Vector2(PAD + 6, y), Vector2(size.x - PAD - 6, y), Palette.LINE, 1.0)
