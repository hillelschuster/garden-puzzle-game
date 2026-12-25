extends TestCase
## The parts fit together: a whole match runs through MatchController and every screen opens.


func test_a_match_runs_to_the_end() -> void:
	var record := MatchRecord.new()
	var controller := MatchController.new()
	var reports: Array[SeasonReport] = []
	controller.season_turned.connect(func(report): reports.append(report))
	controller.turn_started.connect(func(_player):
		var gardener: HumanGardener = controller.current_gardener()
		var moves := controller.state.legal_moves()
		gardener.choose.call_deferred(moves[moves.size() / 2]))
	add_child(controller)
	check(controller.start(record), "starts")
	var winner: int = await controller.match_ended
	check_eq(record.moves.size(), 24, "24 plantings")
	check_eq(reports.size(), 4, "four seasons")
	check_eq(winner, record.state_at().winner(), "winner")
	controller.queue_free()


func test_every_screen_opens() -> void:
	var host := Control.new()
	host.size = Vector2(390, 844)
	add_child(host)
	App.host = host
	var record := MatchRecord.new()
	for i in 24:
		record.moves.append(record.state_at().legal_moves()[0])
	for screen in Screens.PATHS:
		var params := {}
		if screen == "result" or screen == "replay":
			params = {"record": record}
		App.goto(screen, params)
		await get_tree().process_frame
		await get_tree().process_frame
		check_eq(App.current, screen, "shown")
		check(App.current_screen != null and App.current_screen.is_inside_tree(), screen + " is in the tree")
	App.host = null
	host.queue_free()
