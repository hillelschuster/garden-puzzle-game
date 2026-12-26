extends RefCounted
## Pictures of the rewards: a collection part way along, the celebration, and a result against a
## computer player. The looks chosen here show in the other pictures too.

const Rewards := preload("res://rewards/rewards.gd")


static func shots() -> Array:
	var have := ["lessons", "beginner.win", "beginner.margin", "beginner.roses", "rose_grower.win",
		"rose_grower.roses", "mint_spreader.win", "streak.3"]
	Save.set_value("rewards", "stars", have)
	# All marked as seen, so no celebration covers the ordinary pictures.
	Save.set_value("rewards", "shown", Rewards.all_ids())
	# The ordinary pictures show the garden a new player sees.
	Save.set_value("rewards", "pot", Rewards.DEFAULTS["pot"])
	Save.set_value("rewards", "bed", Rewards.DEFAULTS["bed"])
	var won := MatchRecord.new()
	won.moves = PackedInt32Array([290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
		218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12])
	won.seats = [{"type": "human"}, {"type": "bot", "id": "beginner"}]
	return [
		{"name": "reward_moment", "screen": "collection",
			"params": {"moment": ["rose_grower.win", "rose_grower.roses", "mint_spreader.win"]}},
		{"name": "reward_result", "screen": "result", "params": {"record": won}},
		# Each of the other garden looks, and pot trims, on a whole bed.
		{"name": "look_fireflies_collection", "screen": "collection", "params": {"looks": {"pot": "gold", "bed": "fireflies"}}},
		{"name": "look_fireflies", "screen": "result", "params": {"record": won}},
		{"name": "look_petals_collection", "screen": "collection", "params": {"looks": {"pot": "blossom", "bed": "petals"}}},
		{"name": "look_petals", "screen": "result", "params": {"record": won}},
		{"name": "look_lanterns_collection", "screen": "collection", "params": {"looks": {"pot": "starlight", "bed": "lanterns"}}},
		{"name": "look_lanterns", "screen": "result", "params": {"record": won}},
		{"name": "look_gilded_collection", "screen": "collection", "params": {"looks": {"pot": "gold", "bed": "gilded"}}},
		{"name": "look_gilded", "screen": "result", "params": {"record": won}},
		# Back to the looks the other pictures show.
		{"name": "look_collection", "screen": "collection",
			"params": {"looks": {"pot": Rewards.DEFAULTS["pot"], "bed": Rewards.DEFAULTS["bed"]}}},
	]
