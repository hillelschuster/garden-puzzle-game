extends TestCase
## The season turn: it ends where the engine ends, keeps to about 3 seconds, can be skipped,
## and draws through every step with and without movement.

const Timeline := preload("res://season_turn/season_timeline.gd")
const Overlay := preload("res://season_turn/season_overlay.gd")
const Shots := preload("res://tests/season_turn/shots.gd")


class SpyView extends BoardView:
	var shown: GardenState

	func show_state(state: GardenState) -> void:
		shown = state
		super(state)


func _random_reports(games: int) -> Array[SeasonReport]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out: Array[SeasonReport] = []
	for g in games:
		var state := GardenState.new_game()
		while not state.is_over():
			var moves := state.legal_moves()
			var report := state.apply(moves[rng.randi() % moves.size()], true)
			if report != null:
				out.append(report)
	return out


## The season with the most going on.
func _busy_report() -> SeasonReport:
	var best: SeasonReport = null
	var most := -1
	for report in _random_reports(60):
		var score := report.spreads.size() + report.withered.size() + 10 * report.withered_sunflowers.size() \
			+ 10 * mini(1, report.protected_cells.size())
		if score > most:
			most = score
			best = report
	return best


func _view() -> SpyView:
	var view := SpyView.new()
	view.position = Vector2(8, 60)
	view.size = Vector2(374, 374)
	add_child(view)
	return view


func test_steps_end_where_the_engine_ends() -> void:
	for report in _random_reports(150):
		var last := Overlay.stages(report)[3]
		if last.cells_string() != report.after.cells_string():
			check(false, "steps end at %s, engine at %s" % [last.cells_string(), report.after.cells_string()])
			return


func test_about_three_seconds_and_every_point_lands() -> void:
	for report in _random_reports(60):
		var timeline := Timeline.new(report)
		check(timeline.total >= 1.0 and timeline.total <= 3.4, "length %.2f s" % timeline.total)
		var landed := timeline.landed(timeline.total)
		for player in 2:
			check_eq(report.score_before[player] + landed[player], report.score_after[player], "points")


func test_play_runs_and_leaves_the_bed_as_after() -> void:
	var report := _busy_report()
	var view := _view()
	var animator := SeasonAnimator.new()
	add_child(animator)
	var children := view.get_child_count()
	var got := [report.score_before[0], report.score_before[1]]
	animator.score_landed.connect(func(player, points): got[player] += points)
	var started := Time.get_ticks_msec()
	await animator.play(view, report)
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	check(seconds > 1.0 and seconds < 8.0, "took %.2f s" % seconds)
	check_eq(view.shown.cells_string(), report.after.cells_string(), "bed")
	check_eq(got, [report.score_after[0], report.score_after[1]], "scores")
	await get_tree().process_frame
	check_eq(view.get_child_count(), children, "nothing left on the bed")
	animator.queue_free()
	view.queue_free()


func test_a_tap_skips_to_the_end() -> void:
	var report := _busy_report()
	var view := _view()
	var animator := SeasonAnimator.new()
	add_child(animator)
	var got := [report.score_before[0], report.score_before[1]]
	animator.score_landed.connect(func(player, points): got[player] += points)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	(func(): view.get_child(view.get_child_count() - 1)._gui_input(tap)).call_deferred()
	var started := Time.get_ticks_msec()
	await animator.play(view, report)
	check(Time.get_ticks_msec() - started < 500, "skips at once")
	check_eq(view.shown.cells_string(), report.after.cells_string(), "bed")
	check_eq(got, [report.score_after[0], report.score_after[1]], "scores")
	animator.queue_free()
	view.queue_free()


func test_every_step_draws_with_and_without_movement() -> void:
	var report := _busy_report()
	var timeline := Timeline.new(report)
	var view := _view()
	var animator := SeasonAnimator.new()
	add_child(animator)
	for calm in [false, true]:
		animator.force_reduced_motion = calm
		var time := 0.0
		while time <= timeline.total:
			animator.seek(view, report, time)
			await get_tree().process_frame
			time += 0.11
	animator.queue_free()
	view.queue_free()


func test_reduced_motion_follows_the_setting() -> void:
	var animator := SeasonAnimator.new()
	var before: Variant = Save.get_value("settings", "reduced_motion", false)
	Save.set_value("settings", "reduced_motion", true)
	check(animator.reduced_motion(), "on")
	Save.set_value("settings", "reduced_motion", false)
	check(not animator.reduced_motion(), "off")
	Save.set_value("settings", "reduced_motion", before)
	animator.free()


func test_every_sound_is_made_and_the_setting_silences_it() -> void:
	var before: Variant = Save.get_value("settings", "sound", true)
	Save.set_value("settings", "sound", true)
	for event in Feedback.EVENTS:
		var stream: AudioStreamWAV = Feedback.stream_for(event)
		check(stream != null and stream.data.size() > 1000, "sound for %s" % event)
		var started: int = Feedback.sounds_started
		Feedback.play(event)
		check_eq(Feedback.sounds_started, started + 1, "plays %s" % event)
	Save.set_value("settings", "sound", false)
	var silent: int = Feedback.sounds_started
	Feedback.play(&"season")
	check_eq(Feedback.sounds_started, silent, "silent when sound is off")
	Feedback.stop()
	Save.set_value("settings", "sound", before)


func test_every_word_is_in_the_text_file() -> void:
	for key in ["end_0", "end_1", "end_2", "end_3", "mint", "shade", "wither", "holds", "score", "safe"]:
		check(Strings.has("season." + key), key)
	for key in Overlay.REASON_KEYS.values():
		check(Strings.has(key), key)
	check(Shots.sample_reports().size() == 4, "the sample match for the pictures has four seasons")
