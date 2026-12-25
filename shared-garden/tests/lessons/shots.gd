extends RefCounted
## Pictures of the lessons for the screens artifact. The plain "lessons" picture is lesson 1.


static func shots() -> Array:
	var out: Array = []
	for shot in [
			["lessons_1_fern", {"lesson": 0, "tap": 23}],
			["lessons_1_sunflowers", {"lesson": 0, "step": 1, "tap": 17}],
			["lessons_1_season_turn", {"lesson": 0, "step": 1, "tap": 17, "confirm": true}],
			["lessons_2_rose", {"lesson": 1}],
			["lessons_3_mint", {"lesson": 2, "tap": 10}],
			["lessons_3_lettuce", {"lesson": 2, "step": 1}],
			["lessons_4_try_again", {"lesson": 3, "tap": 8}],
			["lessons_4_compost", {"lesson": 3, "step": 1}],
			["lessons_done", {"lesson": 4}]]:
		out.append({"name": shot[0], "screen": "lessons", "params": shot[1]})
	return out
