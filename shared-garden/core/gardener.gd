class_name Gardener
extends Node
## One seat at the bed: a person, a computer neighbour or a friend online.
## MatchController adds it to the tree, so it may use timers, threads and requests.

signal move_chosen(move: int)

var player: int = 0       ## 0 or 1
var seat: Dictionary = {} ## the MatchRecord seat this was made from


## Asked when it is this seat's turn. `state` is a copy. Answer later with move_chosen.
func request_move(_state: GardenState) -> void:
	pass


## Told about every planting by either seat (also skipped turns).
func notify_move(_by_player: int, _move: int, _state: GardenState) -> void:
	pass


## The match is being closed: stop threads and requests.
func cancel() -> void:
	pass


func is_human() -> bool:
	return false
