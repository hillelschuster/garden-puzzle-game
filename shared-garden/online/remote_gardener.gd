class_name RemoteGardener
extends Gardener
## The friend's seat. Their plantings come from the server; ours are handed to OnlineClient,
## which sends them even if the match screen has closed by then.
## No awaits here: the node is freed with the screen, and signals disconnect by themselves.

## The match can't go on: "friend_resigned" or "gone".
signal stopped(reason: String)

## Pause before showing a planting that is already here, so each one can be seen.
static var show_delay := 0.7
## How often to ask the server: at first, after a minute, after ten minutes.
static var poll_seconds: Array[float] = [3.0, 10.0, 30.0]

var _wanted := -1  ## the planting number we are waiting for, -1 = none
var _waited := 0.0
var _poll: Timer
var _show: Timer


func _ready() -> void:
	_poll = _timer(_on_poll)
	_show = _timer(_deliver)
	OnlineClient.shared().match_changed.connect(_on_match_changed)
	OnlineClient.shared().move_refused.connect(_on_move_refused)


func _timer(action: Callable) -> Timer:
	var timer := Timer.new()
	timer.one_shot = true
	timer.timeout.connect(action)
	add_child(timer)
	return timer


func request_move(state: GardenState) -> void:
	_wanted = _count(state)
	_waited = 0.0
	if not _check():
		OnlineClient.shared().refresh(_code())
		_poll.start(poll_seconds[0])


func notify_move(by_player: int, move: int, state: GardenState) -> void:
	var client := OnlineClient.shared()
	var count := _count(state)
	client.mark_seen(_code(), _game(), count, state.is_over())
	# Skipped turns are not sent: the server adds them itself.
	if by_player != player and move != Garden.SKIP:
		client.queue_move(_code(), _game(), count - 1, move)


func cancel() -> void:
	_wanted = -1
	for timer in [_poll, _show]:
		if timer != null:
			timer.stop()


func is_waiting() -> bool:
	return _wanted >= 0


static func _count(state: GardenState) -> int:
	return state.season * state.config.plantings_per_season() + state.ply


func _code() -> String:
	return str(seat.get("code", ""))


func _game() -> int:
	return int(seat.get("game", 0))


## Deals with what is already known. True when there is nothing left to poll for.
func _check() -> bool:
	if _wanted < 0:
		return true
	var view := OnlineClient.view_of(_code())
	if view.is_empty() or int(view["game"]) != _game() or OnlineClient.entry(_code()).get("expired", false):
		_stop("gone")
	elif (view["moves"] as Array).size() > _wanted:
		_poll.stop()
		if show_delay <= 0.0:
			_deliver()
		elif _show.is_stopped():
			_show.start(show_delay)
	elif int(view["resigned"]) >= 0:
		_stop(_resigned_reason(view))
	else:
		return false
	return true


func _deliver() -> void:
	if _wanted < 0:
		return
	var view := OnlineClient.view_of(_code())
	if view.is_empty() or (view["moves"] as Array).size() <= _wanted:
		return
	var move := int(view["moves"][_wanted])
	_wanted = -1
	move_chosen.emit(move)


func _on_match_changed(code: String) -> void:
	if code == _code():
		_check()


func _on_move_refused(code: String) -> void:
	if code == _code():
		var view := OnlineClient.view_of(code)
		_stop(_resigned_reason(view) if int(view.get("resigned", -1)) >= 0 else "gone")


func _on_poll() -> void:
	if _wanted < 0:
		return
	_waited += _poll.wait_time
	OnlineClient.shared().refresh(_code())
	var step := 0 if _waited < 60.0 else (1 if _waited < 600.0 else 2)
	_poll.start(poll_seconds[step])


## This seat is the friend's, so a resignation from the other one is this phone's own.
func _resigned_reason(view: Dictionary) -> String:
	return "friend_resigned" if int(view["resigned"]) == player else "you_resigned"


func _stop(reason: String) -> void:
	cancel()
	stopped.emit(reason)
	OnlineMatchBar.leave(reason)
