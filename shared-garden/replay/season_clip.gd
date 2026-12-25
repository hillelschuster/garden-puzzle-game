extends Node
## The season clip: about ten seconds of the bed changing over the year, as a looping GIF.
## plan() says which moments are shown and for how long; make() draws them off screen with the
## same board and season turn as the game, then writes the GIF on a thread.

signal progressed(part: float)

const Steps := preload("res://replay/replay_steps.gd")
const Gif := preload("res://replay/gif_writer.gd")
const Timeline := preload("res://season_turn/season_timeline.gd")
const SIZE := Vector2i(400, 560)
const TOTAL := 1000      ## hundredths of a second
const SHORTEST := 6
const DRAWING := 0.5     ## share of the progress bar taken by drawing, the rest is writing

var _thread: Thread
var _cancelled := false
var _written := 0
var _header: MatchHeader
var _banner: Label
var _view: BoardView


## Moments in order: {step, at, length}. `step` indexes Steps.build(record); `at` is a time
## inside that season turn, or -1 for the step as it stands; `length` is in hundredths.
static func plan(record: MatchRecord) -> Array[Dictionary]:
	var steps := Steps.build(record)
	var out: Array[Dictionary] = [{"step": 0, "at": -1.0, "length": 50}]
	for i in range(1, steps.size()):
		var step := steps[i]
		if step["kind"] == Steps.PLANT:
			out.append({"step": i, "at": -1.0, "length": 18})
			continue
		var report: SeasonReport = step["report"]
		var timeline := Timeline.new(report)
		if not report.spreads.is_empty():
			out.append({"step": i, "at": _moment(timeline, &"mint", 0.55), "length": 35})
		if not report.withered.is_empty():
			out.append({"step": i, "at": _moment(timeline, &"wither", 0.25), "length": 55})
		elif not report.withered_sunflowers.is_empty():
			out.append({"step": i, "at": _moment(timeline, &"sunflowers", 0.25), "length": 55})
		if not report.scored.is_empty():
			out.append({"step": i, "at": _moment(timeline, &"score", 0.55), "length": 35})
		out.append({"step": i, "at": -1.0, "length": 45})
	out[out.size() - 1]["length"] = 170  # time to read who won
	_fit(out)
	return out


static func _moment(timeline: Timeline, phase: StringName, part: float) -> float:
	return timeline.begin(phase) + timeline.length(phase) * part


## Shortens everything alike until the whole clip lasts TOTAL.
static func _fit(shots: Array[Dictionary]) -> void:
	var sum := 0
	for shot in shots:
		sum += shot["length"]
	if sum <= TOTAL:
		return
	var fitted := 0
	for shot in shots:
		shot["length"] = maxi(SHORTEST, roundi(shot["length"] * float(TOTAL) / sum))
		fitted += shot["length"]
	var last := shots[shots.size() - 1]
	last["length"] = maxi(SHORTEST, last["length"] + TOTAL - fitted)


## The GIF file's bytes; empty if this device cannot draw (no screen) or the clip was dropped.
func make(record: MatchRecord) -> PackedByteArray:
	if DisplayServer.get_name() == "headless":
		return PackedByteArray()
	var shots := plan(record)
	var pictures := await draw_pictures(record, shots)
	if pictures.size() != shots.size():
		return PackedByteArray()
	_written = 0
	_thread = Thread.new()
	_thread.start(write.bind(pictures, shots))
	while _thread.is_alive():
		progressed.emit(DRAWING + (1.0 - DRAWING) * _written / shots.size())
		await get_tree().process_frame
	var bytes: PackedByteArray = _thread.wait_to_finish()
	_thread = null
	return bytes


## Turns drawn pictures into the file. Touches no node, so it can run on a thread.
func write(pictures: Array[Image], shots: Array[Dictionary]) -> PackedByteArray:
	var writer := Gif.new()
	var samples: Array[Image] = []
	for i in 5:
		samples.append(pictures[(pictures.size() - 1) * i / 4])
	writer.start(pictures[0].get_width(), pictures[0].get_height(), samples)
	for i in pictures.size():
		if _cancelled:
			return PackedByteArray()
		writer.add_frame(pictures[i], shots[i]["length"])
		_written = i + 1
	return writer.finish()


## One picture for each moment of the plan, drawn in a viewport of its own.
func draw_pictures(record: MatchRecord, shots: Array[Dictionary]) -> Array[Image]:
	var steps := Steps.build(record)
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_build_page(viewport, record)
	var animator := SeasonAnimator.new()
	animator.show_tally = false
	viewport.add_child(animator)
	var turning := -1  # the season step the animator's drawing belongs to
	var pictures: Array[Image] = []
	for n in shots.size():
		var shot := shots[n]
		var index: int = shot["step"]
		if turning >= 0 and (turning != index or shot["at"] < 0.0):
			animator.queue_free()  # takes its drawing off the bed
			animator = SeasonAnimator.new()
			animator.show_tally = false
			viewport.add_child(animator)
			turning = -1
		_show(record, steps, index, shot["at"], animator)
		if shot["at"] >= 0.0:
			turning = index
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := viewport.get_texture().get_image()
		if picture == null or picture.is_empty():
			break
		picture.convert(Image.FORMAT_RGBA8)
		pictures.append(picture)
		progressed.emit(DRAWING * pictures.size() / shots.size())
	viewport.queue_free()
	return pictures


## Sets the page to one moment.
func _show(record: MatchRecord, steps: Array[Dictionary], index: int, at: float, animator: SeasonAnimator) -> void:
	var step := steps[index]
	var state: GardenState = step["state"]
	var config := state.config
	var season := mini(step["season"], config.seasons - 1)
	var score := state.score
	var highlight := PackedInt32Array()
	var words := Strings.t("replay.clip_start")
	match step["kind"]:
		Steps.PLANT:
			if step["cell"] < 0:
				words = Strings.t("replay.clip_passes")
			else:
				highlight.append(step["cell"])
				words = Strings.t("replay.clip_planted",
					{"name": clip_name(record.seats, step["player"]), "plant": BoardText.plant_name(step["plant"])})
		Steps.SEASON:
			var report: SeasonReport = step["report"]
			if index == steps.size() - 1 and report.after.is_over():
				words = win_line(record.seats, report.after.winner())
			else:
				words = Strings.t("replay.clip_season", {"season": report.season + 1})
			if at >= 0.0:
				var landed := Timeline.new(report).landed(at)
				score = PackedInt32Array([report.score_before[0] + landed[0], report.score_before[1] + landed[1]])

	var turns: Array[int] = []
	for i in config.plantings_per_season():
		turns.append(state.player_at(season, i))
	_header.title = Strings.t("board.season", {"season": season + 1, "total": config.seasons})
	_header.turns = turns
	_header.done = step["done"]
	for p in 2:
		_header.names[p] = clip_name(record.seats, p)
		_header.score[p] = score[p]
	_header.queue_redraw()
	_banner.text = words
	_view.set_warnings(PackedInt32Array())
	_view.set_highlight(highlight)
	if at >= 0.0:
		animator.seek(_view, step["report"], at)
	else:
		_view.show_state(state)


func _build_page(viewport: SubViewport, record: MatchRecord) -> void:
	var page := Control.new()
	page.size = Vector2(SIZE)
	page.theme = UiTheme.build()
	viewport.add_child(page)
	var paper := ColorRect.new()
	paper.color = Palette.PAPER
	paper.size = page.size
	page.add_child(paper)

	_header = MatchHeader.new()
	_header.position = Vector2(8, 10)
	_header.size = Vector2(SIZE.x - 16, 62)
	page.add_child(_header)

	# The season turn draws its own caption in this strip, on top of this one.
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", _flat(Palette.CARD))
	strip.position = Vector2(8, 84)
	strip.size = Vector2(SIZE.x - 16, 40)
	page.add_child(strip)
	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.clip_text = true
	_banner.add_theme_font_size_override("font_size", 18)
	strip.add_child(_banner)

	_view = BoardView.new()
	_view.position = Vector2(8, 128)
	_view.size = Vector2(SIZE.x - 16, SIZE.x - 16)
	_view.show_state(record.start_state())
	page.add_child(_view)

	var title := Label.new()
	title.text = Strings.t("replay.clip_title")
	title.theme_type_variation = &"Heading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(8, 520)
	title.size = Vector2(SIZE.x - 16, 32)
	page.add_child(title)


static func _flat(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	return box


## The clip goes to someone else, so nobody in it is "You": pots, or the neighbour's name.
static func clip_name(seats: Array, player: int) -> String:
	var seat: Dictionary = seats[player]
	if seat.has("name"):
		return str(seat["name"])
	if seat.get("type", "human") == "bot":
		return Strings.t("neighbours." + str(seat.get("id", "beginner")))
	return Strings.t("board.dark_pots" if player == 0 else "board.light_pots")


static func win_line(seats: Array, winner: int) -> String:
	var seat: Dictionary = seats[winner]
	var pots: bool = not seat.has("name") and seat.get("type", "human") != "bot"
	return Strings.t("board.win_pots" if pots else "board.win_other", {"name": clip_name(seats, winner)})


func _exit_tree() -> void:
	_cancelled = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null
