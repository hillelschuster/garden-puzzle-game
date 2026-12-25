class_name HumanGardener
extends Gardener
## A person on this phone. The match screen calls choose() when they confirm a planting.

var _state: GardenState


func request_move(state: GardenState) -> void:
	_state = state


func is_waiting() -> bool:
	return _state != null


## False if it is not this gardener's turn or the move is not legal.
func choose(move: int) -> bool:
	if _state == null or not _state.is_legal(move):
		return false
	_state = null
	move_chosen.emit(move)
	return true


func is_human() -> bool:
	return true
