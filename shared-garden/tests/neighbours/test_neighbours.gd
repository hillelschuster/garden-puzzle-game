extends TestCase
## The five neighbours: legal, fast, and their seat never blocks the screen.

const Neighbours := preload("res://neighbours/neighbours.gd")


func _brain(id: String, random_seed: int) -> NeighbourBrain:
	var brain := Neighbours.brain(id)
	brain.rng.seed = random_seed
	return brain


## Plays a whole match and returns the longest time each seat took, in milliseconds.
func _play(first: NeighbourBrain, second: NeighbourBrain) -> Array[int]:
	var state := GardenState.new_game()
	var brains := [first, second]
	var longest: Array[int] = [0, 0]
	while not state.is_over():
		var player := state.to_move()
		var before := state.cells_string()
		var started := Time.get_ticks_msec()
		var move: int = brains[player].choose(state)
		longest[player] = maxi(longest[player], Time.get_ticks_msec() - started)
		check_eq(state.cells_string(), before, "choosing left the position alone")
		if not state.is_legal(move):
			check(false, "illegal move %d in %s" % [move, before])
			return longest
		state.apply(move)
	return longest


func test_every_neighbour_is_seated() -> void:
	for id in Neighbours.LADDER:
		var gardener := Gardeners.create({"type": "bot", "id": id})
		check(gardener != null and not gardener.is_human(), id + " takes a seat")
		check(Strings.has("neighbours." + id) and Strings.has("neighbours." + id + "_about"), id + " has its words")
		gardener.free()


func test_every_neighbour_plays_legal_moves_in_time() -> void:
	var slowest := {}
	for i in Neighbours.LADDER.size():
		var id := Neighbours.LADDER[i]
		# Once from each seat.
		for game in 2:
			var seats := [_brain(id, 10 + game), _brain(id, 20 + game)]
			var times := _play(seats[0], seats[1])
			slowest[id] = maxi(slowest.get(id, 0), maxi(times[0], times[1]))
		check(slowest[id] < 2000, "%s took %d ms" % [id, slowest[id]])
	print("::notice title=neighbour speed::slowest move in ms on this machine: %s" % str(slowest))


func test_the_time_limit_holds() -> void:
	var brain := _brain("old_hand", 1)
	brain.time_limit_ms = 30
	var state := GardenState.new_game()
	var started := Time.get_ticks_msec()
	var move := brain.choose(state)
	check(Time.get_ticks_msec() - started < 600, "stops soon after the limit")
	check(state.is_legal(move), "and still answers")


func test_old_hand_takes_the_winning_planting() -> void:
	# The last planting of the match. A sunflower beside the two rival roses withers both.
	var state := GardenState.from_dict({
		"cells": "r.r....h......" + "....~.." + "............................",
		"stock": [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "score": [20, 20], "season": 3, "ply": 5,
	})
	check_eq(state.to_move(), 0, "the first gardener plants last in winter")
	var move := _brain("old_hand", 3).choose(state)
	check_eq(move, Garden.move(Garden.SUNFLOWER, 1), "between the roses")


func test_the_seat_thinks_without_stopping_the_screen() -> void:
	var gardener := Gardeners.create({"type": "bot", "id": "old_hand"})
	add_child(gardener)
	var state := GardenState.new_game()
	var got: Array[int] = []
	gardener.move_chosen.connect(func(move): got.append(move))
	var started := Time.get_ticks_msec()
	gardener.request_move(state.clone())
	check(Time.get_ticks_msec() - started < 100, "asking returns at once")
	var frames := 0
	while got.is_empty() and Time.get_ticks_msec() - started < 5000:
		await get_tree().process_frame
		frames += 1
	check(got.size() == 1 and state.is_legal(got[0]), "a legal move arrives")
	check(frames > 3, "frames kept coming while it thought (%d)" % frames)
	# Closing the match while it thinks: no move, no leftover thread.
	got.clear()
	gardener.request_move(state.clone())
	gardener.cancel()
	await get_tree().create_timer(0.7).timeout
	check(got.is_empty(), "nothing after cancel")
	gardener.queue_free()
