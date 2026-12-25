extends RefCounted
## The five computer neighbours, easiest first.
## Display names: Strings.t("neighbours.<id>"), one line about each: "neighbours.<id>_about".

const LADDER: Array[String] = ["beginner", "rose_grower", "mint_spreader", "shade_maker", "old_hand"]

## How each neighbour plays. See brain.gd for the fields; anything left out is 0, except
## own and rival (1). The numbers were tuned so that each one beats the one below it in most
## matches (tests/neighbours/test_ladder.gd).
const PROFILES := {
	# Looks only at its own plants, often just plants somewhere.
	"beginner": {"depth": 1, "rival": 0.0, "noise": 6.0, "blunder": 0.45},
	# Likes hives and roses.
	"rose_grower": {"depth": 1, "rival": 0.4, "noise": 3.0, "blunder": 0.25, "rose": 1.5, "hive": 1.3},
	# Puts mint down early and lets it spread.
	"mint_spreader": {"depth": 1, "noise": 0.5, "blunder": 0.2, "mint": 0.6},
	# Looks for places where its sunflowers shade your roses and sunflowers, and reads your reply.
	"shade_maker": {"depth": 2, "wide": 14, "noise": 1.5, "blunder": 0.08, "shade": 0.8},
	# Reads three plantings ahead and keeps its plants out of reach.
	"old_hand": {"depth": 3, "wide": 16, "deep": 6, "replies": 5, "rival": 1.1, "safety": 0.2},
}


static func create(id: String) -> Gardener:
	var script: GDScript = load("res://neighbours/bot_gardener.gd")
	var gardener: Variant = script.new()
	gardener.brain = brain(id)
	return gardener


## The thinking part of a neighbour, without a seat (tests and puzzle tools use it directly).
static func brain(id: String) -> NeighbourBrain:
	return NeighbourBrain.new(PROFILES.get(id, PROFILES["beginner"]))
