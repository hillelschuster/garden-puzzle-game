class_name Gardeners
## Makes the Gardener for a seat: {"type": "human"}, {"type": "bot", "id": "rose_grower"}
## or {"type": "remote", ...} (whatever online/ needs).


static func create(seat: Dictionary) -> Gardener:
	var g: Gardener
	match seat.get("type", "human"):
		"bot":
			g = load("res://neighbours/neighbours.gd").create(seat.get("id", "beginner"))
		"remote":
			g = load("res://online/online.gd").create(seat)
		_:
			g = HumanGardener.new()
	if g != null:
		g.seat = seat
	return g
