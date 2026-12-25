class_name MatchController
extends Node
## Runs one match: asks the seat to move, applies it, lets the screen show it, goes on.
## The screen is the "presenter": it may define, as normal or awaiting functions,
##   present_planting(player, move, state)   state = right after the planting
##   present_season(report)                  the next turn waits until this returns

signal turn_started(player: int)
signal planted(player: int, move: int)
signal season_turned(report: SeasonReport)
signal match_ended(winner: int)

var record: MatchRecord
var state: GardenState
var gardeners: Array[Gardener] = []
var presenter: Object
var _busy := false


## Starts, or resumes a record that already has moves. Returns false if a seat can't be made.
func start(p_record: MatchRecord, p_presenter: Object = null) -> bool:
	record = p_record
	presenter = p_presenter
	state = record.state_at()
	for player in 2:
		var g := Gardeners.create(record.seats[player])
		if g == null:
			return false
		g.player = player
		g.move_chosen.connect(_on_move.bind(player), CONNECT_DEFERRED)
		add_child(g)
		gardeners.append(g)
	_next_turn.call_deferred()
	return true


func current_gardener() -> Gardener:
	return null if state.is_over() else gardeners[state.to_move()]


func _exit_tree() -> void:
	for g in gardeners:
		g.cancel()


func _next_turn() -> void:
	if state.is_over():
		match_ended.emit(state.winner())
		return
	var player := state.to_move()
	turn_started.emit(player)
	if state.legal_moves()[0] == Garden.SKIP:
		_on_move(Garden.SKIP, player)  # no free plot: the turn passes by itself
	else:
		gardeners[player].request_move(state.clone())


func _on_move(move: int, player: int) -> void:
	if _busy or state.is_over() or player != state.to_move() or not state.is_legal(move):
		return
	_busy = true
	var report := state.apply(move, true)
	record.moves.append(move)
	for g in gardeners:
		g.notify_move(player, move, state.clone())
	planted.emit(player, move)
	if presenter != null and presenter.has_method("present_planting"):
		await presenter.present_planting(player, move, report.before if report != null else state)
	if report != null:
		season_turned.emit(report)
		if presenter != null and presenter.has_method("present_season"):
			await presenter.present_season(report)
	if not is_inside_tree():
		return  # left during the turn: no one is asked for the next planting
	_busy = false
	_next_turn()
