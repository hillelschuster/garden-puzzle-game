class_name PaperBackground
extends Control
## The warm paper behind every screen, with a little fibre in it.

const TILE := 256

static var _grain: ImageTexture


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	draw_texture_rect(_tile(), Rect2(Vector2.ZERO, size), true)
	# Afternoon light on the page from the upper left, and the edges a touch darker.
	var reach := maxf(size.x, size.y)
	BedArt.draw_glow(self, Vector2(size.x * 0.15, size.y * 0.04), reach * 0.75, Color(1.0, 0.97, 0.86, 0.55))
	var edge := Color(0.42, 0.30, 0.16, 0.0)
	var deep := Color(0.42, 0.30, 0.16, 0.07)
	var band := minf(size.x, size.y) * 0.22
	for side in 4:
		var a := Vector2.ZERO
		var b := Vector2(size.x, 0)
		var inward := Vector2(0, band)
		match side:
			1:
				a = Vector2(0, size.y); b = Vector2(size.x, size.y); inward = Vector2(0, -band)
			2:
				a = Vector2.ZERO; b = Vector2(0, size.y); inward = Vector2(band, 0)
			3:
				a = Vector2(size.x, 0); b = size; inward = Vector2(-band, 0)
		draw_polygon(PackedVector2Array([a, b, b + inward, a + inward]),
			PackedColorArray([deep, deep, edge, edge]))


static func _tile() -> ImageTexture:
	if _grain == null:
		var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 110:
			var color := Color8(122, 98, 60, rng.randi_range(14, 40))
			image.set_pixel(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1), color)
		_grain = ImageTexture.create_from_image(image)
	return _grain
