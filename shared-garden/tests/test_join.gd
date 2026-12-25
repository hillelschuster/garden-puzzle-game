extends TestCase
## Leaving a match with the Back button keeps it, and the home screen offers it again.


func test_back_keeps_an_unfinished_match() -> void:
	Save.set_value("match", "current", {})
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	App.current = ""
	App.current_screen = null
	App.goto("home")
	await _frames(2)
	App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]})
	await _frames(3)
	var screen: Node = App.current_screen
	screen.view.cell_tapped.emit(0)
	screen.primary.pressed.emit()
	await _frames(3)
	App.back()
	await _frames(3)
	check_eq(App.current, "home", "back leaves the match")
	var kept := Save.unfinished_match()
	check(kept != null, "the match is kept")
	if kept != null:
		check_eq(kept.moves.size(), 1, "with its planting")
		App.goto("match", {"record": kept})
		await _frames(3)
		check_eq(App.current_screen.controller.state.kind[0], Garden.SUNFLOWER, "and can go on")
		Save.forget_unfinished(kept)
	check(Save.unfinished_match() == null, "a finished match is forgotten")
	App.host = null
	App.current = ""
	App.current_screen = null
	host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
