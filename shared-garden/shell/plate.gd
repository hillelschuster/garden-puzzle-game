extends Control
## The title page's plate: the six kinds of the garden as specimens, each growing in a round of
## worked soil, with its name and what it does. A painted card in afternoon light, inside a
## gilded double rule.

const Ui := preload("res://shell/ui.gd")

const COLUMNS := 3
const ROW := 96.0
const PAD := 12.0
const SOIL := 28.0   ## the round of soil each plant grows in; it fades out at its edge
const PLANT := 22.0
const STEPS := 36


func _init() -> void:
	custom_minimum_size = Vector2(300, ROW * 2 + PAD * 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	Ui.draw_card(self, Rect2(Vector2.ZERO, size))
	# The afternoon light falling on the plate from the upper left.
	BedArt.draw_glow(self, Vector2(size.x * 0.12, size.y * 0.05), size.x * 0.75, Color(1.0, 0.95, 0.80, 0.22))
	_frame(Rect2(Vector2(6, 6), size - Vector2(12, 12)))
	var width := (size.x - PAD * 2) / COLUMNS
	var name_font := Type.serif(600)
	var role_font := Type.italic()
	for i in Garden.PLANTS.size():
		var plant: int = Garden.PLANTS[i]
		@warning_ignore("integer_division")
		var at := Vector2(PAD + width * (i % COLUMNS), PAD + ROW * (i / COLUMNS))
		var centre := at + Vector2(width * 0.5, 34)
		_soil(centre, i)
		BedArt.draw_contact_shadow(self, centre, PLANT * 0.9, 0.45)
		PlantArt.draw_plant(self, plant, centre, PLANT, 1)
		draw_string(name_font, at + Vector2(0, 77), BoardText.plant_name(plant),
			HORIZONTAL_ALIGNMENT_CENTER, width, 17, Palette.INK)
		draw_string(role_font, at + Vector2(0, 92), Strings.t("shell.role_" + Garden.NAMES[plant]),
			HORIZONTAL_ALIGNMENT_CENTER, width, 14, Palette.MUTED)
	# Hairlines between the specimens that fade at their ends, as on a printed plate.
	for column in range(1, COLUMNS):
		var x := roundf(PAD + width * column) + 0.5
		_hairline(Vector2(x, PAD + 8), Vector2(x, size.y - PAD - 8))
	var y := roundf(PAD + ROW) + 0.5
	_hairline(Vector2(PAD + 10, y), Vector2(size.x - PAD - 10, y))


## A double rule: a gilded line and a fine one inside it.
func _frame(rect: Rect2) -> void:
	var outer := Ui.rounded(rect, 9.0)
	outer.append(outer[0])
	draw_polyline(outer, Color(Ui.GOLD_EDGE, 0.75), 1.0, true)
	var inner := Ui.rounded(rect.grow(-3.0), 7.0)
	inner.append(inner[0])
	draw_polyline(inner, Color(Palette.LINE, 0.9), 1.0, true)


## A round of worked soil, solid most of the way out, whose edge fades into the paper.
func _soil(centre: Vector2, index: int) -> void:
	var soil := BedArt.texture(BedArt.soil_of(index * 5 + 2), _pixels(SOIL * 2.0))
	var solid := Color(1, 1, 1, 0.85)
	var clear := Color(1, 1, 1, 0.0)
	var middle := PackedVector2Array()
	var middle_uv := PackedVector2Array()
	for i in STEPS:
		var way := Vector2.from_angle(TAU * i / STEPS)
		middle.append(centre + way * SOIL * 0.72)
		middle_uv.append(Vector2(0.5, 0.5) + way * 0.36 * 0.72)
	draw_colored_polygon(middle, solid, middle_uv, soil)
	for i in STEPS:
		var a := Vector2.from_angle(TAU * i / STEPS)
		var b := Vector2.from_angle(TAU * (i + 1) / STEPS)
		draw_polygon(PackedVector2Array([centre + a * SOIL * 0.72, centre + a * SOIL, centre + b * SOIL, centre + b * SOIL * 0.72]),
			PackedColorArray([solid, clear, clear, solid]),
			PackedVector2Array([Vector2(0.5, 0.5) + a * 0.26, Vector2(0.5, 0.5) + a * 0.36,
				Vector2(0.5, 0.5) + b * 0.36, Vector2(0.5, 0.5) + b * 0.26]), soil)


func _hairline(from: Vector2, to: Vector2) -> void:
	var clear := Color(Palette.LINE, 0.0)
	draw_polyline_colors(PackedVector2Array([from, (from + to) * 0.5, to]),
		PackedColorArray([clear, Palette.LINE, clear]), 1.0, true)


func _pixels(side: float) -> int:
	var scale := 1.0
	if is_inside_tree():
		scale = get_screen_transform().get_scale().abs().x
	return ceili(side * scale * 1.4)
