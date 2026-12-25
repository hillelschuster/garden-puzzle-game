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
