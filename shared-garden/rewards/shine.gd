extends RefCounted
## The few lights the rewards draw: a soft glow, a star, a glint and turning rays. Call them
## from a CanvasItem's _draw().

const GOLD := Color8(240, 184, 54)
const GOLD_DEEP := Color8(176, 118, 20)
const GOLD_LIGHT := Color8(255, 236, 168)

static var _glow: GradientTexture2D


## With reduced motion the lights stay where they are.
static func still() -> bool:
	return bool(Save.get_value("settings", "reduced_motion", false))


static func clock() -> float:
	return 0.0 if still() else Time.get_ticks_msec() / 1000.0


static func glow(ci: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if _glow == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = fade
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 96
		_glow.height = 96
	ci.draw_texture_rect(_glow, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


## A five-pointed star: gold with a light upper face once earned, an empty outline before.
static func star(ci: CanvasItem, at: Vector2, radius: float, earned: bool, empty := Palette.RULE) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var reach := radius if i % 2 == 0 else radius * 0.46
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * reach)
	var edge := points.duplicate()
	edge.append(points[0])
	if not earned:
		ci.draw_polyline(edge, empty, maxf(1.0, radius * 0.12), true)
		return
	ci.draw_colored_polygon(points, GOLD)
	for i in 5:
		var tip := i * 2
		ci.draw_colored_polygon(PackedVector2Array([at, points[(tip + 9) % 10], points[tip]]),
			Color(GOLD_LIGHT, 0.75))
	ci.draw_polyline(edge, GOLD_DEEP, maxf(1.0, radius * 0.09), true)


## A four-pointed sparkle. `strength` 0 draws nothing.
static func glint(ci: CanvasItem, at: Vector2, radius: float, strength: float, color := GOLD_LIGHT) -> void:
	if strength <= 0.02 or radius <= 0.5:
		return
	var reach := radius * (0.55 + 0.45 * strength)
	var waist := reach * 0.16
	var points := PackedVector2Array([
		at + Vector2(0, -reach), at + Vector2(waist, -waist), at + Vector2(reach, 0), at + Vector2(waist, waist),
		at + Vector2(0, reach), at + Vector2(-waist, waist), at + Vector2(-reach, 0), at + Vector2(-waist, -waist)])
	ci.draw_colored_polygon(points, Color(color, strength))


## 0..1: dark most of the time, one short flash every `period` seconds, offset by `phase`.
static func twinkle(time: float, phase: float, period := 2.6) -> float:
	if still():
		return 0.85 if fmod(phase * 7.0, 1.0) < 0.5 else 0.0
	var at := fmod(time / period + phase, 1.0)
	return sin(at / 0.35 * PI) if at < 0.35 else 0.0


## Soft rays turning slowly behind something that was just earned.
static func rays(ci: CanvasItem, at: Vector2, radius: float, time: float, color := GOLD_LIGHT) -> void:
	var count := 14
	for i in count:
		var angle := TAU * i / count + time * 0.25
		var half := TAU / count * 0.22
		ci.draw_polygon(PackedVector2Array([at, at + Vector2.from_angle(angle - half) * radius,
			at + Vector2.from_angle(angle + half) * radius]),
			PackedColorArray([Color(color, 0.28), Color(color, 0.0), Color(color, 0.0)]))
