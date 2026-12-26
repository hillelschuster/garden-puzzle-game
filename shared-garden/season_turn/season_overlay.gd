extends Control
## Everything that moves during a season turn, drawn on top of a BoardView. The bed underneath is
## the BoardView showing stage_at(time); this adds the season's light, creeping mint, falling
## shade, plants that droop and dry into compost, the reasons, the gold points that rise to each
## gardener, and the paper ribbon that names each step. A tap on the bed skips.
##
## Painted in the hand of docs/LOOK.md: one sun at the upper left, soft warm shadows, and light
## only on good things (the points). With reduced motion nothing moves: things fade where they are.

signal tapped

const Timeline := preload("res://season_turn/season_timeline.gd")
const HEADER := 44.0
const REASON_KEYS := {
	Garden.Reason.SHADED: "season.reason_shaded",
	Garden.Reason.NO_SHADE: "season.reason_no_shade",
	Garden.Reason.MINT: "season.reason_mint",
	Garden.Reason.NO_HIVE: "season.reason_no_hive",
}

## The painter's colours for this overlay (see docs/LOOK.md).
const SHADOW := Color8(34, 22, 12)
const STEM := Color8(52, 98, 50)
const STEM_LIGHT := Color8(128, 176, 88)
const LEAF_DARK := Color8(64, 120, 58)
const LEAF_LIGHT := Color8(150, 190, 96)
const DRY_LEAVES := [Color8(214, 158, 70), Color8(194, 124, 54), Color8(228, 186, 100)]
const DRY_TONE := Color(0.52, 0.42, 0.31)   ## what a dried plant turns to (times its lightness)
const GOLD_FILL := Color8(255, 216, 118)
const GOLD_EDGE := Color8(70, 40, 14)
const PAPER_LIGHT := Color8(253, 249, 238)
const PAPER_FOLD := Color8(232, 220, 194)
const PAPER_EDGE := Color8(206, 190, 158)
const DRY_INK := Color8(110, 62, 34)        ## the reasons: a warm brown ink, not an alarm

var view: BoardView
var report: SeasonReport
var timeline: Timeline
var reduced := false     ## no movement: things appear and fade where they are
var show_tally := true
var time := 0.0
var _stages: Array[GardenState] = []

static var _dry: Dictionary = {}  ## dried copies of the plant pictures, by shape and size


func setup(p_view: BoardView, p_report: SeasonReport, p_timeline: Timeline) -> void:
	view = p_view
	report = p_report
	timeline = p_timeline
	_stages = stages(report)


## The bed as it was, after the mint spread, after sunflowers withered, and after the rest.
## Built from what the report says happened; no rule is worked out again.
static func stages(p_report: SeasonReport) -> Array[GardenState]:
	var start := p_report.before
	var spread := start.clone()
	for s in p_report.spreads:
		var to: int = s["to"]
		spread.kind[to] = Garden.MINT
		spread.owner[to] = s["player"]
		spread.compost[to] = 0
		spread.exempt[to] = 0
	var sunless := spread.clone()
	_remove(sunless, p_report.withered_sunflowers)
	var done := sunless.clone()
	_remove(done, p_report.withered)
	var out: Array[GardenState] = [start, spread, sunless, done]
	return out


static func _remove(state: GardenState, dead: Array[Dictionary]) -> void:
	for d in dead:
		var c: int = d["cell"]
		state.kind[c] = Garden.EMPTY
		state.owner[c] = -1
		state.compost[c] = 1
		state.exempt[c] = 0


func stage_at(at: float) -> GardenState:
	if at < timeline.end(&"mint"):
		return _stages[0]
	if at < timeline.begin(&"sunflowers"):
		return _stages[1]
	if at < timeline.begin(&"wither"):
		return _stages[2]
	return _stages[3]


## Cells to mark "about to wither": from when the shade falls until they start to droop.
func warnings_at(at: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if at < timeline.begin(&"shade"):
		return out
	if at < timeline.begin(&"sunflowers"):
		for d in report.withered_sunflowers:
			out.append(d["cell"])
	if at < timeline.begin(&"wither"):
		for d in report.withered:
			out.append(d["cell"])
	return out


func caption_at(at: float) -> String:
	if timeline.during(&"intro", at):
		return Strings.t("season.end_%d" % (report.season % 4))
	if timeline.during(&"mint", at):
		return Strings.t("season.mint")
	if timeline.during(&"shade", at):
		return Strings.t("season.shade")
	if timeline.during(&"sunflowers", at):
		return Strings.t("season.wither")
	if timeline.during(&"wither", at):
		return Strings.t("season.holds" if report.all_withered().is_empty() else "season.wither")
	if timeline.during(&"score", at):
		return Strings.t("season.score")
	return Strings.t("season.end_%d" % (report.season % 4))


## When the words now on the ribbon first showed, so they can fade in.
func _caption_since(at: float) -> float:
	var words := caption_at(at)
	var since := at
	for phase in Timeline.ORDER:
		if timeline.length(phase) <= 0.0 or timeline.begin(phase) > at:
			continue
		if caption_at(timeline.begin(phase)) == words:
			since = minf(since, timeline.begin(phase))
		else:
			since = at
	return since


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit()


func _draw() -> void:
	if report == null:
		return
	_draw_season_light()
	_draw_shade_falling()
	_draw_safe()
	_draw_dying(report.withered_sunflowers, &"sunflowers")
	_draw_dying(report.withered, &"wither")
	_draw_mint()
	_draw_bloom()
	_draw_reasons()
	_draw_header()
	_draw_scores()


# --- The season's light ------------------------------------------------------------------------

## As the turn begins, the season's own light passes once over the bed from the upper left.
func _draw_season_light() -> void:
	if not timeline.during(&"intro", time):
		return
	var p := timeline.progress(&"intro", time)
	var soil := view.soil_rect()
	var light: Color = BedArt.SEASON_LIGHT[report.season % 4]
	var where := Vector2(0.3, 0.26)
	if not reduced:
		where = Vector2(0.08, 0.04).lerp(Vector2(0.52, 0.46), smoothstep(0.0, 1.0, p))
	BedArt.draw_glow(self, soil.position + soil.size * where, soil.size.x * 0.85,
		Color(light.r, light.g, light.b, 0.55 * sin(p * PI)))


# --- Mint --------------------------------------------------------------------------------------

## A runner of mint grows out of its pot, puts out leaves, and a new mint rises in the plot it reaches.
func _draw_mint() -> void:
	if not timeline.during(&"mint", time):
		return
	var p := timeline.progress(&"mint", time)
	var index := 0
	for spread in report.spreads:
		var from := view.cell_rect(spread["from"])
		var to := view.cell_rect(spread["to"])
		var player: int = spread["player"]
		var w := to.size.x
		var reach := 1.0
		var grown := 1.0
		var alpha := 1.0
		var lift := 1.0
		if reduced:  # the runner is simply there, then the new mint fades in
			alpha = smoothstep(0.0, 0.3, p) * (1.0 - smoothstep(0.85, 1.0, p))
			grown = smoothstep(0.35, 0.75, p)
		else:
			reach = smoothstep(0.0, 0.62, p)
			grown = smoothstep(0.5, 0.92, p)
			alpha = 1.0 - smoothstep(0.86, 1.0, p)
			lift = 0.55 + 0.45 * (1.0 - pow(1.0 - grown, 3.0))
		var a := from.get_center()
		var b := to.get_center()
		var along := (b - a).normalized()
		var start := a + along * w * 0.34
		var bend := along.orthogonal() * w * (0.28 if index % 2 == 0 else -0.28)
		var control := start.lerp(b, 0.5) + bend
		_draw_runner(start, control, b, reach, w, alpha)
		if grown > 0.0:
			var shown: float = grown if reduced else minf(1.0, grown * 2.0)
			BedArt.draw_contact_shadow(self, b, w * BoardView.POT * lift, shown)
			_draw_piece_tinted(to, Garden.MINT, player, lift, Color(1, 1, 1, shown))
		index += 1


## The runner: a tapering stem along a soft curve, with leaves where it has passed.
func _draw_runner(a: Vector2, control: Vector2, b: Vector2, reach: float, w: float, alpha: float) -> void:
	if alpha <= 0.0 or reach <= 0.0:
		return
	var steps := 18
	var fall := Vector2(w * 0.03, w * 0.05)  # the shadow, down and to the right
	for layer in 3:
		for i in steps:
			var t0 := float(i) / steps
			if t0 >= reach:
				break
			var t1 := minf(float(i + 1) / steps, reach)
			var p0 := _bezier(a, control, b, t0)
			var p1 := _bezier(a, control, b, t1)
			var width := lerpf(w * 0.12, w * 0.055, t0)
			match layer:
				0:
					draw_line(p0 + fall, p1 + fall, Color(SHADOW, 0.22 * alpha), width * 1.2, true)
				1:
					draw_line(p0, p1, Color(STEM, alpha), width, true)
				2:
					var lift := Vector2(-1, -1) * width * 0.18
					draw_line(p0 + lift, p1 + lift, Color(STEM_LIGHT, 0.8 * alpha), width * 0.32, true)
	for i in 4:
		var t := 0.14 + 0.21 * i
		var g := clampf((reach - t) / 0.2, 0.0, 1.0)
		if g <= 0.0:
			continue
		var at := _bezier(a, control, b, t)
		var tangent := (_bezier(a, control, b, t + 0.02) - at).normalized()
		var leaf_way := tangent.rotated(0.7 if i % 2 == 0 else -0.7)
		_draw_leaf(at, leaf_way, w * (0.32 - 0.03 * i) * g, LEAF_DARK, LEAF_LIGHT, alpha)
	if reach < 1.0:  # the growing tip: a small bud
		var tip := _bezier(a, control, b, reach)
		draw_circle(tip, w * 0.05, Color(LEAF_LIGHT, alpha))
		draw_circle(tip + Vector2(-1, -1) * w * 0.015, w * 0.02, Color(PAPER_LIGHT, 0.7 * alpha))


static func _bezier(a: Vector2, control: Vector2, b: Vector2, t: float) -> Vector2:
	var s := 1.0 - t
	return a * s * s + control * 2.0 * s * t + b * t * t


## A painted leaf from its base: the half that faces the sun is lighter, with a darker midrib.
func _draw_leaf(base: Vector2, way: Vector2, length: float, dark: Color, light: Color, alpha: float,
		edged := false) -> void:
	if length < 2.5 or alpha <= 0.01:
		return
	var tip := base + way * length
	var side := way.orthogonal()
	if side.dot(Vector2(-1, -1)) < 0.0:
		side = -side  # side now points toward the light
	var lit := PackedVector2Array()
	var shaded := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var mid := base.lerp(tip, t)
		var bulge := sin(t * PI) * length * 0.27 * (1.0 - 0.3 * t)
		lit.append(mid + side * bulge)
		shaded.append(mid - side * bulge)
	var outline := PackedVector2Array(lit)
	for i in range(7, 0, -1):
		outline.append(shaded[i])
	var fall := Vector2(length * 0.06, length * 0.1)
	var shadow := PackedVector2Array()
	for v in outline:
		shadow.append(v + fall)
	draw_colored_polygon(shadow, Color(SHADOW, 0.2 * alpha))
	draw_colored_polygon(outline, Color(dark, alpha))
	var half := PackedVector2Array(lit)
	for i in range(7, 0, -1):
		half.append(base.lerp(tip, i / 8.0))
	draw_colored_polygon(half, Color(light, alpha))
	if edged:  # a dry leaf: a thin dark edge so it reads on soil and on the pot
		var ring := PackedVector2Array(outline)
		ring.append(outline[0])
		draw_polyline(ring, Color(SHADOW, 0.55 * alpha), 1.0, true)
	draw_line(base, base.lerp(tip, 0.82), Color(dark.darkened(0.35), 0.8 * alpha), maxf(1.0, length * 0.05), true)


# --- Shade -------------------------------------------------------------------------------------

## The brushed shade deepens over each shaded plot, reaching out from the sunflower that casts it,
## then settles back into the bed's own shade. Where a dead sunflower's shade lifts, it fades.
func _draw_shade_falling() -> void:
	var touched := PackedInt32Array()
	if timeline.during(&"shade", time):
		var p := timeline.progress(&"shade", time)
		for c in report.shade_at_start.size():
			if report.shade_at_start[c] == 0:
				continue
			var r := view.cell_rect(c)
			if reduced:
				PlantArt.draw_shade(self, r, 0.75 * sin(p * PI))
			else:
				var reveal := smoothstep(0.0, 0.62, p)
				var strength := 0.9 * (1.0 - smoothstep(0.6, 1.0, p))
				_paint_part("shade", r, _stretched(r, _toward_sunflower(c), reveal), Color(1, 1, 1, strength))
			touched.append(c)
	if timeline.during(&"sunflowers", time):
		var fade := 1.0 - smoothstep(0.0, 0.9, timeline.progress(&"sunflowers", time))
		for c in report.shade_at_start.size():
			if report.shade_at_start[c] == 1 and report.shade_after[c] == 0:
				PlantArt.draw_shade(self, view.cell_rect(c), fade)
				touched.append(c)
	# Shade lies on the soil, under the pots: the plants stand on top of it again.
	var bed := stage_at(time)
	var warned := warnings_at(time)
	for c in touched:
		if bed.kind[c] == Garden.EMPTY or bed.kind[c] == Garden.POND:
			continue
		_draw_piece_tinted(view.cell_rect(c), bed.kind[c], bed.owner[c], 1.0, Color.WHITE)
		if warned.has(c):
			_draw_warning(view.cell_rect(c))


## The bed's own "would wither" mark (as BoardView draws it), for a plant drawn again on top.
func _draw_warning(r: Rect2) -> void:
	var w := r.size.x
	draw_arc(r.get_center(), w * (BoardView.POT + 0.02), 0.0, TAU, 48, Color(BoardView.WARN_RING, 0.9),
		maxf(1.5, w * 0.035), true)
	var at := r.position + r.size * Vector2(0.84, 0.16)
	BedArt.draw_glow(self, at, w * 0.36, Color(1.0, 0.78, 0.2, 0.55))
	PlantArt.draw_warning(self, at, w * 0.16)


## Direction from a shaded cell to one of the sunflowers beside it (zero if none).
func _toward_sunflower(cell: int) -> Vector2:
	var bed := _stages[1]
	for t in bed.config.neighbours(cell):
		if bed.kind[t] == Garden.SUNFLOWER:
			return (view.cell_rect(t).get_center() - view.cell_rect(cell).get_center()).normalized()
	return Vector2.ZERO


## The part of `r` reached so far by something coming from the `toward` side.
static func _stretched(r: Rect2, toward: Vector2, amount: float) -> Rect2:
	if toward == Vector2.ZERO:
		return r
	if absf(toward.x) > absf(toward.y):
		var w := r.size.x * amount
		var x := r.end.x - w if toward.x > 0.0 else r.position.x
		return Rect2(x, r.position.y, w, r.size.y)
	var h := r.size.y * amount
	var y := r.end.y - h if toward.y > 0.0 else r.position.y
	return Rect2(r.position.x, y, r.size.x, h)


func _screen_scale() -> float:
	if is_inside_tree():
		return get_screen_transform().get_scale().abs().x
	return 1.0


## Paints only `part` of a painted surface laid over `whole`, without stretching it.
func _paint_part(surface: String, whole: Rect2, part: Rect2, tint: Color) -> void:
	if part.size.x < 0.5 or part.size.y < 0.5 or tint.a <= 0.0:
		return
	var texture := BedArt.texture(surface, ceili(whole.size.x * _screen_scale() * 1.4))
	var pixels := Vector2(texture.get_width(), texture.get_height())
	var source := Rect2((part.position - whole.position) / whole.size * pixels, part.size / whole.size * pixels)
	draw_texture_rect_region(texture, part, source, tint)


# --- Plants that die ---------------------------------------------------------------------------

## Each plant droops, dries to a grey brown and sinks, while its plot turns to compost and a few
## dry leaves fall. The bed underneath already shows the compost, so fresh soil is laid over it
## and lifted away.
func _draw_dying(dead: Array[Dictionary], phase: StringName) -> void:
	if not timeline.during(phase, time):
		return
	var p := timeline.progress(phase, time)
	for d in dead:
		var c: int = d["cell"]
		var player: int = d["player"]
		var plant: int = d["plant"]
		var r := view.cell_rect(c)
		var w := r.size.x
		var centre := r.get_center()
		var soil_left := 1.0 - smoothstep(0.45, 0.95, p)
		if soil_left > 0.0:
			_paint_part(BedArt.soil_of(c), r, r, Color(1, 1, 1, soil_left))
			if c < report.shade_at_start.size() and report.shade_at_start[c] == 1:
				PlantArt.draw_shade(self, r, soil_left)
		var dry := smoothstep(0.0, 0.55, p)
		var alpha := 1.0 - smoothstep(0.58, 0.97, p)
		var sink := 0.0 if reduced else smoothstep(0.35, 1.0, p)
		var droop := 0.0 if reduced else smoothstep(0.05, 0.6, p)
		var lean := -1.0 if (c + plant) % 2 == 0 else 1.0
		var pot_r := w * BoardView.POT
		var shrink := 1.0 - 0.16 * sink
		var at := centre + Vector2(0.0, w * 0.06 * sink)
		BedArt.draw_contact_shadow(self, centre, pot_r, alpha)
		var dull := Color(1.0 - 0.12 * dry, 1.0 - 0.15 * dry, 1.0 - 0.2 * dry, alpha)
		_stamp("pot_%d" % clampi(player, 0, 1), at, pot_r * PlantArt.POT_SPAN * shrink, dull)
		# The plant bends from its base, toward one side, and settles lower.
		var shape := _plant_shape(plant, player)
		var side := w * BoardView.PLANT * PlantArt.PLANT_SPAN
		var base := at + Vector2(0.0, w * 0.2 * shrink)
		draw_set_transform(base, lean * 0.55 * droop, Vector2(shrink, shrink * (1.0 - 0.14 * droop)))
		var local := Vector2(0.0, -w * 0.2)
		_stamp(shape, local, side, Color(1, 1, 1, alpha))
		if dry > 0.0:
			_stamp_dry(shape, local, side, Color(1, 1, 1, alpha * dry))
		draw_set_transform(Vector2.ZERO)
		if not reduced:
			_draw_falling_leaves(c, centre, w, p)


## Four dry leaves drift down from the plant, turning as they fall.
func _draw_falling_leaves(cell: int, centre: Vector2, w: float, p: float) -> void:
	for i in 4:
		var k := (p - 0.14 - 0.12 * i) / 0.5
		if k <= 0.0 or k >= 1.0:
			continue
		var h := fmod(cell * 0.618 + i * 0.371, 1.0)
		var x := (h - 0.5) * w * 0.8 + sin(k * 4.5 + i * 1.3) * w * 0.07
		var at := centre + Vector2(x, -w * 0.16 + k * w * 0.46)
		var way := Vector2.from_angle(k * 3.2 + i * 1.9 + h * 2.0)
		var length := w * (0.17 + 0.04 * (i % 2))
		var colour: Color = DRY_LEAVES[i % DRY_LEAVES.size()]
		_draw_leaf(at - way * length * 0.5, way, length, colour.darkened(0.22), colour.lightened(0.12),
			sin(k * PI) * 0.95, true)


# --- Safe seeds and reasons --------------------------------------------------------------------

## A seed on compost skips this check: a soft green halo and a small "Safe" tag.
func _draw_safe() -> void:
	if time < timeline.begin(&"shade") or time >= timeline.begin(&"score"):
		return
	var fade := smoothstep(0.0, 0.16, time - timeline.begin(&"shade"))
	for c in report.protected_cells:
		var k := stage_at(time).kind[c]
		if k in [Garden.SUNFLOWER, Garden.ROSE, Garden.FERN, Garden.LETTUCE]:
			var r := view.cell_rect(c)
			var radius := r.size.x * (BoardView.POT + 0.06)
			draw_arc(r.get_center(), radius, 0.0, TAU, 48, Color(LEAF_LIGHT, 0.4 * fade), r.size.x * 0.09, true)
			draw_arc(r.get_center(), radius, 0.0, TAU, 48, Color(Palette.GREEN, 0.9 * fade),
				maxf(1.5, r.size.x * 0.03), true)
			_draw_tag(r, Strings.t("season.safe"), Palette.GREEN, fade)


## Why each plant dies, in small brown italics on a paper tag: from the first warning until the
## points are on their way.
func _draw_reasons() -> void:
	var from := timeline.begin(&"shade")
	var until := timeline.begin(&"score") + 0.15
	if time < from or time >= until:
		return
	var fade := smoothstep(0.0, 0.16, time - from) * (1.0 - smoothstep(until - 0.2, until, time))
	for d in report.all_withered():
		_draw_tag(view.cell_rect(d["cell"]), Strings.t(REASON_KEYS[d["reason"]]), DRY_INK, fade)


func _draw_tag(cell: Rect2, text: String, ink: Color, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var font := Type.italic(600)
	var font_size := int(clampf(cell.size.x * 0.27, 11.0, 15.0))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 10.0
	var height := font_size + 4.0
	var box := Rect2(cell.get_center().x - width * 0.5, cell.end.y - height * 0.72, width, height)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PAPER_LIGHT, 0.97 * alpha)
	style.border_color = Color(PAPER_EDGE, alpha)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.corner_detail = 4
	style.anti_aliasing = true
	style.shadow_color = Color(SHADOW, 0.28 * alpha)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0.5, 1.5)
	draw_style_box(style, box)
	draw_string(font, Vector2(box.position.x, box.position.y + font_size * 0.92), text,
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, Color(ink, alpha))


# --- Points ------------------------------------------------------------------------------------

## While the points go out the bed falls back a little, and each plant that scored stands in a
## soft warm light as its points leave it.
func _draw_bloom() -> void:
	if not timeline.during(&"score", time):
		return
	var p := timeline.progress(&"score", time)
	var strength := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.82, 1.0, p))
	draw_rect(view.soil_rect(), Color(SHADOW, 0.2 * strength))
	for landing in timeline.landings:
		var depart: float = landing["depart"]
		if time < depart:
			continue
		var r := view.cell_rect(landing["cell"])
		var age := clampf((time - depart) / 0.6, 0.0, 1.0)
		var light: float = 0.45 if reduced else 0.35 + 0.5 * sin(age * PI)
		Shine.glow(self, r.get_center(), r.size.x * 0.78, Color(1.0, 0.82, 0.38, light * strength))
		BedArt.draw_contact_shadow(self, r.get_center(), r.size.x * BoardView.POT, strength * 0.8)
		_draw_piece_tinted(r, landing["plant"], landing["player"], 1.0, Color(1, 1, 1, strength))


## Each plant's points rise from it as small gold figures, then travel to its gardener's score.
func _draw_scores() -> void:
	for landing in timeline.landings:
		var depart: float = landing["depart"]
		var arrive: float = landing["arrive"]
		if time < depart or time >= arrive:
			continue
		var r := view.cell_rect(landing["cell"])
		var w := r.size.x
		var player: int = landing["player"]
		var age := clampf((time - depart) / (arrive - depart), 0.0, 1.0)
		var start := r.get_center() + Vector2(0.0, -w * 0.08)
		var font_size := clampf(w * 0.5, 18.0, 24.0)
		var text := "+%d" % landing["points"]
		if reduced:  # no flight: the figure shows above its plant and fades
			var still := smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.75, 1.0, age))
			_draw_figure(start + Vector2(0.0, -w * 0.32), text, font_size, still)
			continue
		var goal := _tally_centre(player) if show_tally else Vector2(start.x, _header().get_center().y)
		var top := start + Vector2(0.0, -w * 0.5)
		var at := start
		var lift := 1.0
		var shown := 1.0
		if age < 0.32:
			var k := age / 0.32
			at = start.lerp(top, 1.0 - pow(1.0 - k, 2.0))
			lift = lerpf(0.7, 1.0, k)
			shown = smoothstep(0.0, 0.6, k)
		else:
			var k := smoothstep(0.0, 1.0, (age - 0.32) / 0.68)
			var bend := top.lerp(goal, 0.35) + Vector2(0.0, -w * 0.45)
			at = _bezier(top, bend, goal, k)
			lift = lerpf(1.0, 0.72, k)
			shown = 1.0 - smoothstep(0.85, 1.0, k)
		_draw_figure(at, text, font_size * lift, shown)


## A small gold serif figure with a soft glow behind it and a thin warm-dark edge, so it reads on
## soil, on plants and on paper.
func _draw_figure(at: Vector2, text: String, font_size: float, alpha: float) -> void:
	if alpha <= 0.0 or font_size < 4.0:
		return
	var font := Type.serif(800)
	var px := int(font_size)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	Shine.glow(self, at, font_size * 1.1, Color(1.0, 0.8, 0.32, 0.5 * alpha))
	var base := Vector2(at.x - width * 0.5, at.y + font_size * 0.34)
	draw_string(font, base + Vector2(0.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(SHADOW, 0.35 * alpha))
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(3, int(px / 4.0)),
		Color(GOLD_EDGE, alpha))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(GOLD_FILL, alpha))


func _board() -> Rect2:
	var n := report.before.config.cell_count()
	return view.cell_rect(0).merge(view.cell_rect(n - 1))


## The top edge of the wooden rail, in the view's coordinates.
func _bed_top() -> float:
	var soil := view.soil_rect()
	return soil.position.y - BedArt.rail_width(soil.size.x)


## The strip above the bed, or along its top when there is no room above.
func _header() -> Rect2:
	var board := _board()
	var top := _bed_top()
	# A screen that counts the scores itself has its own header just above the bed view, so the
	# caption stays inside the view's own gap when that is tall enough to read in.
	if not show_tally and board.position.y >= 26.0:
		if top >= 26.0:
			var height := minf(HEADER, top)
			return Rect2(board.position.x, top - height, board.size.x, height - 2.0)
		var over := minf(HEADER, board.position.y)
		return Rect2(board.position.x, board.position.y - over, board.size.x, over - 2.0)
	var above := view.get_global_rect().position.y
	if above + top >= HEADER:
		return Rect2(board.position.x, top - HEADER, board.size.x, HEADER - 4.0)
	if above + board.position.y >= HEADER:  # across the rail
		return Rect2(board.position.x, board.position.y - HEADER, board.size.x, HEADER - 4.0)
	return Rect2(board.position.x, board.position.y, board.size.x, HEADER - 4.0)


func _tally_centre(player: int) -> Vector2:
	var strip := _header()
	var x := strip.position.x + 22.0 if player == 0 else strip.end.x - 22.0
	return Vector2(x, strip.get_center().y)


# --- The ribbon --------------------------------------------------------------------------------

## The name of each step, set in the season's ink on a soft paper ribbon, with each gardener's
## score at either end.
func _draw_header() -> void:
	var strip := _header()
	var font := Type.serif(600)
	var height := minf(strip.size.y, 34.0)
	var font_size := int(clampf(height * 0.6, 16.0, 21.0))
	var widest := 0.0
	for words in _all_captions():
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var room := strip.size.x - (2.0 * 64.0 if show_tally else 2.0 * 30.0)
	var width := minf(room, widest + 44.0)
	var band := Rect2(strip.get_center().x - width * 0.5, strip.get_center().y - height * 0.5, width, height)
	_draw_ribbon(band)
	var words := caption_at(time)
	var shown := smoothstep(0.0, 0.14, time - _caption_since(time))
	var ink := Palette.season_ink(report.season % 4)
	draw_string(font, Vector2(band.position.x, band.get_center().y + font_size * 0.33), words,
		HORIZONTAL_ALIGNMENT_CENTER, band.size.x, font_size, Color(ink, shown))
	if not show_tally:
		return
	var landed := timeline.landed(time)
	for player in 2:
		var centre := _tally_centre(player)
		var pulse := 0.0
		for landing in timeline.landings:
			if landing["player"] != player:
				continue
			var since: float = time - float(landing["arrive"])
			if since >= 0.0 and since < 0.35:
				pulse = maxf(pulse, 1.0 - since / 0.35)
		if pulse > 0.0:
			BedArt.draw_glow(self, centre, 30.0, Color(1.0, 0.82, 0.38, 0.7 * pulse))
		_draw_tally(centre, str(report.score_before[player] + landed[player]), player, 17.0)


func _all_captions() -> PackedStringArray:
	var out := PackedStringArray()
	for phase in Timeline.ORDER:
		if timeline.length(phase) > 0.0:
			var words := caption_at(timeline.begin(phase))
			if not out.has(words):
				out.append(words)
	return out


## A paper ribbon: a band with a soft shadow and light along its top, and two folded tails.
func _draw_ribbon(band: Rect2) -> void:
	var h := band.size.y
	var tail := h * 0.7
	var drop := h * 0.2
	for side: float in [-1.0, 1.0]:
		var edge := band.position.x if side < 0.0 else band.end.x
		var inner := edge - side * 6.0
		var outer := edge + side * tail
		var top := band.position.y + drop
		var bottom := band.end.y + drop
		var notch := outer - side * h * 0.28
		var shape := PackedVector2Array([Vector2(inner, top), Vector2(outer, top),
			Vector2(notch, (top + bottom) * 0.5), Vector2(outer, bottom), Vector2(inner, bottom)])
		var shadow := PackedVector2Array()
		for v in shape:
			shadow.append(v + Vector2(1.0, 2.0))
		draw_colored_polygon(shadow, Color(SHADOW, 0.12))
		draw_colored_polygon(shape, PAPER_FOLD)
		draw_polyline(PackedVector2Array([shape[1], shape[2], shape[3]]), Color(PAPER_EDGE, 0.8), 1.0, true)
		# The fold where the tail turns behind the band.
		draw_colored_polygon(PackedVector2Array([Vector2(edge, band.end.y), Vector2(edge, bottom),
			Vector2(inner, bottom)]), Color(PAPER_EDGE, 0.95))
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.CARD
	style.border_color = PAPER_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.anti_aliasing = true
	style.shadow_color = Color(SHADOW, 0.16)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0.0, 2.5)
	draw_style_box(style, band)
	# Light from the upper left along the top of the paper.
	var inside := band.grow(-1.0)
	draw_polygon(PackedVector2Array([inside.position, Vector2(inside.end.x, inside.position.y),
		Vector2(inside.end.x, inside.get_center().y), Vector2(inside.position.x, inside.get_center().y)]),
		PackedColorArray([Color(PAPER_LIGHT, 0.9), Color(PAPER_LIGHT, 0.35), Color(PAPER_LIGHT, 0.0),
			Color(PAPER_LIGHT, 0.0)]))
	# A fine rule inset along the band, as on a printed label.
	draw_rect(band.grow(-3.5), Color(PAPER_EDGE, 0.55), false, 1.0)


## A gardener's score on their own pot: navy for the dark pots, cream for the light.
func _draw_tally(at: Vector2, text: String, player: int, radius: float) -> void:
	BedArt.draw_contact_shadow(self, at, radius, 0.8)
	PlantArt.draw_pot(self, at, radius, player)
	var font := Type.serif(700)
	var font_size := int(radius * (1.35 if text.length() < 3 else 1.1))
	draw_string(font, at + Vector2(-radius, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0, font_size, Palette.DAY if player == 0 else Palette.INK)


# --- Pictures ----------------------------------------------------------------------------------

func _draw_piece_tinted(cell: Rect2, plant: int, player: int, grown: float, tint: Color) -> void:
	if tint.a <= 0.0:
		return
	var at := cell.get_center()
	_stamp("pot_%d" % clampi(player, 0, 1), at, cell.size.x * BoardView.POT * PlantArt.POT_SPAN * grown, tint)
	_stamp(_plant_shape(plant, player), at, cell.size.x * BoardView.PLANT * PlantArt.PLANT_SPAN * grown, tint)


static func _plant_shape(plant: int, player: int) -> String:
	return "%s_%d" % [Garden.NAMES[plant], clampi(player, 0, 1)]


func _texture_size(side: float) -> int:
	return clampi(ceili(side * _screen_scale() / PlantArt.SIZE_STEP) * PlantArt.SIZE_STEP,
		PlantArt.SIZE_STEP * 2, PlantArt.MAX_SIZE)


func _stamp(shape: String, at: Vector2, side: float, tint: Color) -> void:
	if side < 1.0 or tint.a <= 0.0:
		return
	draw_texture_rect(PlantArt.texture(shape, _texture_size(side)),
		Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, tint)


func _stamp_dry(shape: String, at: Vector2, side: float, tint: Color) -> void:
	if side < 1.0 or tint.a <= 0.0:
		return
	draw_texture_rect(dried(shape, _texture_size(side)),
		Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, tint)


## A plant's picture dried out: every colour turned to a grey brown of the same lightness.
## Made once for each shape and size.
static func dried(shape: String, pixels: int) -> Texture2D:
	var key := "%s@%d" % [shape, pixels]
	if not _dry.has(key):
		var image := PlantArt.rasterise(shape, pixels)
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a <= 0.0:
					continue
				var light := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
				var tone := DRY_TONE * (0.5 + 0.75 * light)
				image.set_pixel(x, y, Color(lerpf(c.r, tone.r, 0.88), lerpf(c.g, tone.g, 0.88),
					lerpf(c.b, tone.b, 0.88), c.a))
		image.fix_alpha_edges()
		_dry[key] = ImageTexture.create_from_image(image)
	return _dry[key]
