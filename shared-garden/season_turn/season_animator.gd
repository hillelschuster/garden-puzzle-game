class_name SeasonAnimator
extends Node
## Stages the turn of a season on a BoardView. Used by the match screen, replay and lessons.
## Mint creeps, shade falls, plants wither with the reason shown, scores fly to each gardener.
## About 3 seconds. A tap on the bed or skip() jumps to the end. The "reduced_motion" setting
## keeps the same steps without movement.

signal score_landed(player: int, points: int)  ## so a screen can count its score up

const Timeline := preload("res://season_turn/season_timeline.gd")
const Overlay := preload("res://season_turn/season_overlay.gd")
const MAX_STEP := 1.0 / 15.0  ## a slow frame must not jump over a whole step

var force_reduced_motion := false  ## on top of the setting, for a screen that wants a calm turn
var show_tally := true             ## false if the screen counts the scores itself
var _skipped := false
var _overlay: Overlay


func reduced_motion() -> bool:
	return force_reduced_motion or bool(Save.get_value("settings", "reduced_motion", false))


## Await it. Ends with the view showing report.after and every score landed.
func play(view: BoardView, report: SeasonReport) -> void:
	_skipped = false
	_prepare(view, report)
	var overlay := _overlay
	var timeline: Timeline = overlay.timeline
	var tree := view.get_tree()
	var time := 0.0
	var cue := 0
	var landed := 0
	while time < timeline.total and not _skipped:
		while cue < timeline.cues.size() and timeline.cues[cue]["at"] <= time:
			Feedback.play(timeline.cues[cue]["event"], timeline.cues[cue]["pitch"])
			cue += 1
		while landed < timeline.landings.size() and timeline.landings[landed]["arrive"] <= time:
			_land(timeline.landings[landed])
			landed += 1
		_show(time)
		await tree.process_frame
		if not is_inside_tree() or not is_instance_valid(view) or overlay != _overlay:
			return  # the screen went away
		time += minf(view.get_process_delta_time(), MAX_STEP)
	if _skipped:
		Feedback.stop()
	while landed < timeline.landings.size():
		_land(timeline.landings[landed])
		landed += 1
	_clear()
	view.set_warnings(PackedInt32Array())
	view.show_state(report.after)


## Shows one moment of the turn and stays there. For pictures and tests.
func seek(view: BoardView, report: SeasonReport, time: float) -> void:
	_prepare(view, report)
	_show(time)


func skip() -> void:
	_skipped = true


func _prepare(view: BoardView, report: SeasonReport) -> void:
	_clear()
	_overlay = Overlay.new()
	_overlay.setup(view, report, Timeline.new(report))
	_overlay.reduced = reduced_motion()
	_overlay.show_tally = show_tally
	_overlay.tapped.connect(skip)
	view.set_highlight(PackedInt32Array())
	view.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _show(time: float) -> void:
	var view := _overlay.view
	# Set every time, so nothing else can leave the bed showing the wrong moment.
	view.show_state(_overlay.stage_at(time))
	view.set_warnings(_overlay.warnings_at(time))
	_overlay.time = time
	_overlay.queue_redraw()


func _land(landing: Dictionary) -> void:
	score_landed.emit(landing["player"], landing["points"])


func _clear() -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _exit_tree() -> void:
	_clear()
