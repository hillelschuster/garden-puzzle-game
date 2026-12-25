class_name BedArt
## The painted surfaces of the garden (art/textures, made by art/source/make_textures.py):
## worked soil, compost, shade, water, the wooden bed and the soft shadows and light.
## Pictures are made smaller once for the size they reach the screen, so they stay calm and sharp.
## The light always falls from the upper left, as on the plants.

const FILES := {
	"soil_0": "res://art/textures/soil_0.png",
	"soil_1": "res://art/textures/soil_1.png",
	"soil_2": "res://art/textures/soil_2.png",
	"soil_3": "res://art/textures/soil_3.png",
	"compost_0": "res://art/textures/compost_0.png",
	"compost_1": "res://art/textures/compost_1.png",
	"shade": "res://art/textures/shade.png",
	"pond": "res://art/textures/pond.png",
	"bed": "res://art/textures/bed.png",
	"plot_shadow": "res://art/textures/plot_shadow.png",
	"contact_shadow": "res://art/textures/contact_shadow.png",
	"glow": "res://art/textures/glow.png",
}

## The wooden bed picture (bed.png, 1024 square): the rail and the shadow it throws.
const BED_PICTURE := 1024.0
const BED_MARGIN := 40.0 / 1024.0  ## room for the shadow, each side, as a share of the picture
const BED_RAIL := 36.0 / 1024.0    ## the rail's width, as a share of the picture
const PLOT_SHADOW_SPAN := 160.0 / 128.0  ## plot_shadow.png is larger than the plot it lies under
const SOILS := 4

## The light of each season over the bed: warm and green in spring, golden in summer, amber in
## autumn, cool and pale in winter. Laid on lightly, it must never change what a plot means.
const SEASON_LIGHT := [Color(1.0, 0.97, 0.80, 0.10), Color(1.0, 0.86, 0.48, 0.13),
	Color(1.0, 0.68, 0.38, 0.12), Color(0.80, 0.88, 1.0, 0.12)]

static var _sized: Dictionary = {}
static var _loaded: Dictionary = {}


## Loaded when first drawn (not preloaded, so scripts parse before the pictures are imported).
static func _source(name: String) -> Texture2D:
	if not _loaded.has(name):
		_loaded[name] = load(FILES[name])
	return _loaded[name]


## A painted surface, made for about `pixels` on screen.
static func texture(name: String, pixels: int) -> Texture2D:
	var size := clampi(nearest_po2(maxi(pixels, 16)), 16, 1024)
	var source: Texture2D = _source(name)
	if size >= source.get_width():
		return source
	var key := "%s@%d" % [name, size]
	if not _sized.has(key):
		var image := source.get_image()
		if image == null or image.is_empty():
			return source
		if image.is_compressed():
			image.decompress()
		var h := int(round(size * float(source.get_height()) / source.get_width()))
		image.resize(size, h, Image.INTERPOLATE_LANCZOS)
		_sized[key] = ImageTexture.create_from_image(image)
	return _sized[key]


## Draws a painted surface into `rect` (from a _draw()), sized for the screen.
static func paint(ci: CanvasItem, name: String, rect: Rect2, tint := Color.WHITE) -> void:
	var scale := 1.0
	if ci.is_inside_tree():
		scale = ci.get_screen_transform().get_scale().abs().x
	var wanted := ceili(maxf(rect.size.x, rect.size.y) * scale * 1.4)
	ci.draw_texture_rect(texture(name, wanted), rect, false, tint)


## Which of the soil pictures a plot uses, so neighbours never look stamped.
static func soil_of(cell: int) -> String:
	@warning_ignore("integer_division")
	return "soil_%d" % ((cell * 7 + cell / 7) % SOILS)


static func compost_of(cell: int) -> String:
	@warning_ignore("integer_division")
	return "compost_%d" % ((cell + cell / 7) % 2)


## The wooden bed around `inner` (the soil inside the rail).
static func draw_bed(ci: CanvasItem, inner: Rect2, tint := Color.WHITE) -> void:
	paint(ci, "bed", bed_picture_rect(inner), tint)


## Where bed.png goes so that its rail closes round `inner`.
static func bed_picture_rect(inner: Rect2) -> Rect2:
	var inside := 1.0 - 2.0 * (BED_MARGIN + BED_RAIL)
	var side := inner.size.x / inside
	var pad := side * (BED_MARGIN + BED_RAIL)
	return Rect2(inner.position - Vector2(pad, pad), Vector2(side, side * inner.size.y / inner.size.x))


## The rail's width for a bed whose soil is `inner_side` across.
static func rail_width(inner_side: float) -> float:
	return inner_side / (1.0 - 2.0 * (BED_MARGIN + BED_RAIL)) * BED_RAIL


## The soft shadow under a raised plot.
static func draw_plot_shadow(ci: CanvasItem, plot: Rect2) -> void:
	var side := plot.size.x * PLOT_SHADOW_SPAN
	var at := plot.get_center() + plot.size * Vector2(0.025, 0.045)
	paint(ci, "plot_shadow", Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)))


## The soft dark a pot leaves on the soil, a little down and to the right.
static func draw_contact_shadow(ci: CanvasItem, center: Vector2, radius: float, strength := 1.0) -> void:
	var side := radius * 2.5
	var at := center + Vector2(radius * 0.06, radius * 0.12)
	paint(ci, "contact_shadow", Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
		Color(1, 1, 1, strength))


## A round soft light (white in the middle), tinted.
static func draw_glow(ci: CanvasItem, center: Vector2, radius: float, tint: Color) -> void:
	paint(ci, "glow", Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), tint)


## The light of the season, washed over the whole bed from the upper left.
static func draw_season_light(ci: CanvasItem, area: Rect2, season: int) -> void:
	var light: Color = SEASON_LIGHT[clampi(season, 0, SEASON_LIGHT.size() - 1)]
	var r := area.size.x * 0.95
	draw_glow(ci, area.position + area.size * Vector2(0.18, 0.12), r, light)
