extends RefCounted
## Pictures of the tutorial for the screens artifact: every step as it opens, and what follows a
## tap. The plain "lessons" picture is step 1.


static func shots() -> Array:
	var out: Array = []
	for shot in [
			["step1", {"lesson": 0}],
			["step1_tapped", {"lesson": 0, "tap": 24}],
			["step1_done", {"lesson": 0, "tap": 24, "turned": true}],
			["step2", {"lesson": 0, "step": 1}],
			["step3", {"lesson": 1}],
			["step3_turning", {"lesson": 1, "tap": 22, "confirm": true}],
			["step4_tapped", {"lesson": 1, "step": 1, "tap": 33}],
			["step5", {"lesson": 2}],
			["step6_tapped", {"lesson": 2, "step": 1, "tap": 10}],
			["step7_tapped", {"lesson": 3, "tap": 17}],
			["step8", {"lesson": 3, "step": 1}],
			["step9", {"lesson": 3, "step": 2}],
			["step9_poor_choice", {"lesson": 3, "step": 2, "tap": 8}],
			["step9_done", {"lesson": 3, "step": 2, "tap": 24, "turned": true}],
			["done", {"lesson": 4}]]:
		out.append({"name": "lessons_" + shot[0], "screen": "lessons", "params": shot[1]})
	return out
