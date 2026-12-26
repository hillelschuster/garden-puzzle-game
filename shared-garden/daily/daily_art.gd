extends RefCounted
## The daily puzzle's own painted marks, in the hand of the plants: a seed still to plant, the
## streak's flame, and its badge. One light from the upper left; dark brown edges as on the icons.

const EDGE := Color8(89, 51, 26)          ## the brown edge of the painted icons
const SEED := Color8(92, 64, 44)
const SEED_LIGHT := Color8(150, 112, 74)
const STRIPE := Color8(226, 210, 176)
const FLAME_OUT := Color8(206, 88, 40)
const FLAME_MID := Color8(244, 168, 50)
const FLAME_IN := Color8(255, 230, 150)
const GILT := Color8(201, 166, 92)


## A seed lying on the paper, `length` long, ready to be planted: a striped sunflower seed.
static func draw_seed(ci: CanvasItem, center: Vector2, length: float, alpha := 1.0) -> void:
	var turn := Transform2D(deg_to_rad(28.0), center)
	BedArt.draw_contact_shadow(ci, center + Vector2(0.5, 1.0), length * 0.42, 0.7 * alpha)
	var outline := _seed_points(length)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for p in outline:
		points.append(turn * p)
		# Lit from the upper left: lighter where the edge faces the light.
		var lit := clampf(0.5 - (p.x * 0.8 + p.y * 0.6) / length, 0.0, 1.0)
		colors.append(Color(SEED.lerp(SEED_LIGHT, lit), alpha))
	ci.draw_polygon(points, colors)
	# Two pale stripes along the seed, then a glint where the light falls.
	for side in [-1.0, 1.0]:
		var stripe := PackedVector2Array()
		for i in 7:
			var t := lerpf(-0.36, 0.40, i / 6.0)
			stripe.append(turn * Vector2(side * length * 0.13 * (1.0 - absf(t) * 1.1), t * length))
		ci.draw_polyline(stripe, Color(STRIPE, 0.75 * alpha), maxf(1.0, length * 0.07), true)
	var closed := points.duplicate()
	closed.append(points[0])
	ci.draw_polyline(closed, Color(EDGE, 0.85 * alpha), maxf(1.0, length * 0.06), true)
	ci.draw_circle(turn * Vector2(-length * 0.10, -length * 0.16), length * 0.07,
		Color(1, 1, 1, 0.45 * alpha), true, -1.0, true)


## Pointed at the top, round at the bottom, centred on 0.
static func _seed_points(length: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var y := -cos(a)
		var width := sin(a) * (0.19 + 0.10 * (y + 1.0) * 0.5) * (1.0 - 0.55 * maxf(0.0, -y) * maxf(0.0, -y))
		out.append(Vector2(width * length, y * length * 0.5))
	return out


## A flame standing on `base`, `height` tall: red at the edge, gold inside, cream at the heart.
static func draw_flame(ci: CanvasItem, base: Vector2, height: float, alpha := 1.0) -> void:
	var outer := _flame_points(base, height)
	ci.draw_colored_polygon(outer, Color(FLAME_OUT, alpha))
	ci.draw_colored_polygon(_flame_points(base + Vector2(height * 0.03, 0), height * 0.64), Color(FLAME_MID, alpha))
	ci.draw_colored_polygon(_flame_points(base + Vector2(height * 0.05, 0), height * 0.34), Color(FLAME_IN, alpha))
	var closed := outer.duplicate()
	closed.append(outer[0])
	ci.draw_polyline(closed, Color(EDGE, 0.7 * alpha), maxf(1.0, height * 0.045), true)
	# The light on its upper-left flank.
	var glint := PackedVector2Array()
	for i in 5:
		var t := lerpf(0.30, 0.62, i / 4.0)
		glint.append(base + Vector2(-height * (0.27 - 0.24 * (t - 0.3)), -height * t))
	ci.draw_polyline(glint, Color(1, 1, 1, 0.35 * alpha), maxf(1.0, height * 0.05), true)


## A teardrop, leaning a little as a flame does.
static func _flame_points(base: Vector2, height: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		var x := sin(a) * pow(absf(sin(a * 0.5)), 1.5)
		var y := cos(a)
		var t := (y + 1.0) * 0.5
		x += 0.25 * t * t
		out.append(base + Vector2(x * height * 0.42, -(y * 0.5 + 0.5) * height))
	return out


## The streak's badge: a gilt-edged cream medallion with a flame in it and warm light behind.
static func draw_badge(ci: CanvasItem, center: Vector2, radius: float, glow := true) -> void:
	if glow:
		BedArt.draw_glow(ci, center, radius * 2.1, Color(1.0, 0.78, 0.36, 0.55))
	BedArt.draw_contact_shadow(ci, center, radius * 0.95, 0.6)
	ci.draw_circle(center, radius, Color8(253, 246, 226), true, -1.0, true)
	ci.draw_circle(center + Vector2(radius, radius) * 0.08, radius * 0.84, Color8(246, 230, 196), true, -1.0, true)
	ci.draw_circle(center - Vector2(radius, radius) * 0.06, radius * 0.80, Color8(253, 246, 226), true, -1.0, true)
	ci.draw_arc(center, radius - 0.8, 0.0, TAU, 48, GILT, maxf(1.2, radius * 0.09), true)
	ci.draw_arc(center, radius * 0.80, PI * 1.05, PI * 1.55, 16, Color(1, 1, 1, 0.8), 1.2, true)
	draw_flame(ci, center + Vector2(-radius * 0.06, radius * 0.56), radius * 1.12)
