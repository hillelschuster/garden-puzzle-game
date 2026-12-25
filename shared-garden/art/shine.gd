class_name Shine
extends Control
## Light on good things. Each effect is one call, draws itself over (or behind) its host, never
## takes a touch, and stays still or stays away with reduced motion.
##
##   Shine.burst(host, point, radius)   a flash of warm light and a few sparks, then gone
##   Shine.rays(host, point, radius)    slow rays behind a winner or a reward; they stay
##   Shine.sweep(target)                one band of light across a card or a headline
##   Shine.petals(host)                 petals fall over the host once
##   Shine.ring(host, rect)             a breathing ring of light ("tap here"); free it when done
##   Shine.motes(host)                  a few slow lights drifting over a bed or a card; they stay
##
## From a _draw(): Shine.glow(ci, point, radius, color) and Shine.spark(ci, point, size, color).

const GOLD := Color8(255, 196, 54)
const WARM := Color8(255, 232, 150)

enum Kind { BURST, RAYS, SWEEP, PETALS, RING, MOTES }

var kind := Kind.BURST
var centre := Vector2.ZERO
var radius := 40.0
var tint := GOLD
var age := 0.0
var delay := 0.0
var target := Rect2()  ## what a ring goes round, in the host's coordinates
var _petals: Array[Dictionary] = []

static var _soft: GradientTexture2D


static func calm() -> bool:
	return bool(Save.get_value("settings", "reduced_motion", false))


static func burst(host: Control, at: Vector2, p_radius: float, color := GOLD) -> Shine:
	if calm():
		return null
	var out := _make(host, Kind.BURST, color)
	out.centre = at
	out.radius = p_radius
	return out


static func rays(host: Control, at: Vector2, p_radius: float, color := GOLD) -> Shine:
	var out := _make(host, Kind.RAYS, color)
	out.centre = at
	out.radius = p_radius
	out.show_behind_parent = true
	out.set_process(not calm())
	if calm():
		out.age = 1.0
	return out


static func sweep(target: Control, p_delay := 0.0) -> Shine:
	if calm():
		return null
	var out := _make(target, Kind.SWEEP, Color.WHITE)
	out.delay = p_delay
	out.clip_contents = true
	return out


static func petals(host: Control, count := 26) -> Shine:
	if calm():
		return null
	var out := _make(host, Kind.PETALS, GOLD)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var inks: Array[Color] = [Color8(242, 139, 142), Color8(198, 47, 70), GOLD, Color8(255, 249, 234), Palette.LEAF]
	for i in count:
		out._petals.append({"x": rng.randf(), "y": -rng.randf() * 0.5 - 0.05, "fall": rng.randf_range(0.34, 0.62),
			"sway": rng.randf_range(8.0, 26.0), "turn": rng.randf_range(-3.0, 3.0), "phase": rng.randf() * TAU,
			"size": rng.randf_range(5.0, 9.0), "ink": inks[i % inks.size()]})
	return out


static func ring(host: Control, rect: Rect2, color := GOLD) -> Shine:
	var out := _make(host, Kind.RING, color)
	out.target = rect
	out.set_process(not calm())  # still, but there, with reduced motion
	return out


static func motes(host: Control, count := 9, color := WARM) -> Shine:
	if calm():
		return null
	var out := _make(host, Kind.MOTES, color)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		out._petals.append({"x": rng.randf(), "y": rng.randf(), "phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.25, 0.6), "size": rng.randf_range(5.0, 10.0)})
	return out


## A soft round light.
static func glow(ci: CanvasItem, at: Vector2, p_radius: float, color: Color) -> void:
	ci.draw_texture_rect(_soft_texture(), Rect2(at - Vector2(p_radius, p_radius), Vector2(p_radius, p_radius) * 2.0),
		false, color)


## A four-pointed spark.
static func spark(ci: CanvasItem, at: Vector2, side: float, color: Color) -> void:
	if side < 1.0:
		return
	ci.draw_texture_rect(PlantArt.texture("glint", 64), Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
		false, color)


static func _soft_texture() -> GradientTexture2D:
	if _soft == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = fade
		_soft.width = 128
		_soft.height = 128
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	return _soft


static func _make(host: Control, p_kind: Kind, color: Color) -> Shine:
	var out := Shine.new()
	out.kind = p_kind
	out.tint = color
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(out)
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return out


func _process(delta: float) -> void:
	if delay > 0.0:
		delay -= delta
		return
	age += minf(delta, 1.0 / 30.0)
	var over := (kind == Kind.BURST and age > 0.7) or (kind == Kind.SWEEP and age > 0.8) \
		or (kind == Kind.PETALS and age > 3.2)
	if over:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	match kind:
		Kind.BURST:
			_draw_burst()
		Kind.RAYS:
			_draw_rays()
		Kind.SWEEP:
			_draw_sweep()
		Kind.PETALS:
			_draw_petals()
		Kind.RING:
			_draw_ring()
		Kind.MOTES:
			_draw_motes()


func _draw_burst() -> void:
	var t := clampf(age / 0.7, 0.0, 1.0)
	var out := 1.0 - pow(1.0 - t, 3.0)  # quick, then slowing
	glow(self, centre, radius * (0.8 + 0.9 * out), Color(tint, 0.6 * (1.0 - t)))
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0 - PI * 0.5 + 0.35)
		var at := centre + way * radius * (0.55 + (0.85 if i % 2 == 0 else 0.6) * out)
		var side := radius * (0.5 if i % 2 == 0 else 0.34) * sin(t * PI)
		spark(self, at, side, tint)
		spark(self, at, side * 0.5, Color.WHITE)


func _draw_rays() -> void:
	var shown := clampf(age / 0.6, 0.0, 1.0)
	glow(self, centre, radius * 0.9, Color(WARM, 0.75 * shown))
	var turn := age * 0.12
	for i in 14:
		var a := turn + TAU * i / 14.0
		var half := TAU / 56.0
		draw_polygon(PackedVector2Array([centre, centre + Vector2.from_angle(a - half) * radius,
			centre + Vector2.from_angle(a + half) * radius]),
			PackedColorArray([Color(tint, 0.34 * shown), Color(tint, 0.0), Color(tint, 0.0)]))


func _draw_sweep() -> void:
	if delay > 0.0:
		return
	var t := smoothstep(0.0, 1.0, age / 0.8)
	var band := maxf(36.0, size.x * 0.22)
	var lean := size.y * 0.5
	var x := lerpf(-band - lean, size.x + band, t)
	var clear := Color(1, 1, 1, 0.0)
	var bright := Color(1.0, 0.98, 0.9, 0.55)
	for half in [[0.0, clear, bright], [band * 0.5, bright, clear]]:
		var left: float = x + float(half[0])
		var right := left + band * 0.5
		draw_polygon(PackedVector2Array([Vector2(left + lean, 0), Vector2(right + lean, 0),
			Vector2(right, size.y), Vector2(left, size.y)]),
			PackedColorArray([half[1], half[2], half[2], half[1]]))


func _draw_petals() -> void:
	var fade := 1.0 - smoothstep(2.4, 3.2, age)
	for petal in _petals:
		var y: float = (float(petal["y"]) + float(petal["fall"]) * age) * size.y
		if y < -20.0 or y > size.y + 20.0:
			continue
		var x: float = float(petal["x"]) * size.x + sin(age * 2.2 + float(petal["phase"])) * float(petal["sway"])
		var turn: float = float(petal["phase"]) + float(petal["turn"]) * age
		var flat := 0.35 + 0.65 * absf(sin(age * 3.0 + float(petal["phase"])))
		var side: float = petal["size"]
		draw_set_transform(Vector2(x, y), turn, Vector2(1.0, flat))
		var ink: Color = petal["ink"]
		draw_colored_polygon(PackedVector2Array([Vector2(-side, 0), Vector2(-side * 0.3, -side * 0.62),
			Vector2(side * 0.75, -side * 0.45), Vector2(side, 0), Vector2(side * 0.75, side * 0.45),
			Vector2(-side * 0.3, side * 0.62)]), Color(ink, fade))
		draw_set_transform(Vector2.ZERO)


func _draw_ring() -> void:
	var beat := 0.5 + 0.5 * sin(age * 4.2)
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_corner_radius_all(int(target.size.x * 0.22))
	box.border_color = tint
	box.set_border_width_all(3)
	box.shadow_color = Color(tint, 0.35 + 0.3 * beat)
	box.shadow_size = int(5.0 + 6.0 * beat)
	draw_style_box(box, target.grow(1.0 + 3.0 * beat))
	spark(self, target.position + Vector2(target.size.x, 0.0), 12.0 + 8.0 * beat, Color.WHITE)


func _draw_motes() -> void:
	for mote in _petals:
		var phase: float = mote["phase"]
		var speed: float = mote["speed"]
		var at := Vector2(float(mote["x"]) * size.x + sin(age * speed + phase) * 22.0,
			float(mote["y"]) * size.y + cos(age * speed * 0.8 + phase) * 16.0)
		var lit := maxf(0.0, sin(age * speed * 2.4 + phase)) * minf(1.0, age)
		var side: float = mote["size"]
		glow(self, at, side * 1.8, Color(tint, 0.55 * lit))
		glow(self, at, side * 0.45, Color(1, 1, 1, 0.9 * lit))
