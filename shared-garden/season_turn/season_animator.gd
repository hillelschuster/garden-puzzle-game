class_name SeasonAnimator
extends Node
## Stages the turn of a season on a BoardView. Used by the match screen, replay and lessons.
## Season turn block replaces the body: mint creeps, shade falls, plants bloom or wither,
## scores fly. About 3 seconds, and skip() jumps to the end.

signal score_landed(player: int, points: int)  ## so a screen can count its score up

var _skipped := false


## Await it. Ends with the view showing report.after.
func play(view: BoardView, report: SeasonReport) -> void:
	view.show_state(report.before)
	var dying := PackedInt32Array()
	for dead in report.all_withered():
		dying.append(dead["cell"])
	view.set_warnings(dying)
	await view.get_tree().create_timer(1.2).timeout
	if not _skipped:
		Feedback.play(&"season")
	view.set_warnings(PackedInt32Array())
	view.show_state(report.after)


func skip() -> void:
	_skipped = true
