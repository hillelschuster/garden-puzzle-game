extends RefCounted
## The question asked before a new match replaces an unfinished one. (The menu pictures keep a
## match, so starting a new one here asks.)


static func shots() -> Array:
	return [{"name": "match_replace", "screen": "match",
		"params": {"seats": [{"type": "human"}, {"type": "human"}]}}]
