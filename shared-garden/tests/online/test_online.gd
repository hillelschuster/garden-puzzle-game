extends TestCase
## The app's side of friend matches that needs no server. Two copies playing through a real
## server are in copy.gd, started by server/ci_test.sh.

const CODE := "TEST22"


func _fake(you: int, moves: Array, extra: Dictionary = {}) -> void:
	var view := {"code": CODE, "game": 0, "you": you, "status": "playing", "moves": moves,
		"resigned": -1, "you_rematch": false, "friend_rematch": false, "rev": 1}
	view.merge(extra, true)
	OnlineClient._put(CODE, {"key": "0".repeat(32), "view": view, "seen_game": 0, "seen": 0,
		"recorded": -1, "outbox": [], "created": 0})


## The planting numbers of a whole game, always the first legal move but one.
func _game() -> Array:
	var state := GardenState.new_game()
	var moves: Array = []
	while not state.is_over():
		var legal := state.legal_moves()
		var move := legal[mini(moves.size() % 5, legal.size() - 1)]
		moves.append(move)
		state.apply(move)
	return moves


func test_codes_are_tidied() -> void:
	check_eq(OnlineClient.normalize(" abc-2 34 "), "ABC234", "normalized")


func test_the_screen_starts_where_this_phone_left_off() -> void:
	var moves := _game().slice(0, 5)  # turn order A B B A A
	_fake(0, moves)
	check_eq(OnlineClient.resume_index(CODE), 5, "up to my own last planting")
	_fake(1, moves)
	check_eq(OnlineClient.resume_index(CODE), 3, "the friend's last two play out")
	OnlineClient.shared().mark_seen(CODE, 0, 4)
	check_eq(OnlineClient.resume_index(CODE), 4, "already seen")
	var record := OnlineClient.record_for(CODE, 3)
	check_eq(record.moves.size(), 3, "cut")
	check_eq(record.seats[1]["type"], "human", "I am the second gardener")
	check_eq(record.seats[0]["type"], "remote", "my friend is the first")
	OnlineClient._erase(CODE)


func test_a_planting_not_yet_sent_is_still_on_the_bed() -> void:
	var moves := _game()
	_fake(0, [])
	var saved := OnlineClient.entry(CODE)
	saved["outbox"] = [{"game": 0, "ply": 0, "move": moves[0]}]
	OnlineClient._put(CODE, saved)
	check_eq(OnlineClient.known_moves(CODE), [moves[0]], "waiting planting")
	check_eq(OnlineClient.record_for(CODE).moves.size(), 1, "in the record")
	check_eq(OnlineClient.resume_index(CODE), 1, "and on screen")
	OnlineClient._erase(CODE)


func test_a_friends_plantings_come_through_the_remote_seat() -> void:
	var delay := RemoteGardener.show_delay
	RemoteGardener.show_delay = 0.0
	var moves := _game()
	_fake(0, moves)
	var controller := MatchController.new()
	controller.turn_started.connect(func(_player):
		var human := controller.current_gardener() as HumanGardener
		if human != null:
			human.choose.call_deferred(moves[controller.record.moves.size()]))
	add_child(controller)
	check(controller.start(OnlineClient.record_for(CODE, 0)), "starts")
	await controller.match_ended
	check_eq(Array(controller.record.moves), moves, "the same game")
	check_eq(OnlineClient.entry(CODE)["outbox"], [], "nothing to send, the server had it all")
	check_eq(OnlineClient.entry(CODE)["recorded"], 0, "noted as watched")
	controller.queue_free()
	OnlineClient._erase(CODE)
	RemoteGardener.show_delay = delay


func test_a_resigned_match_stops_the_remote_seat() -> void:
	_fake(1, [], {"status": "over", "resigned": 0})
	var controller := MatchController.new()
	add_child(controller)
	controller.start(OnlineClient.record_for(CODE))
	var reasons: Array = []
	(controller.gardeners[0] as RemoteGardener).stopped.connect(func(reason): reasons.append(reason))
	await get_tree().process_frame
	await get_tree().process_frame
	check_eq(reasons, ["friend_resigned"], "told why")
	controller.queue_free()
	OnlineClient._erase(CODE)


# ---- connection, errors and accounts, with a stand-in server -------------------

func _reply(status: int, data: Dictionary = {}) -> Dictionary:
	return {"status": status, "data": data}


func _view(moves: Array, extra: Dictionary = {}) -> Dictionary:
	var view := {"code": CODE, "game": 0, "you": 0, "status": "playing", "moves": moves,
		"resigned": null, "rematch": {"you": false, "friend": false}, "rev": 5}
	view.merge(extra, true)
	return view


func _waiting_planting() -> Array:
	var moves := _game()
	_fake(0, [])
	var saved := OnlineClient.entry(CODE)
	saved["outbox"] = [{"game": 0, "ply": 0, "move": moves[0]}]
	OnlineClient._put(CODE, saved)
	return moves


func _done() -> void:
	OnlineClient.fake = Callable()
	OnlineClient.reachable = true
	OnlineClient._erase(CODE)


func test_a_planting_waits_through_no_connection_and_strange_answers() -> void:
	var moves := _waiting_planting()
	var client := OnlineClient.shared()
	# No answer, a hotel's sign-in page, a proxy's own 404 and a busy server: all try again.
	for answer in [_reply(0), _reply(200), _reply(404), _reply(429, {"error": "slow_down"}), _reply(502)]:
		OnlineClient.fake = func(_method, _path, _key, _body): return answer
		await client.flush(CODE)
		check_eq(OnlineClient.entry(CODE)["outbox"].size(), 1, "kept after %s" % answer)
		check(not OnlineClient.entry(CODE).get("expired", false), "not given up after %s" % answer)
	check(not OnlineClient.reachable, "a server error counts as unreachable")
	var heard: Array = []
	var listen := func(now: bool): heard.append(now)
	client.connection_changed.connect(listen)
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(200, _view([moves[0]]))
	await client.flush(CODE)
	check_eq(OnlineClient.entry(CODE)["outbox"], [], "sent")
	check_eq(heard, [true], "told that the connection is back")
	client.connection_changed.disconnect(listen)
	_done()


func test_a_refused_planting_gives_way_to_the_server() -> void:
	var moves := _waiting_planting()
	var client := OnlineClient.shared()
	OnlineClient.fake = func(method, _path, _key, _body):
		if method == HTTPClient.METHOD_POST:
			return _reply(409, {"error": "match_over"})
		return _reply(200, _view([], {"status": "over", "resigned": 1}))
	var refused: Array = []
	var listen := func(code: String): refused.append(code)
	client.move_refused.connect(listen)
	await client.flush(CODE)
	check_eq([refused, OnlineClient.entry(CODE)["outbox"]], [[CODE], []], "dropped and told")
	check_eq(OnlineClient.view_of(CODE)["resigned"], 1, "the server's view")
	client.move_refused.disconnect(listen)
	_done()


func test_only_the_servers_word_ends_a_match() -> void:
	_fake(0, [])
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(404, {"error": "no_such_match"})
	var answer := await OnlineClient.shared().refresh(CODE)
	check_eq(answer["error"], "no_such_match", "said why")
	check(OnlineClient.entry(CODE)["expired"], "marked")
	check_eq(OnlineClient.needs_you(CODE), "", "nothing to do there")
	_done()


func test_who_is_waited_for() -> void:
	var moves := _game()
	_fake(0, [])
	check_eq(OnlineClient.needs_you(CODE), "turn", "the first planting is mine")
	_fake(1, [])
	check_eq(OnlineClient.needs_you(CODE), "", "the friend's")
	_fake(1, moves, {"status": "over", "friend_rematch": true})
	check_eq(OnlineClient.needs_you(CODE), "rematch", "asked to play again")
	_done()


func test_a_rematch_keeps_the_finished_match_in_the_history() -> void:
	var moves := _game()
	_fake(0, moves, {"status": "over", "friend_rematch": true})
	var before := Save.finished_matches().size()
	OnlineClient.fake = func(_method, _path, _key, _body):
		return _reply(200, _view([], {"game": 1, "you": 1, "rev": 9}))
	await OnlineClient.shared().rematch(CODE)
	check_eq(Save.finished_matches().size(), before + 1, "noted once")
	check_eq(OnlineClient.view_of(CODE)["game"], 1, "the new game")
	Save.set_value("history", "matches", Save.finished_matches().slice(0, before))
	_done()


func test_the_notice_job_is_told_only_when_switched_on() -> void:
	_fake(1, [])
	OnlineClient.set_friend(CODE, "Fern")
	var was := TurnNotice.enabled()
	Save.set_value("online", "notify", false)
	check_eq(TurnNotice.payload()["matches"], [], "nothing when off")
	Save.set_value("online", "notify", true)
	var told := TurnNotice.payload()
	var mine: Array = told["matches"].filter(func(m): return m["code"] == CODE)
	check_eq(mine, [{"code": CODE, "key": "0".repeat(32), "seen_rev": 1, "name": "Fern"}], "what to ask")
	check(str(told["words"]["turn_name"]).contains("{name}"), "the words go along")
	Save.set_value("online", "notify", was)
	_done()


func test_the_account_is_forgotten_when_the_server_signs_it_out() -> void:
	Save.set_value("account", "token", "f".repeat(64))
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(401, {"error": "signed_out"})
	var answer := await OnlineAccount.refresh()
	check_eq([answer["error"], OnlineAccount.signed_in()], ["signed_out", false], "forgotten")
	_done()


func test_the_match_screen_of_a_friend_match_has_its_bar() -> void:
	_fake(0, [])
	OnlineClient.set_friend(CODE, "Fern Gully")
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(0)
	OnlineClient.reachable = false
	# A short phone: the bar and Resign must still leave everything on it.
	var host := Control.new()
	host.size = Vector2(390, 750)
	add_child(host)
	var screen: Control = load("res://board/match_screen.tscn").instantiate()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(screen)
	screen.open({"record": OnlineClient.record_for(CODE)})
	for i in 4:
		await get_tree().process_frame
	var bar := screen.get_node("Layout").get_child(0) as OnlineMatchBar
	check(bar != null, "the bar is on top")
	if bar != null:
		check_eq(bar.text, Strings.t("online.bar_offline"), "says there is no connection")
		check(bar.resign != null and bar.resign.visible, "Resign is offered")
		for control in [bar, bar.resign, screen.primary, screen.home_button]:
			check(host.get_global_rect().grow(1.0).encloses(control.get_global_rect()),
				"on the screen: %s at %s" % [control.get_class(), control.get_global_rect()])
	check_eq(BoardText.seat_name(screen.controller.record.seats, 1), "Fern Gully", "called by name")
	host.queue_free()
	await get_tree().process_frame
	_done()


func test_a_signed_out_phone_shows_no_invites() -> void:
	Save.set_value("account", "me", {"name": "Iris", "invites": [{"id": "1", "from": "Fern", "code": "ABC234"}]})
	Save.set_value("account", "token", "")
	check_eq(OnlineAccount.invites(), [], "none")
	Save.set_value("account", "token", "f".repeat(64))
	OnlineClient.fake = func(_method, _path, _key, _body):
		OnlineAccount.forget()  # signed out while the profile was on its way
		return _reply(200, {"name": "Iris", "invites": []})
	await OnlineAccount.refresh()
	check_eq(OnlineAccount.me(), {}, "the late profile is not kept")
	_done()


func test_the_friends_and_account_screens_open() -> void:
	OS.set_environment("SHARED_GARDEN_SERVER", "http://server.invalid")
	_fake(0, [])
	Save.set_value("account", "token", "f".repeat(64))
	Save.set_value("account", "me", {"name": "Iris", "findable": true, "blocked": [{"id": "ab", "name": "Weed"}],
		"invites": [{"id": "1", "from": "Fern", "code": "ABC234", "at": 0}]})
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(0)
	for path in ["res://online/friends_screen.tscn", "res://online/account_screen.tscn"]:
		var screen: Control = load(path).instantiate()
		add_child(screen)
		await get_tree().process_frame
		await get_tree().process_frame
		var words := screen.find_children("*", "Label", true, false).map(func(label): return label.text)
		check(not words.is_empty(), path + " shows words")
		var found := func(text) -> bool:
			return not str(text).begins_with("online.") and not str(text).begins_with("account.")
		check(words.all(found), path + " has all its words: %s" % [words])
		screen.queue_free()
		await get_tree().process_frame
	OS.set_environment("SHARED_GARDEN_SERVER", "off")
	Save.set_value("account", "token", "")
	Save.set_value("account", "me", {})
	_done()


func test_a_resigned_match_offers_no_result_to_open() -> void:
	OS.set_environment("SHARED_GARDEN_SERVER", "http://server.invalid")
	_fake(0, [], {"status": "over", "resigned": 1})
	OnlineClient.fake = func(_method, _path, _key, _body): return _reply(0)
	var screen: Control = load("res://online/friends_screen.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var words := screen.find_children("*", "Button", true, false).map(func(button): return button.text)
	check(Strings.t("online.rematch") in words, "the match is listed: %s" % [words])
	check(not Strings.t("online.result") in words, "no button that does nothing")
	screen.queue_free()
	await get_tree().process_frame
	OS.set_environment("SHARED_GARDEN_SERVER", "off")
	_done()
