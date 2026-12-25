class_name Icons
## The painted icons (art/source/make_art.py, ICONS): same hand as the plants. Use `sized` for a
## control's `icon`, `draw` from a _draw().

const SHARPNESS := 3  ## pixels per unit, for phones

static var _sized: Dictionary = {}


## An icon that lays out `units` square and stays sharp. `on_dark` for a filled, dark button.
static func sized(name: String, units: int, on_dark := false) -> Texture2D:
	var key := "%s_%d@%d" % [name, 0 if on_dark else 1, units]
	if not _sized.has(key):
		var image := PlantArt.rasterise("icon_%s_%d" % [name, 0 if on_dark else 1], units * SHARPNESS)
		image.fix_alpha_edges()
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(Vector2i(units, units))
		_sized[key] = texture
	return _sized[key]


static func draw(ci: CanvasItem, name: String, center: Vector2, radius: float, on_dark := false,
		tint := Color.WHITE) -> void:
	var side := radius * 2.0
	var scale := 1.0
	if ci.is_inside_tree():
		scale = ci.get_screen_transform().get_scale().abs().x
	var pixels := clampi(ceili(side * scale / 16.0) * 16, 32, PlantArt.MAX_SIZE)
	ci.draw_texture_rect(PlantArt.texture("icon_%s_%d" % [name, 0 if on_dark else 1], pixels),
		Rect2(center - Vector2(radius, radius), Vector2(side, side)), false, tint)


## Puts an icon beside a button's words.
static func on_button(button: Button, name: String, units: int = 22, on_dark := false) -> void:
	button.icon = sized(name, units, on_dark)
	button.add_theme_constant_override("h_separation", 8)
