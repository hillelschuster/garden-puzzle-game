extends RefCounted
## How the unlocked looks are drawn: a trim on the person's own pots, and the garden's frame
## and lights. Drawing only. The plants, shade and warnings are never covered or recoloured, and
## the dark and light pots stay dark and light.

const Rewards := preload("res://rewards/rewards.gd")
const Stars := preload("res://rewards/stars.gd")

const GOLD := Color8(240, 184, 54)
const BLOSSOM := Color8(244, 150, 176)
const BLOSSOM_DEEP := Color8(204, 86, 124)
const ICE := Color8(150, 214, 255)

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


static func draw_trim(ci: CanvasItem, id: String, center: Vector2, radius: float) -> void:
	match id:
		"gold":
			ci.draw_arc(center, radius * 0.92, 0.0, TAU, 48, Stars.GOLD_DEEP, radius * 0.16, true)
			ci.draw_arc(center, radius * 0.92, 0.0, TAU, 48, GOLD, radius * 0.10, true)
			ci.draw_arc(center, radius * 0.92, PI * 1.05, PI * 1.55, 16, Stars.GOLD_LIGHT, radius * 0.09, true)
		"blossom":
			ci.draw_arc(center, radius * 0.91, 0.0, TAU, 48, BLOSSOM_DEEP, radius * 0.09, true)
			for i in 6:
				var at := center + Vector2.from_angle(TAU * i / 6.0 - PI * 0.5) * radius * 0.92
				for petal in 5:
					ci.draw_circle(at + Vector2.from_angle(TAU * petal / 5.0) * radius * 0.085,
						radius * 0.085, BLOSSOM, true, -1.0, true)
				ci.draw_circle(at, radius * 0.06, Stars.GOLD_LIGHT, true, -1.0, true)
		"starlight":
			ci.draw_arc(center, radius * 0.91, 0.0, TAU, 48, ICE, radius * 0.09, true)
			for i in 4:
				var at := center + Vector2.from_angle(TAU * i / 4.0 + PI * 0.25) * radius * 0.91
				Shine.glow(ci, at, radius * 0.3, Color(ICE, 0.8))
				Shine.spark(ci, at, radius * 0.5, Color.WHITE)


## The garden's frame, drawn under the squares. `bed` is the squares, `mat` the room around them.
static func draw_frame(ci: CanvasItem, id: String, bed: Rect2, mat: float) -> void:
	var outer := bed.grow(mat - 0.5)
	match id:
		"fireflies":
			ci.draw_rect(bed.grow(mat), Color8(30, 44, 62))
			ci.draw_rect(outer, Color8(120, 150, 110), false, 1.0)
		"petals":
			ci.draw_rect(bed.grow(mat), Color8(246, 214, 214))
			ci.draw_rect(outer, BLOSSOM_DEEP, false, 1.0)
		"lanterns":
			ci.draw_rect(bed.grow(mat), Color8(92, 52, 36))
			ci.draw_rect(outer, Stars.GOLD_DEEP, false, 1.0)
		"gilded":
			ci.draw_rect(bed.grow(mat), Stars.GOLD_DEEP)
			ci.draw_rect(bed.grow(mat - 1.5), GOLD)
			ci.draw_rect(bed.grow(mat - 3.5), Stars.GOLD_LIGHT, false, 1.0)


## The moving light of a garden look, drawn over the pieces. It keeps to the frame and the
## gaps, except for small faint points that pass over the squares.
static func draw_lights(ci: CanvasItem, id: String, bed: Rect2, mat: float, time: float,
		boost := 1.0) -> void:
	var w := bed.size.x * boost
	match id:
		"fireflies":
			for i in 14:
				var drift := Vector2(sin(time * 0.31 + i * 2.1), cos(time * 0.27 + i * 1.3)) * w * 0.025
				var at := _around(bed.grow(mat * 0.3), fmod(i / 14.0 + time * 0.006, 1.0)) + drift / boost
				var light := 0.55 + 0.45 * sin(time * 1.6 + i * 1.7)
				Shine.glow(ci, at, w * 0.04, Color(Color8(220, 255, 120), 0.9 * light))
				ci.draw_circle(at, w * 0.006, Color(1, 1, 0.85, light), true, -1.0, true)
		"petals":
			for i in 11:
				var fall := fmod(i * 0.37 + time * (0.035 + 0.008 * (i % 3)), 1.0)
				var at := bed.position + Vector2(
					fmod(i * 0.618, 1.0) * bed.size.x + sin(time * 0.9 + i) * bed.size.x * 0.025,
					fall * bed.size.y)
				var fade := clampf(minf(fall, 1.0 - fall) * 8.0, 0.0, 0.8)
				ci.draw_set_transform(at, time * 0.8 + i * 1.9, Vector2(1.0, 0.55))
				ci.draw_circle(Vector2.ZERO, w * 0.012, Color(BLOSSOM, fade), true, -1.0, true)
				ci.draw_set_transform(Vector2.ZERO)
		"lanterns":
			var frame := bed.grow(mat * 0.5)
			var corners := [frame.position, Vector2(frame.end.x, frame.position.y), frame.end,
				Vector2(frame.position.x, frame.end.y)]
			for i in 4:
				var flame := 0.85 + 0.15 * sin(time * 3.1 + i * 2.4) * sin(time * 1.7 + i)
				Shine.glow(ci, corners[i], w * 0.13, Color(Color8(255, 176, 60), 0.5 * flame))
				ci.draw_circle(corners[i], mat * 0.95, Color8(92, 52, 36), true, -1.0, true)
				ci.draw_circle(corners[i], mat * 0.62, Color(Stars.GOLD_LIGHT, flame), true, -1.0, true)
		"gilded":
			var frame := bed.grow(mat * 0.5)
			var head := fmod(time * 0.09, 1.0)
			for i in 9:
				var light := 1.0 - i / 9.0
				Shine.glow(ci, _around(frame, fmod(head - i * 0.012 + 1.0, 1.0)), mat * 1.6,
					Color(1, 0.98, 0.85, 0.7 * light))
			for i in 6:
				var flash := Stars.twinkle(time, i / 6.0)
				Shine.spark(ci, _around(frame, i / 6.0 + 0.04), mat * 2.8 * flash, Color(Stars.GOLD_LIGHT, flash))


## Whether a garden look moves, and so needs drawing again each frame.
static func is_lit(id: String) -> bool:
	return id != "field"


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
