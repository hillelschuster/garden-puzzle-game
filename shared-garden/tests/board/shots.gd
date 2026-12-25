extends RefCounted
## A match with a plot chosen and not yet confirmed: the seed in its plot, undo, and the main
## button ready to plant.


static func shots() -> Array:
	var mid := MatchRecord.new()
	mid.seats = [{"type": "human"}, {"type": "human"}]
	mid.moves = PackedInt32Array([290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
		218, 266, 227, 122, 163, 109, 157, 3, 156, 166])
	return [{"name": "match_chosen", "screen": "match", "params": {"record": mid, "choose": 0}}]
