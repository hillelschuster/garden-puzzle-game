extends TestCase
## The ladder goes from easy to hard: each neighbour wins most matches against the one below.
## A short run happens on every build. A commit message with [ladder] plays many more.

const Neighbours := preload("res://neighbours/neighbours.gd")

var _pairs: Array = []
var _games := 0
var _wins: Array = []  ## per match: 1 if the stronger side won


func test_each_neighbour_beats_the_one_below() -> void:
	var long := _wants_long_run()
	_games = 200 if long else 12
	for i in range(1, Neighbours.LADDER.size()):
		_pairs.append([Neighbours.LADDER[i], Neighbours.LADDER[i - 1]])
	_wins.resize(_pairs.size() * _games)
	# Matches are independent and seeded, so they can run side by side.
	var group := WorkerThreadPool.add_group_task(_match, _wins.size(), -1, true)
	while not WorkerThreadPool.is_group_task_completed(group):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(group)

	var lines := PackedStringArray()
	for p in _pairs.size():
		var won := 0
		for g in _games:
			won += _wins[p * _games + g]
		var line := "%s beat %s %d of %d" % [_pairs[p][0], _pairs[p][1], won, _games]
		lines.append(line)
		check(won * 100 >= _games * (65 if long else 55), line)
	print("::notice title=ladder::%s" % "; ".join(lines))


func _match(index: int) -> void:
	@warning_ignore("integer_division")
	var pair: Array = _pairs[index / _games]
	var game := index % _games
	var stronger := Neighbours.brain(pair[0])
	var weaker := Neighbours.brain(pair[1])
	stronger.rng.seed = 1000 + index
	weaker.rng.seed = 500000 + index
	# Long searches must not be cut here, or the result would depend on the machine.
	stronger.time_limit_ms = 60000
	weaker.time_limit_ms = 60000
	# Half the matches from each seat.
	var seat := game % 2
	var state := GardenState.new_game()
	while not state.is_over():
		var brain := stronger if state.to_move() == seat else weaker
		state.apply(brain.choose(state))
	_wins[index] = 1 if state.winner() == seat else 0


func _wants_long_run() -> bool:
	var path := OS.get_environment("GITHUB_EVENT_PATH")
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var event: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not event is Dictionary or not event.get("head_commit") is Dictionary:
		return false
	return str(event["head_commit"].get("message", "")).contains("[ladder]")
