extends TestCase
## Even a careless planting by a neighbour is one that lives, on a season's last turn too.


func test_a_careless_neighbour_does_not_plant_what_withers_at_once() -> void:
	# Spring's last planting: a fern, which lives only beside the sunflower in the middle.
	var state := GardenState.from_dict({
		"cells": ".".repeat(18) + "~" + ".".repeat(5) + "S" + ".".repeat(24),
		"stock": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0], "ply": 5,
	})
	var brain := NeighbourBrain.new({"blunder": 1.0})
	for i in 20:
		brain.rng.seed = i
		var cell := Garden.move_cell(brain.choose(state))
		check(cell in [17, 23, 25, 31], "the fern was put at %d, out of the shade" % cell)
