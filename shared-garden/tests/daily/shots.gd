extends RefCounted
## Screen pictures of the daily puzzle. The plain "daily" picture is taken by the tool itself.

const Puzzle := preload("res://daily/daily_puzzle.gd")


static func shots() -> Array:
	var day := Puzzle.day_of(Puzzle.FIRST_DAY)
	return [
		{"name": "daily_1_two_planted", "screen": "daily", "params": {"today": day, "planted": 2}},
		{"name": "daily_2_all_planted", "screen": "daily", "params": {"today": day, "planted": 3}},
		{"name": "daily_3_solved", "screen": "daily", "params": {"today": day + 1, "finished": 3}},
	]
