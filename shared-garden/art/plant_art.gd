class_name PlantArt
## Draws the pieces of the bed. Every screen that shows a plant goes through these, so call them
## from a CanvasItem's _draw(). The shapes are vectors (shapes.gd), turned into textures at the
## size they reach the screen, so they stay sharp on every phone.

const Looks := preload("res://rewards/looks.gd")

const PLANT_SPAN := 100.0 / 42.0          ## side of a plant's picture, in radii
const POT_SPAN := 2.0 * 50.0 / 47.0 * 0.95
const WARNING_SPAN := 2.08
const SIZE_STEP := 16                     ## textures are made in steps of this many pixels
const MAX_SIZE := 512

static var _textures: Dictionary = {}


## A free plot of worked soil. `cell` picks one of the painted soils, so a bed never looks stamped.
static func draw_soil(ci: CanvasItem, rect: Rect2, cell: int = 0) -> void:
	BedArt.paint(ci, BedArt.soil_of(cell), rect)


## Where a plant withered: dark compost with straw and dry leaves.
static func draw_compost(ci: CanvasItem, rect: Rect2, cell: int = 0) -> void:
	BedArt.paint(ci, BedArt.compost_of(cell), rect)


## The pond: painted water with its lily pad.
static func draw_pond(ci: CanvasItem, rect: Rect2) -> void:
	BedArt.paint(ci, "pond", rect)
	_stamp_rect(ci, "lily", rect)


## Shade: a cool blue wash with brushed blue lines, laid over the soil.
static func draw_shade(ci: CanvasItem, rect: Rect2, strength: float = 1.0) -> void:
	BedArt.paint(ci, "shade", rect, Color(1, 1, 1, strength))


static func draw_pot(ci: CanvasItem, center: Vector2, radius: float, player: int) -> void:
	_stamp(ci, "pot_%d" % clampi(player, 0, 1), center, radius * POT_SPAN)
	Looks.pot_trim(ci, center, radius, player)  # an unlocked trim, on the person's own pots


## The plant alone, without its pot. `player` only picks colours that read on that pot
## (use 1 on paper or a card).
static func draw_plant(ci: CanvasItem, plant: int, center: Vector2, radius: float, player: int = 0) -> void:
	_stamp(ci, _plant_shape(plant, player), center, radius * PLANT_SPAN)


## "This plant would wither if the season ended now."
static func draw_warning(ci: CanvasItem, center: Vector2, radius: float) -> void:
	_stamp(ci, "warning", center, radius * WARNING_SPAN)


## A plant as a texture, for buttons and lists. `size` is in pixels.
static func plant_texture(plant: int, player: int = 1, size: int = 96) -> Texture2D:
	return texture(_plant_shape(plant, player), size)


## A shape of shapes.gd at `size` pixels square, made once.
static func texture(shape: String, size: int) -> Texture2D:
	var key := "%s@%d" % [shape, size]
	if not _textures.has(key):
		var image := rasterise(shape, size)
		image.fix_alpha_edges()
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


static func rasterise(shape: String, size: int) -> Image:
	var image := Image.new()
	var error := image.load_svg_from_string(ArtShapes.SVG[shape], size / 100.0)
	if error != OK:
		push_error("cannot draw " + shape)
		return Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	return image


static func _plant_shape(plant: int, player: int) -> String:
	return "%s_%d" % [Garden.NAMES[plant], clampi(player, 0, 1)]


static func _stamp(ci: CanvasItem, shape: String, center: Vector2, side: float) -> void:
	_stamp_rect(ci, shape, Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)))


static func _stamp_rect(ci: CanvasItem, shape: String, rect: Rect2, tint := Color.WHITE) -> void:
	var scale := 1.0
	if ci.is_inside_tree():
		scale = ci.get_screen_transform().get_scale().abs().x
	var wanted := maxf(rect.size.x, rect.size.y) * scale
	var size := clampi(ceili(wanted / SIZE_STEP) * SIZE_STEP, SIZE_STEP * 2, MAX_SIZE)
	ci.draw_texture_rect(texture(shape, size), rect, false, tint)
