class_name SeasonReport
extends RefCounted
## Everything that happens at the turn of one season, in the order it happens:
## 1 spreads, 2 withered_sunflowers, 3 withered, 4 scored.
## Animation, replay, forecast and lessons read this. Nobody recomputes rules outside engine/.

var season: int = 0                              ## the season that ended (0-based)
var spreads: Array[Dictionary] = []              ## {from, to, player}
var withered_sunflowers: Array[Dictionary] = []  ## {cell, player, plant, reason}
var withered: Array[Dictionary] = []             ## {cell, player, plant, reason}, all other plants
var scored: Array[Dictionary] = []               ## {cell, player, plant, points}, points > 0 only
var protected_cells := PackedInt32Array()        ## seeds on compost that skipped this check
var shade_at_start := PackedByteArray()          ## shade while sunflowers are checked (1 = shaded)
var shade_after := PackedByteArray()             ## shade once withered sunflowers are gone
var score_before := PackedInt32Array()
var score_after := PackedInt32Array()
var before: GardenState                          ## position after the last planting, before anything resolves
var after: GardenState                           ## position once the season has turned


## All withered plants, sunflowers first.
func all_withered() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(withered_sunflowers)
	out.append_array(withered)
	return out
