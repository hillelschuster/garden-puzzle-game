extends RefCounted
## The stars themselves, drawn with the painted icon (art/icons.gd), and the little timing the
## rewards share. The light around them comes from art/shine.gd (Shine).

const GOLD_DEEP := Color8(176, 118, 20)
const GOLD_LIGHT := Color8(255, 236, 168)


## With reduced motion the lights stay where they are.
static func clock() -> float:
	return 0.0 if Shine.calm() else Time.get_ticks_msec() / 1000.0


## The painted star once earned, an empty outline before.
static func star(ci: CanvasItem, at: Vector2, radius: float, earned: bool, empty := Palette.RULE) -> void:
	if earned:
		Icons.draw(ci, "star", at, radius * 1.2)
		return
	var points := PackedVector2Array()
	for i in 11:
		var reach := radius if i % 2 == 0 else radius * 0.5
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * reach)
	ci.draw_polyline(points, empty, maxf(1.0, radius * 0.13), true)


## 0..1: dark most of the time, one short flash every `period` seconds, offset by `phase`.
static func twinkle(time: float, phase: float, period := 2.6) -> float:
	if Shine.calm():
		return 0.85 if fmod(phase * 7.0, 1.0) < 0.5 else 0.0
	var at := fmod(time / period + phase, 1.0)
	return sin(at / 0.35 * PI) if at < 0.35 else 0.0
