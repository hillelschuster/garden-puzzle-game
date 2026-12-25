extends Control
## Everything that moves during a season turn, drawn on top of a BoardView. The bed underneath is
## the BoardView showing stage_at(time); this adds creeping mint, falling shade, withering plants,
## reasons, flying scores and the tally. A tap on the bed skips.

signal tapped

const Timeline := preload("res://season_turn/season_timeline.gd")
const HEADER := 44.0
const REASON_KEYS := {
	Garden.Reason.SHADED: "season.reason_shaded",
	Garden.Reason.NO_SHADE: "season.reason_no_shade",
	Garden.Reason.MINT: "season.reason_mint",
	Garden.Reason.NO_HIVE: "season.reason_no_hive",
}

var view: BoardView
var report: SeasonReport
var timeline: Timeline
var reduced := false     ## no movement: things appear and fade where they are
var show_tally := true
var time := 0.0
var _stages: Array[GardenState] = []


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


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit()


func _draw() -> void:
	if report == null:
		return
	_draw_turning_page()
	_draw_safe()
	_draw_mint()
	_draw_shade_falling()
	_draw_dying(report.withered_sunflowers, &"sunflowers")
	_draw_dying(report.withered, &"wither")
	_draw_bloom()
	_draw_scores()
	_draw_reasons()
	_draw_header()


## The season's ink washes over the bed and its frame as the turn begins.
func _draw_turning_page() -> void:
	if not timeline.during(&"intro", time):
		return
	var strength := sin(timeline.progress(&"intro", time) * PI)
	var ink := Palette.season_ink(report.season % 4)
	var bed := _board().grow(BoardView.FRAME)
	draw_rect(bed, Color(ink, 0.16 * strength))
	draw_rect(bed, Color(ink, strength), false, 1.0 + 3.0 * strength)


func _draw_mint() -> void:
	if not timeline.during(&"mint", time):
		return
	var p := timeline.progress(&"mint", time)
	for spread in report.spreads:
		var from := view.cell_rect(spread["from"])
		var to := view.cell_rect(spread["to"])
		var player: int = spread["player"]
		var grown := 1.0
		var reach := 1.0  # with reduced motion the vine is simply there, showing where it came from
		if not reduced:
			reach = smoothstep(0.0, 0.6, p)
			grown = smoothstep(0.45, 1.0, p)
		var tip := from.get_center().lerp(to.get_center(), reach)
		draw_line(from.get_center(), tip, Palette.GREEN, from.size.x * 0.16, true)
		for i in 3:
			var along := (i + 1) / 4.0
			if along <= reach:
				var leaf := from.get_center().lerp(to.get_center(), along)
				var side := (to.get_center() - from.get_center()).orthogonal().normalized()
				draw_circle(leaf + side * from.size.x * (0.12 if i % 2 == 0 else -0.12),
					from.size.x * 0.09, Palette.LEAF)
		if grown > 0.0:
			_draw_piece(to, Garden.MINT, player, grown)
		draw_rect(to, Palette.GREEN, false, 3.0)


func _draw_shade_falling() -> void:
	var p := timeline.progress(&"shade", time)
	if timeline.during(&"shade", time):
		for c in report.shade_at_start.size():
			if report.shade_at_start[c] == 0:
				continue
			var r := view.cell_rect(c)
			if reduced:
				draw_rect(r, Color(Palette.SHADE, 0.4 * sin(p * PI)))
			else:
				# The shadow stretches out from the sunflower that casts it.
				draw_rect(_stretched(r, _toward_sunflower(c), smoothstep(0.0, 0.7, p)),
					Color(Palette.SHADE, 0.45 * (1.0 - smoothstep(0.7, 1.0, p) * 0.7)))
	# Where a withered sunflower's shade lifts.
	if timeline.during(&"sunflowers", time):
		var fade := 0.4 * (1.0 - timeline.progress(&"sunflowers", time))
		for c in report.shade_at_start.size():
			if report.shade_at_start[c] == 1 and report.shade_after[c] == 0:
				draw_rect(view.cell_rect(c), Color(Palette.SHADE, fade))


## Direction from a shaded cell to one of the sunflowers beside it (zero if none).
func _toward_sunflower(cell: int) -> Vector2:
	var bed := _stages[1]
	for t in bed.config.neighbours(cell):
		if bed.kind[t] == Garden.SUNFLOWER:
			return (view.cell_rect(t).get_center() - view.cell_rect(cell).get_center()).normalized()
	return Vector2.ZERO


static func _stretched(r: Rect2, toward: Vector2, amount: float) -> Rect2:
	if absf(toward.x) > absf(toward.y):
		var w := r.size.x * amount
		var x := r.end.x - w if toward.x > 0.0 else r.position.x
		return Rect2(x, r.position.y, w, r.size.y)
	var h := r.size.y * amount
	var y := r.end.y - h if toward.y > 0.0 else r.position.y
	return Rect2(r.position.x, y, r.size.x, h)


## The bed underneath already shows the plot as compost, so the plant is drawn drooping on top.
func _draw_dying(dead: Array[Dictionary], phase: StringName) -> void:
	if not timeline.during(phase, time):
		return
	var p := timeline.progress(phase, time)
	for d in dead:
		var r := view.cell_rect(d["cell"])
		var shrink := 1.0 if reduced else 1.0 - 0.65 * smoothstep(0.25, 1.0, p)
		var tilt := 0.0 if reduced else 0.9 * smoothstep(0.0, 0.8, p)
		var sag := Vector2.ZERO if reduced else Vector2(0.0, r.size.y * 0.18 * p)
		draw_set_transform(r.get_center() + sag, tilt, Vector2(shrink, shrink))
		PlantArt.draw_pot(self, Vector2.ZERO, r.size.x * 0.43, d["player"])
		PlantArt.draw_plant(self, d["plant"], Vector2.ZERO, r.size.x * 0.28, d["player"])
		draw_circle(Vector2.ZERO, r.size.x * 0.43, Color(Color8(128, 96, 62), 0.75 * p))
		draw_set_transform(Vector2.ZERO)
		draw_rect(r, Color(Palette.TERRA, 1.0 - p * 0.5), false, 3.0)


func _draw_safe() -> void:
	if time < timeline.begin(&"shade") or time >= timeline.begin(&"score"):
		return
	for c in report.protected_cells:
		var k := stage_at(time).kind[c]
		if k in [Garden.SUNFLOWER, Garden.ROSE, Garden.FERN, Garden.LETTUCE]:
			var r := view.cell_rect(c)
			draw_arc(r.get_center(), r.size.x * 0.47, 0.0, TAU, 40, Palette.GREEN, 3.0, true)
			_draw_tag(r, Strings.t("season.safe"), Palette.GREEN)


## Why each plant withers: shown from the first warning until the scores are on their way.
func _draw_reasons() -> void:
	if time < timeline.begin(&"shade") or time >= timeline.begin(&"score") + 0.35:
		return
	for d in report.all_withered():
		_draw_tag(view.cell_rect(d["cell"]), Strings.t(REASON_KEYS[d["reason"]]), Palette.TERRA)


func _draw_tag(cell: Rect2, text: String, colour: Color) -> void:
	var font := Type.sans_bold()
	var font_size := int(clampf(cell.size.x * 0.21, 10.0, 16.0))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 6.0
	var box := Rect2(cell.get_center().x - width * 0.5, cell.end.y - font_size - 2.0, width, font_size + 4.0)
	draw_rect(box, colour)
	draw_string(font, Vector2(box.position.x, box.position.y + font_size), text,
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, Palette.CARD)


## While the points go out the bed falls back a little and every plant that scored stands lit.
func _draw_bloom() -> void:
	if not timeline.during(&"score", time):
		return
	var p := timeline.progress(&"score", time)
	var strength := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.82, 1.0, p))
	draw_rect(_board().grow(BoardView.FRAME), Color(Palette.NIGHT, 0.24 * strength))
	for landing in timeline.landings:
		var depart: float = landing["depart"]
		if time < depart:
			continue
		var r := view.cell_rect(landing["cell"])
		var age := clampf((time - depart) / 0.55, 0.0, 1.0)
		Shine.glow(self, r.get_center(), r.size.x * (0.92 if reduced else 0.8 + 0.25 * sin(age * PI)),
			Color(Shine.GOLD, 0.95 * strength))
		var grown := 1.0 if reduced else 1.0 + 0.2 * sin(age * PI)
		_draw_piece(r, landing["plant"], landing["player"], grown)
		draw_arc(r.get_center(), r.size.x * 0.49 * grown, 0.0, TAU, 40, Color(Shine.WARM, strength), 2.0, true)
		if reduced or age >= 1.0:
			continue
		for i in 4:
			var way := Vector2.from_angle(TAU * i / 4.0 - 0.8 + age)
			var side := r.size.x * (0.52 if i % 2 == 0 else 0.34) * sin(clampf(age * 1.3 - i * 0.08, 0.0, 1.0) * PI)
			var at := r.get_center() + way * r.size.x * (0.44 + 0.22 * age)
			Shine.spark(self, at, side, Shine.GOLD)
			Shine.spark(self, at, side * 0.55, Color.WHITE)


func _draw_scores() -> void:
	for landing in timeline.landings:
		var depart: float = landing["depart"]
		var arrive: float = landing["arrive"]
		if time < depart or time >= arrive + 0.15:
			continue
		var r := view.cell_rect(landing["cell"])
		var player: int = landing["player"]
		var age := clampf((time - depart) / (arrive - depart), 0.0, 1.0)
		if time >= arrive:
			continue
		var at := r.get_center()
		if not reduced:
			var goal := _tally_centre(player) if show_tally else Vector2(at.x, _board().position.y - HEADER * 0.5)
			at = at.lerp(goal, smoothstep(0.15, 1.0, age))
		_draw_points(at, "+%d" % landing["points"], player, clampf(r.size.x * 0.24, 11.0, 18.0))


func _draw_points(at: Vector2, text: String, player: int, radius: float) -> void:
	PlantArt.draw_pot(self, at, radius, player)
	var font := Type.serif(700)
	var font_size := int(radius * (1.35 if text.length() < 3 else 1.1))
	draw_string(font, at + Vector2(-radius, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0, font_size, Palette.DAY if player == 0 else Palette.INK)


func _board() -> Rect2:
	var n := report.before.config.cell_count()
	return view.cell_rect(0).merge(view.cell_rect(n - 1))


## The strip above the bed, or along its top when there is no room above.
func _header() -> Rect2:
	var board := _board()
	var gap := BoardView.FRAME
	# A screen that counts the scores itself has its own header just above the bed view, so the
	# caption stays inside the view's own gap when that is tall enough to read in.
	if not show_tally and board.position.y >= 26.0:
		var height := minf(HEADER, board.position.y)
		return Rect2(board.position.x, board.position.y - height, board.size.x, height - gap)
	var room := view.get_global_rect().position.y + board.position.y >= HEADER
	if room:
		return Rect2(board.position.x, board.position.y - HEADER, board.size.x, HEADER - gap)
	return Rect2(board.position.x, board.position.y, board.size.x, HEADER - 4.0)


func _tally_centre(player: int) -> Vector2:
	var strip := _header()
	var x := strip.position.x + 24.0 if player == 0 else strip.end.x - 24.0
	return Vector2(x, strip.get_center().y)


## The caption, set like a running head: words in the season's ink between two short rules.
func _draw_header() -> void:
	var strip := _header()
	draw_rect(strip, Palette.PAPER)
	var font := Type.serif(600)
	var words := caption_at(time)
	var font_size := int(clampf(strip.size.y * 0.72, 17.0, 24.0))
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var middle := strip.get_center()
	var ink := Palette.season_ink(report.season % 4)
	draw_string(font, Vector2(strip.position.x, middle.y + font_size * 0.32), words,
		HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, font_size, ink)
	var reach := minf(44.0, strip.size.x * 0.5 - width * 0.5 - (56.0 if show_tally else 8.0))
	if reach > 8.0:
		for side in [-1.0, 1.0]:
			var from: float = middle.x + side * (width * 0.5 + 10.0)
			draw_line(Vector2(from, middle.y), Vector2(from + side * reach, middle.y), Color(ink, 0.5), 1.0)
	if not show_tally:
		return
	var landed := timeline.landed(time)
	for player in 2:
		_draw_points(_tally_centre(player), str(report.score_before[player] + landed[player]), player, 17.0)


func _draw_piece(cell: Rect2, plant: int, player: int, grown: float) -> void:
	draw_set_transform(cell.get_center(), 0.0, Vector2(grown, grown))
	PlantArt.draw_pot(self, Vector2.ZERO, cell.size.x * 0.43, player)
	PlantArt.draw_plant(self, plant, Vector2.ZERO, cell.size.x * 0.28, player)
	draw_set_transform(Vector2.ZERO)
