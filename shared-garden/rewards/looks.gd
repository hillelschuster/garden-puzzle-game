extends RefCounted
## How the unlocked looks are drawn: a trim on the person's own pots, and the garden's bed and
## its lights. Drawing only. The plants, shade and warnings are never covered or recoloured, and
## the dark and light pots stay dark and light.
##
## Every garden look is the same wooden bed made finer (art/bed_art.gd): only the rail and the
## soil between the plots change, and the lights keep to the rail and the gaps.
##   fireflies  dusk: a deep blue-green rail, cool gaps, fireflies drifting over the gaps
##   petals     a pale blossom-painted rail with sprigs of blossom, a few petals drifting on it
##   lanterns   dark walnut with brass lanterns at the corners, warm light pooled round them
##   gilded     oak with a gold leaf inlay along the rail, and a slow light passing along it

const Rewards := preload("res://rewards/rewards.gd")
const Stars := preload("res://rewards/stars.gd")

const GOLD := Color8(240, 184, 54)
const GOLD_DARK := Color8(132, 84, 14)
const GOLD_PALE := Color8(255, 243, 200)
const BLOSSOM := Color8(244, 150, 176)
const BLOSSOM_DEEP := Color8(204, 86, 124)
const BLOSSOM_PALE := Color8(255, 236, 240)
const ICE := Color8(150, 214, 255)
const ICE_DEEP := Color8(76, 118, 176)
const LEAF := Color8(96, 140, 72)
const FIREFLY := Color8(222, 255, 132)
const FLAME := Color8(255, 176, 66)
const BRASS := Color8(196, 146, 66)

## The one light, from the upper left (y grows downward).
const LIGHT_FROM := -PI * 0.75

## The oak of bed.png, on average, so a tint can turn it into another colour and keep its grain.
const OAK := Color8(137, 93, 53)

## Which player's pots wear the trim: yours. With two people at one phone nobody's do, so that
## dark and light stay the only difference between them.
static var trimmed: Array[bool] = [false, false]


## Call when a screen with a bed opens. An empty list leaves every pot plain.
static func dress(seats: Array) -> void:
	var people := range(mini(seats.size(), 2)).filter(
		func(p): return str(seats[p].get("type", "human")) == "human")
	for p in 2:
		trimmed[p] = people.size() == 1 and people[0] == p


## Over a pot just drawn (PlantArt.draw_pot calls this).
static func pot_trim(ci: CanvasItem, center: Vector2, radius: float, player: int) -> void:
	if player >= 0 and player < 2 and trimmed[player]:
		draw_trim(ci, Rewards.worn("pot"), center, radius)


## A trim laid on the pot's rim like glaze or gold leaf: lit at the upper left, deeper at the
## lower right, as the pot itself is.
static func draw_trim(ci: CanvasItem, id: String, center: Vector2, radius: float) -> void:
	var rim := radius * 0.885
	match id:
		"gold":
			_ring(ci, center, rim, radius * 0.125, GOLD_DARK, GOLD, GOLD_PALE)
			ci.draw_arc(center, rim + radius * 0.064, 0.0, TAU, 48, Color(GOLD_DARK, 0.55), maxf(0.6, radius * 0.018), true)
			ci.draw_arc(center, rim - radius * 0.064, 0.0, TAU, 48, Color(GOLD_DARK, 0.45), maxf(0.6, radius * 0.016), true)
			# The light caught on the leaf, and the glint where it is brightest.
			ci.draw_arc(center, rim - radius * 0.012, LIGHT_FROM - 0.42, LIGHT_FROM + 0.42, 12,
				Color(1, 1, 0.94, 0.8), maxf(0.7, radius * 0.035), true)
			Shine.spark(ci, center + Vector2.from_angle(LIGHT_FROM) * rim, radius * 0.32, Color(1, 1, 0.95, 0.75))
		"blossom":
			_ring(ci, center, rim, radius * 0.1, BLOSSOM_DEEP, BLOSSOM, BLOSSOM_PALE)
			for i in 5:
				var at := center + Vector2.from_angle(TAU * i / 5.0 - PI * 0.5) * rim
				_blossom(ci, at, radius * 0.15, i * 0.7)
		"starlight":
			_ring(ci, center, rim, radius * 0.09, ICE_DEEP, ICE, Color.WHITE)
			ci.draw_arc(center, rim - radius * 0.06, 0.0, TAU, 48, Color(1, 1, 1, 0.35), maxf(0.6, radius * 0.015), true)
			# Small stars of light set in the glaze; the one the sun finds sparkles.
			for i in 3:
				var at := center + Vector2.from_angle(LIGHT_FROM + TAU * i / 3.0) * rim
				ci.draw_circle(at, maxf(0.6, radius * 0.035), Color(1, 1, 1, 0.9), true, -1.0, true)
			var lit := center + Vector2.from_angle(LIGHT_FROM) * rim
			Shine.glow(ci, lit, radius * 0.26, Color(ICE, 0.6))
			Shine.spark(ci, lit, radius * 0.38, Color(1, 1, 1, 0.9))


## The garden's bed in a look, drawn over the plain wooden bed and under the plots.
## `bed` is the plots, `mat` the room from the plots to the outer edge of the rail.
static func draw_frame(ci: CanvasItem, id: String, bed: Rect2, mat: float) -> void:
	var parts := rail_of(bed, mat)
	var inner: Rect2 = parts[0]
	var rail: float = parts[1]
	var line := inner.grow(rail * 0.5)
	var corners := _corners(line)
	match id:
		"fireflies":
			_paint_rail(ci, inner, _wood(Color8(36, 64, 72)))
			# Dusk falls on the soil between the plots; the plots keep their own light.
			ci.draw_rect(inner, Color(0.06, 0.16, 0.22, 0.32))
			BedArt.draw_glow(ci, inner.get_center(), inner.size.x * 0.75, Color(0.55, 0.85, 0.75, 0.10))
			_lit_edge(ci, inner, rail, Color(0.78, 0.94, 1.0, 0.35))
		"petals":
			_paint_rail(ci, inner, _wood(Color8(226, 196, 184)))
			_lit_edge(ci, inner, rail, Color(1, 1, 1, 0.45))
			for i in 4:
				_sprig(ci, corners[i], rail, i)
			for i in 4:
				# One small blossom about halfway along each side.
				var a: Vector2 = corners[i]
				var b: Vector2 = corners[(i + 1) % 4]
				_blossom(ci, a.lerp(b, 0.5 + (0.06 if i % 2 == 0 else -0.06)), rail * 0.3, i * 1.3)
		"lanterns":
			_paint_rail(ci, inner, _wood(Color8(76, 48, 32)))
			for at in corners:
				# Warm light pooled on the rail and the soil round each lantern.
				BedArt.draw_glow(ci, at, rail * 5.0, Color(1.0, 0.66, 0.28, 0.42))
			_lit_edge(ci, inner, rail, Color(1.0, 0.82, 0.55, 0.30))
			for at in corners:
				_lantern(ci, at, rail)
		"gilded":
			_paint_rail(ci, inner, _wood(Color8(118, 76, 42)))
			_inlay(ci, line, rail)


## The moving light of a garden look, drawn over the pieces. It keeps to the rail and the gaps
## between the plots. `cells` is how many plots a side the bed has.
static func draw_lights(ci: CanvasItem, id: String, bed: Rect2, mat: float, time: float,
		boost := 1.0, cells := 7) -> void:
	var parts := rail_of(bed, mat)
	var inner: Rect2 = parts[0]
	var rail: float = parts[1]
	var glow := rail * boost
	var calm := Shine.calm()
	var line := inner.grow(rail * 0.5)
	var corners := _corners(line)
	match id:
		"fireflies":
			var homes := _gaps(bed, cells)
			var count := 14 if cells > 3 else 6
			for i in count:
				var home: Vector2
				if i % 3 == 2 or homes.is_empty():
					home = _around(line, fmod(i * 0.382 + time * 0.004, 1.0))
				else:
					home = homes[(i * 5) % homes.size()]
				var wander := Vector2(sin(time * 0.37 + i * 2.1), cos(time * 0.29 + i * 1.3)) * rail * 0.9
				var at := home + wander
				# Each one breathes on its own: bright for a moment, dim for longer.
				var light := 0.8 if calm else 0.25 + 0.75 * pow(0.5 + 0.5 * sin(time * (0.9 + 0.13 * (i % 4)) + i * 1.7), 1.4)
				Shine.glow(ci, at, glow * 1.7, Color(FIREFLY, 0.55 * light))
				Shine.glow(ci, at, glow * 0.6, Color(1.0, 1.0, 0.82, 0.9 * light))
				ci.draw_circle(at, maxf(1.0, glow * 0.15), Color(1, 1, 0.9, light), true, -1.0, true)
		"petals":
			for i in 5:
				var along := fmod(i * 0.21 + 0.07 + time * 0.006, 1.0)
				var at := _around(line, along) + Vector2(sin(time * 0.8 + i * 2.0), cos(time * 0.6 + i)) * rail * 0.35
				var turn := i * 1.9 + time * (0.5 + 0.1 * i)
				var flat := 0.55 + 0.45 * absf(sin(time * 1.1 + i))
				_petal(ci, at, glow * 0.36, turn, flat, 0.9)
		"lanterns":
			for i in 4:
				var flame := 1.0 if calm else 0.86 + 0.14 * sin(time * 3.1 + i * 2.4) * sin(time * 1.7 + i)
				Shine.glow(ci, corners[i], glow * 1.7 * flame, Color(FLAME, 0.55 * flame))
				Shine.glow(ci, corners[i], glow * 0.5, Color(1.0, 0.95, 0.75, 0.9 * flame))
		"gilded":
			if calm:
				for i in 2:
					Shine.spark(ci, corners[i * 2], glow * 1.6, Color(1, 0.98, 0.88, 0.85))
				return
			# One light travels slowly round the inlay, with a short soft tail.
			var head := fmod(time * 0.045, 1.0)
			for i in 10:
				var share := 1.0 - i / 10.0
				Shine.glow(ci, _around(line, fmod(head - i * 0.004 + 1.0, 1.0)), glow * (0.55 + 0.35 * share),
					Color(1, 0.97, 0.82, 0.55 * share * share))
			Shine.spark(ci, _around(line, head), glow * 1.5, Color(1, 1, 0.92, 0.95))


## Whether a garden look moves, and so needs drawing again each frame.
static func is_lit(id: String) -> bool:
	return id != "field"


## [the soil inside the rail, the rail's width] for plots `bed` and room `mat` round them.
static func rail_of(bed: Rect2, mat: float) -> Array:
	var k := BedArt.BED_RAIL / (1.0 - 2.0 * (BedArt.BED_MARGIN + BedArt.BED_RAIL))
	var pad := maxf(0.0, (mat - k * bed.size.x) / (1.0 + 2.0 * k))
	var inner := bed.grow(pad)
	return [inner, k * inner.size.x]


## A tint that turns the oak of bed.png into `wood`, keeping the grain and the bevel.
static func _wood(wood: Color) -> Color:
	return Color(wood.r / OAK.r, wood.g / OAK.g, wood.b / OAK.b)


## The rail of bed.png again, tinted, over the plain one: only the rail, never the soil.
static func _paint_rail(ci: CanvasItem, inner: Rect2, tint: Color) -> void:
	var picture := BedArt.bed_picture_rect(inner)
	var scale := 1.0
	if ci.is_inside_tree():
		scale = ci.get_screen_transform().get_scale().abs().x
	var texture := BedArt.texture("bed", ceili(maxf(picture.size.x, picture.size.y) * scale * 1.4))
	var pixels := Vector2(texture.get_width(), texture.get_height())
	var m := BedArt.BED_MARGIN
	var r := BedArt.BED_RAIL
	var long := 1.0 - 2.0 * m
	var short := 1.0 - 2.0 * (m + r)
	var strips: Array[Rect2] = [Rect2(m, m, long, r), Rect2(m, 1.0 - m - r, long, r),
		Rect2(m, m + r, r, short), Rect2(1.0 - m - r, m + r, r, short)]
	for share in strips:
		ci.draw_texture_rect_region(texture,
			Rect2(picture.position + share.position * picture.size, share.size * picture.size),
			Rect2(share.position * pixels, share.size * pixels), tint)


## A fine line of light along the rail's upper and left outer edges, where the sun catches it.
static func _lit_edge(ci: CanvasItem, inner: Rect2, rail: float, light: Color) -> void:
	var edge := inner.grow(rail * 0.9)
	var w := maxf(0.7, rail * 0.07)
	ci.draw_line(edge.position + Vector2(rail * 0.4, 0), Vector2(edge.end.x - rail * 0.4, edge.position.y),
		light, w, true)
	ci.draw_line(edge.position + Vector2(0, rail * 0.4), Vector2(edge.position.x, edge.end.y - rail * 0.4),
		Color(light, light.a * 0.7), w, true)


## Gold leaf laid into a groove along the middle of the rail, mitred at the corners.
static func _inlay(ci: CanvasItem, line: Rect2, rail: float) -> void:
	var w := rail * 0.24
	ci.draw_rect(line, Color(0.16, 0.09, 0.03, 0.55), false, w + maxf(1.0, rail * 0.1))  # the groove
	ci.draw_rect(line, GOLD_DARK, false, w)
	ci.draw_rect(line, GOLD, false, w * 0.62)
	# Light on the upper and left runs, deeper gold on the lower and right ones.
	var lit := Color(GOLD_PALE, 0.95)
	var shift := w * 0.12
	ci.draw_line(line.position - Vector2(0, shift), Vector2(line.end.x, line.position.y) - Vector2(0, shift),
		lit, maxf(0.6, w * 0.26), true)
	ci.draw_line(line.position - Vector2(shift, 0), Vector2(line.position.x, line.end.y) - Vector2(shift, 0),
		Color(lit, 0.75), maxf(0.6, w * 0.26), true)
	# A gold lozenge at each corner, where the runs meet.
	for at in _corners(line):
		var corner: Vector2 = at
		var d := rail * 0.42
		var lozenge := PackedVector2Array([corner + Vector2(0, -d), corner + Vector2(d, 0), corner + Vector2(0, d),
			corner + Vector2(-d, 0)])
		ci.draw_colored_polygon(lozenge, GOLD_DARK)
		var face := PackedVector2Array()
		for p in lozenge:
			face.append(corner + (p - corner) * 0.72)
		ci.draw_polygon(face, PackedColorArray([GOLD_PALE, GOLD, GOLD_DARK.lerp(GOLD, 0.5), GOLD]))


## A brass lantern seen from above, set on a corner of the rail: a dark cap, a brass rim and
## the warm glass that glows.
static func _lantern(ci: CanvasItem, at: Vector2, rail: float) -> void:
	var r := rail * 0.78
	BedArt.draw_glow(ci, at + Vector2(r * 0.25, r * 0.4), r * 1.6, Color(0.13, 0.07, 0.02, 0.55))  # its shadow
	ci.draw_circle(at, r, BRASS.darkened(0.45), true, -1.0, true)
	ci.draw_circle(at, r * 0.86, BRASS, true, -1.0, true)
	ci.draw_arc(at, r * 0.8, LIGHT_FROM - 0.9, LIGHT_FROM + 0.9, 12, Color(1, 0.92, 0.7, 0.8), maxf(0.6, r * 0.1), true)
	ci.draw_circle(at, r * 0.6, Color8(255, 214, 140), true, -1.0, true)
	ci.draw_circle(at, r * 0.36, Color8(255, 246, 214), true, -1.0, true)
	ci.draw_circle(at, r * 0.16, BRASS.darkened(0.5), true, -1.0, true)  # the ring to carry it by


## A blossom on a corner of the rail, with a leaf running along each side.
static func _sprig(ci: CanvasItem, at: Vector2, rail: float, turn: int) -> void:
	var along := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var first: Vector2 = along[turn]
	var second: Vector2 = -along[(turn + 3) % 4]
	_leaf(ci, at + first * rail * 0.3, at + first * rail * 1.25, rail * 0.34)
	_leaf(ci, at + second * rail * 0.3, at + second * rail * 1.25, rail * 0.34)
	_blossom(ci, at, rail * 0.5, turn * 0.9 + 0.3)


static func _leaf(ci: CanvasItem, from: Vector2, to: Vector2, width: float) -> void:
	var mid := from.lerp(to, 0.5)
	var side := (to - from).orthogonal().normalized() * width * 0.5
	ci.draw_colored_polygon(PackedVector2Array([from, mid + side, to, mid - side]), LEAF)
	ci.draw_line(from, to, Color(LEAF.lightened(0.35), 0.8), maxf(0.5, width * 0.12), true)


## A five-petalled blossom, painted: a soft shadow, pale petals lit at the upper left, a gold heart.
static func _blossom(ci: CanvasItem, at: Vector2, r: float, turn: float) -> void:
	for i in 5:
		var petal := at + Vector2.from_angle(turn + TAU * i / 5.0) * r * 0.52
		ci.draw_circle(petal + Vector2(r * 0.1, r * 0.14), r * 0.46, Color(BLOSSOM_DEEP.darkened(0.3), 0.35), true, -1.0, true)
	for i in 5:
		var petal := at + Vector2.from_angle(turn + TAU * i / 5.0) * r * 0.52
		ci.draw_circle(petal, r * 0.46, BLOSSOM, true, -1.0, true)
		ci.draw_circle(petal - Vector2(r * 0.08, r * 0.08), r * 0.3, BLOSSOM_PALE, true, -1.0, true)
	ci.draw_circle(at, r * 0.24, Color8(250, 204, 96), true, -1.0, true)
	ci.draw_circle(at + Vector2(r * 0.05, r * 0.05), r * 0.1, Color8(196, 120, 40), true, -1.0, true)


## A single petal in the air.
static func _petal(ci: CanvasItem, at: Vector2, r: float, turn: float, flat: float, alpha: float) -> void:
	ci.draw_set_transform(at, turn, Vector2(1.0, flat))
	var shape := PackedVector2Array([Vector2(-r, 0), Vector2(-r * 0.3, -r * 0.62), Vector2(r * 0.75, -r * 0.45),
		Vector2(r, 0), Vector2(r * 0.75, r * 0.45), Vector2(-r * 0.3, r * 0.62)])
	ci.draw_colored_polygon(shape, Color(BLOSSOM, alpha))
	var light := PackedVector2Array()
	for p in shape:
		light.append(p * 0.55 + Vector2(-r * 0.15, -r * 0.1))
	ci.draw_colored_polygon(light, Color(BLOSSOM_PALE, alpha * 0.9))
	ci.draw_set_transform(Vector2.ZERO)


## A ring whose colour follows the light: `lit` at the upper left, `deep` at the lower right.
static func _ring(ci: CanvasItem, center: Vector2, radius: float, width: float, deep: Color, mid: Color,
		lit: Color) -> void:
	var steps := 40
	var r0 := radius - width * 0.5
	var r1 := radius + width * 0.5
	var none := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for i in steps:
		var a0 := TAU * i / steps
		var a1 := TAU * (i + 1) / steps
		var c0 := _lit(a0, deep, mid, lit)
		var c1 := _lit(a1, deep, mid, lit)
		var d0 := Vector2.from_angle(a0)
		var d1 := Vector2.from_angle(a1)
		ci.draw_primitive(PackedVector2Array([center + d0 * r0, center + d0 * r1, center + d1 * r1, center + d1 * r0]),
			PackedColorArray([c0, c0, c1, c1]), none)


static func _lit(angle: float, deep: Color, mid: Color, lit: Color) -> Color:
	var f := 0.5 + 0.5 * cos(angle - LIGHT_FROM)
	return deep.lerp(mid, f * 2.0) if f < 0.5 else mid.lerp(lit, pow((f - 0.5) * 2.0, 1.5))


## The four corners of `rect`, clockwise from the top left.
static func _corners(rect: Rect2) -> Array[Vector2]:
	var out: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	return out


## Where the gaps between plots cross, for `cells` plots a side.
static func _gaps(bed: Rect2, cells: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if cells < 2:
		return out
	var step := bed.size.x / cells
	for y in range(1, cells):
		for x in range(1, cells):
			if (x + y * 3) % 2 == 0 or cells <= 3:
				out.append(bed.position + Vector2(x, y) * step)
	return out


## A point on the edge of `rect`, `along` 0..1 round it from the top left.
static func _around(rect: Rect2, along: float) -> Vector2:
	var length := fmod(along, 1.0) * 2.0 * (rect.size.x + rect.size.y)
	if length < rect.size.x:
		return rect.position + Vector2(length, 0)
	length -= rect.size.x
	if length < rect.size.y:
		return rect.position + Vector2(rect.size.x, length)
	length -= rect.size.y
	if length < rect.size.x:
		return rect.end - Vector2(length, 0)
	return rect.position + Vector2(0, rect.size.y - (length - rect.size.x))
