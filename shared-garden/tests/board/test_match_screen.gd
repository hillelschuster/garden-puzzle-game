extends TestCase
## The match screen as a person uses it: seeds, plots, confirm and undo, the forecast on the bed,
## and a whole two-player match on one phone.

const SPEED := 8.0

var _host: Control


func test_two_players_finish_a_match_by_tapping() -> void:
	var screen: Node = await _open({"seats": [{"type": "human"}, {"type": "human"}]})
	var controller: MatchController = screen.controller
	var seasons: Array[SeasonReport] = []
	controller.season_turned.connect(func(report): seasons.append(report))
	var planted := 0
	var undone := false
	var started := Time.get_ticks_msec()
	while App.current == "match" and Time.get_ticks_msec() - started < 60000:
		if not is_instance_valid(screen) or not screen.can_plant():
			await get_tree().process_frame
			continue
		var state: GardenState = controller.state
		var player := state.to_move()
		var plant := _plant_with_seeds(state, player)
		var cell := _free_cell(state, planted)
		screen.cards[Garden.PLANTS.find(plant)].pressed.emit()
		screen.view.cell_tapped.emit(cell)
		check_eq(screen.pending_cell(), cell, "the tap chooses the plot")
		check(screen.undo_button.visible, "undo is offered before confirming")
		check(not screen.primary.disabled, "confirm is offered")
		check_eq(int(controller.state.kind[cell]), int(Garden.EMPTY), "nothing is planted before confirm")
		if not undone:
			screen.undo_button.pressed.emit()
			check_eq(screen.pending_cell(), -1, "undo clears the choice")
			check(screen.primary.disabled, "nothing to confirm after undo")
			check_eq(controller.record.moves.size(), 0, "undo plants nothing")
			screen.view.cell_tapped.emit(cell)
			undone = true
		screen.primary.pressed.emit()
		screen.primary.pressed.emit()  # a double tap plants once
		planted += 1
		while is_instance_valid(screen) and controller.record.moves.size() < planted:
			await get_tree().process_frame
	await _frames(3)
	check_eq(planted, 24, "24 plantings by tapping")
	check_eq(seasons.size(), 4, "four seasons")
	check_eq(App.current, "result", "ends on the result screen")
	if App.current == "result":
		var result: Node = App.current_screen
		var record: MatchRecord = result.get_meta("params")["record"]
		check_eq(record.moves.size(), 24, "the whole match is kept")
		var state := record.state_at()
		check_eq(result.winner_label.text, BoardText.win_line(record.seats, state.winner()), "winner")
		result.rematch_button.pressed.emit()
		await _frames(3)
		check_eq(App.current, "match", "rematch opens a new match")
		check_eq(App.current_screen.controller.record.moves.size(), 0, "on an empty bed")
	_close()


func test_the_bed_warns_before_a_plant_is_confirmed() -> void:
	var screen: Node = await _open({"seats": [{"type": "human"}, {"type": "human"}]})
	var rose := Garden.PLANTS.find(Garden.ROSE)
	screen.cards[rose].pressed.emit()
	screen.view.cell_tapped.emit(0)
	check(screen.view.warnings().has(0), "a rose with no hive carries a warning")
	check_eq(screen.info.text, Strings.t("board.here_withers",
		{"plant": "rose", "why": Strings.t("board.why_no_hive", {"range": 2})}), "and says why")
	check_eq(screen.controller.state.seeds_left(0, Garden.ROSE), 2, "the seed is still in the tray")
	# Changing the seed changes the forecast for the same plot.
	screen.cards[Garden.PLANTS.find(Garden.HIVE)].pressed.emit()
	check_eq(screen.pending_cell(), 0, "the plot stays chosen")
	check(not screen.view.warnings().has(0), "a hive never withers")
	_close()


func test_the_last_planting_of_a_season_waits_for_confirm() -> void:
	var record := MatchRecord.new()
	for i in 5:
		record.moves.append(Garden.move(Garden.MINT if i < 3 else Garden.HIVE, i))
	var screen: Node = await _open({"record": record})
	screen.cards[Garden.PLANTS.find(Garden.FERN)].pressed.emit()
	screen.view.cell_tapped.emit(40)
	check_eq(screen.controller.state.season, 0, "the season has not turned")
	check_eq(screen.controller.state.ply, 5, "nothing is planted")
	check(screen.view.warnings().has(40), "a fern with no shade would wither")
	screen.primary.pressed.emit()
	var started := Time.get_ticks_msec()
	while not screen.can_plant() and Time.get_ticks_msec() - started < 20000:
		await get_tree().process_frame
	check_eq(screen.controller.state.season, 1, "confirming turns the season")
	check_eq(int(screen.controller.state.compost[40]), 1, "the fern became compost")
	_close()


func test_turns_with_no_free_plot_pass_by_themselves() -> void:
	var full := GardenState.from_dict({"cells": "M".repeat(18) + "~" + "M".repeat(30), "season": 3})
	var record := MatchRecord.new()
	record.start = full.to_dict()
	var screen: Node = await _open({"record": record})
	var started := Time.get_ticks_msec()
	while App.current == "match" and Time.get_ticks_msec() - started < 30000:
		check(not is_instance_valid(screen) or not screen.can_plant(), "nobody is asked to plant")
		await get_tree().process_frame
	check_eq(App.current, "result", "the match still ends")
	_close()


func test_the_screens_fit_a_phone() -> void:
	# 844 is the design height; 790 leaves room for the system bars of a real phone.
	for height in [844.0, 790.0]:
		var screen: Node = await _open({"seats": [{"type": "human"}, {"type": "bot", "id": "mint_spreader"}]}, height)
		screen.view.cell_tapped.emit(0)  # the longest state: a choice, with undo and a full sentence
		await _frames(2)
		_check_fits(screen, height, "match")
		var record := MatchRecord.new()
		for i in 24:
			record.moves.append(record.state_at().legal_moves()[0])
		App.goto("result", {"record": record})
		await _frames(3)
		_check_fits(App.current_screen, height, "result")
		_close()


## The header knows the year, the tray shows chosen and used-up packets, and "choose" taps a plot.
func test_header_tray_and_a_chosen_plot() -> void:
	var screen: Node = await _open({"seats": [{"type": "human"}, {"type": "human"}], "choose": 3})
	await _frames(4)
	check_eq(screen.header.seasons, 4, "four season marks")
	check_eq(screen.header.turns.size(), 6, "six plantings a season")
	check_eq(screen.pending_cell(), 3, "the plot is chosen")
	check(not screen.primary.disabled, "the main button is ready to plant")
	var chosen := 0
	for card in screen.cards:
		if card.selected:
			chosen += 1
		check_eq(card.disabled, card.count == 0, "a packet with no seeds left cannot be pressed")
	check_eq(chosen, 1, "one packet is chosen")
	_close()


func _check_fits(screen: Node, height: float, which: String) -> void:
	var layout: Control = screen.get_node("Layout")
	var need := layout.get_combined_minimum_size()
	check(need.y <= height - 20.0 and need.x <= 374.0,
		"%s needs %s, the screen is 390 x %d" % [which, need, height])


func _open(params: Dictionary, height: float = 844.0) -> Node:
	Engine.time_scale = SPEED
	Save.set_value("match", "current", {})  # else a new match asks before it starts
	_host = Control.new()
	_host.size = Vector2(390, height)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("match", params)
	await _frames(3)
	return App.current_screen


func _close() -> void:
	Engine.time_scale = 1.0
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _plant_with_seeds(state: GardenState, player: int) -> int:
	# Mint last, so it cannot fill the bed before the match ends.
	for plant in [Garden.LETTUCE, Garden.FERN, Garden.ROSE, Garden.HIVE, Garden.SUNFLOWER, Garden.MINT]:
		if state.seeds_left(player, plant) > 0:
			return plant
	return Garden.SUNFLOWER


## Spreads the plantings over the bed.
func _free_cell(state: GardenState, n: int) -> int:
	for i in 49:
		var cell := (n * 11 + i) % 49
		if state.is_free(cell):
			return cell
	return -1
