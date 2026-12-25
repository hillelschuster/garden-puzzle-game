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
