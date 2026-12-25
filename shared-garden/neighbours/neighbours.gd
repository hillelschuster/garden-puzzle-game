extends RefCounted
## The five computer neighbours, easiest first. Neighbours block replaces create().
## Display names: Strings.t("neighbours.<id>").

const LADDER: Array[String] = ["beginner", "rose_grower", "mint_spreader", "shade_maker", "old_hand"]


static func create(_id: String) -> Gardener:
	return load("res://neighbours/random_gardener.gd").new()
