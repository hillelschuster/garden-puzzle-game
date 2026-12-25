extends Gardener
## Stand-in opponent: any legal move, after a short pause.


func request_move(state: GardenState) -> void:
	await get_tree().create_timer(0.4).timeout
	var moves := state.legal_moves()
	move_chosen.emit(moves[randi() % moves.size()])
