extends TestCase
## The drawings come out of Godot's own SVG reader as they do in art/source/preview.py, which
## wrote expected.json, and the theme builds.


func test_every_plant_has_its_two_drawings() -> void:
	for plant in Garden.PLANTS:
		for player in 2:
			check(ArtShapes.SVG.has("%s_%d" % [Garden.NAMES[plant], player]), Garden.NAMES[plant])


func test_shapes_match_the_previews() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/art/expected.json"))
	check_eq(expected.size(), ArtShapes.SVG.size(), "a figure for every shape")
	for shape in ArtShapes.SVG:
		var image := PlantArt.rasterise(shape, 100)
		check_eq(image.get_size(), Vector2i(100, 100), shape + " size")
		var solid := 0
		var sum := Vector3.ZERO
		var low := Vector2i(100, 100)
		var high := Vector2i.ZERO
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				if color.a8 >= 128:
					solid += 1
					sum += Vector3(color.r8, color.g8, color.b8)
					low = low.min(Vector2i(x, y))
					high = high.max(Vector2i(x + 1, y + 1))
		var want: Dictionary = expected.get(shape, {})
		if want.is_empty() or solid == 0:
			check(false, shape + " is empty or unknown")
			continue
		var cover := solid / 10000.0
		check(absf(cover - want["cover"]) < 0.04, "%s covers %.3f, preview %.3f" % [shape, cover, want["cover"]])
		var box := [low.x, low.y, high.x, high.y]
		for i in 4:
			check(absf(box[i] - want["box"][i]) <= 3.0, "%s box %s, preview %s" % [shape, box, want["box"]])
		var mean := sum / solid
		for i in 3:
			check(absf(mean[i] - want["rgb"][i]) <= 10.0, "%s colour %s, preview %s" % [shape, mean, want["rgb"]])


func test_theme_and_pieces_draw() -> void:
	var theme := UiTheme.build()
	check(theme.default_font != null, "the sans font loads")
	check(theme.get_font("font", "Title") != null, "the serif font loads")
	var canvas := Control.new()
	canvas.size = Vector2(390, 844)
	canvas.theme = theme
	canvas.draw.connect(func():
		var rect := Rect2(8, 8, 52, 52)
		PlantArt.draw_soil(canvas, rect)
		PlantArt.draw_compost(canvas, rect)
		PlantArt.draw_pond(canvas, rect)
		PlantArt.draw_shade(canvas, rect)
		PlantArt.draw_warning(canvas, rect.get_center(), 9.0)
		for player in 2:
			PlantArt.draw_pot(canvas, rect.get_center(), 22.0, player)
			for plant in Garden.PLANTS:
				PlantArt.draw_plant(canvas, plant, rect.get_center(), 15.0, player))
	add_child(canvas)
	canvas.add_child(PaperBackground.new())
	await get_tree().process_frame
	await get_tree().process_frame
	check(PlantArt.plant_texture(Garden.ROSE) != null, "a plant texture")
	canvas.queue_free()
