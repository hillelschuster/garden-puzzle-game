extends RefCounted
## Extra screen pictures for the screens artifact: the replay part way through and at its end.

const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


static func shots() -> Array:
	var record := MatchRecord.new()
	record.moves = PackedInt32Array(SAMPLE)
	load("res://tests/replay/peek.gd").start(record)
	return [
		{"name": "replay_planting", "screen": "replay", "params": {"record": record, "step": 17}},
		{"name": "replay_end", "screen": "replay", "params": {"record": record, "step": 28}},
	]
