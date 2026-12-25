class_name Garden
## Shared constants of the rules. Pure data, no screen code.

enum { EMPTY, SUNFLOWER, MINT, HIVE, ROSE, FERN, LETTUCE, POND }

## Why a plant withered.
enum Reason {
	SHADED,    ## sunflower shaded by a sunflower, or rose in shade
	NO_SHADE,  ## fern without shade
	MINT,      ## lettuce touching mint
	NO_HIVE,   ## rose with no beehive within range
}

## The six plantable kinds, in tray order.
const PLANTS: Array[int] = [SUNFLOWER, MINT, HIVE, ROSE, FERN, LETTUCE]
## Stable ids for text keys, art and saved files. Index = kind.
const NAMES: Array[String] = ["empty", "sunflower", "mint", "hive", "rose", "fern", "lettuce", "pond"]
## One letter per kind, used by the compact position format. Index = kind.
const LETTERS: Array[String] = [".", "S", "M", "H", "R", "F", "L", "~"]

## The move used when a gardener has no free plot.
const SKIP := -1
## Plot count of the standard 7x7 bed. Move numbers are built on the config's cell count.
const STANDARD_CELLS := 49


## A move is one int: (plant - 1) * cell_count + cell, or SKIP.
static func move(plant: int, cell: int, cell_count: int = STANDARD_CELLS) -> int:
	return (plant - 1) * cell_count + cell


static func move_plant(m: int, cell_count: int = STANDARD_CELLS) -> int:
	@warning_ignore("integer_division")
	return m / cell_count + 1


static func move_cell(m: int, cell_count: int = STANDARD_CELLS) -> int:
	return m % cell_count
