extends Node
## One of two test copies of the app, started by server/ci_test.sh with
##   COPY=host|guest  EXCHANGE=<shared folder>  SHARED_GARDEN_SERVER=<url>
## and its own user data folder. Together they: invite and join through the friends screen,
## finish a match, rematch with sides swapped and finish that (the guest closes the screen
## halfway and comes back), then start a third game in which the guest resigns.

var _role := OS.get_environment("COPY")
var _folder := OS.get_environment("EXCHANGE")
var _client: OnlineClient
var _screen: Control
var _controller: MatchController
var _winner := -1
var _stopped := ""


func _ready() -> void:
	RemoteGardener.show_delay = 0.0
	RemoteGardener.poll_seconds = [0.2, 0.2, 0.2]
	get_tree().create_timer(120.0).timeout.connect(_fail.bind("timed out"))
	_client = OnlineClient.shared()
	_screen = load("res://online/friends_screen.tscn").instantiate()
	add_child(_screen)
	var code := await _meet()

	await _play(code, -1)
	await _finish_game(code, 0)
	await _again(code, 1)
	await _play(code, 7 if _role == "guest" else -1)
	await _finish_game(code, 1)
	await _again(code, 2)

	if _role == "guest":
		var answer := await _client.resign(code)
		_require(answer["ok"], "resign: " + str(answer["error"]))
		var view := OnlineClient.view_of(code)
		_require(int(view["resigned"]) == int(view["you"]), "my resignation is recorded")
	else:
		await _until(func(): return int(OnlineClient.view_of(code)["resigned"]) >= 0, code)
		_open(code, -1)
		await _until(func(): return _stopped != "", code)
		_require(_stopped == "friend_resigned", "stopped because " + _stopped)
	_screen._rebuild()
	print("copy %s: done" % _role)
	get_tree().quit(0)


## The host invites; the guest types the code (in small letters).
func _meet() -> String:
	if _role == "host":
		_screen._invite.pressed.emit()
		await _until(func(): return not OnlineClient.matches().is_empty())
		var made: String = OnlineClient.matches().keys()[0]
		_write("code", made)
		await _until(func(): return OnlineClient.view_of(made)["status"] == "playing", made)
		return made
	var code := await _read("code")
	_screen._code_field.text = code.to_lower()
	_screen._join.pressed.emit()
	await _until(func(): return not OnlineClient.matches().is_empty())
	return code


func _open(code: String, count: int) -> void:
	_controller = MatchController.new()
	_controller.turn_started.connect(_on_turn)
	_controller.match_ended.connect(func(winner): _winner = winner)
	add_child(_controller)
	var from := OnlineClient.resume_index(code) if count < 0 else count
	_require(_controller.start(OnlineClient.record_for(code, from)), "the match opens")
	for gardener in _controller.gardeners:
		if gardener is RemoteGardener:
			gardener.stopped.connect(func(reason): _stopped = reason)


func _on_turn(_player: int) -> void:
	var human := _controller.current_gardener() as HumanGardener
	if human != null:
		var legal := _controller.state.legal_moves()
		human.choose.call_deferred(legal[(_controller.record.moves.size() * 37 + 11) % legal.size()])


## Plays the current game to its end; with leave_after >= 0, closes the screen once that many
## plantings are on the bed and opens it again a little later.
func _play(code: String, leave_after: int) -> void:
	_winner = -1
	_open(code, -1)
	while _winner < 0:
		await get_tree().process_frame
		_require(_stopped == "", "the match stopped: " + _stopped)
		if leave_after >= 0 and _controller.record.moves.size() >= leave_after:
			leave_after = -1
			_controller.queue_free()
			await get_tree().create_timer(1.0).timeout
			await _client.refresh(code)
			_open(code, -1)
			print("copy %s: came back at planting %d" % [_role, _controller.record.moves.size()])


func _settled(code: String) -> bool:
	return OnlineClient.entry(code)["outbox"].is_empty() and OnlineClient.view_of(code)["status"] == "over"


## Both copies must end with the same bed and score, and the server must agree.
func _finish_game(code: String, game: int) -> void:
	await _until(_settled.bind(code), code)
	var state := _controller.state
	var from_server := OnlineClient.record_for(code).state_at()
	_require(from_server.cells_string() == state.cells_string(), "the server has the same bed")
	var result := "%s %d:%d %d" % [state.cells_string(), state.score[0], state.score[1], _winner]
	_write("%s_game%d" % [_role, game], result)
	var other := await _read("%s_game%d" % ["guest" if _role == "host" else "host", game])
	_require(other == result, "the copies differ: %s / %s" % [result, other])
	print("copy %s: game %d finished %s as gardener %d" % [_role, game + 1, result,
		int(OnlineClient.view_of(code)["you"]) + 1])
	_controller.queue_free()


func _again(code: String, game: int) -> void:
	var seat := int(OnlineClient.view_of(code)["you"])
	var answer := await _client.rematch(code)
	_require(answer["ok"], "rematch: " + str(answer["error"]))
	await _until(func(): return int(OnlineClient.view_of(code)["game"]) == game, code)
	_require(int(OnlineClient.view_of(code)["you"]) == 1 - seat, "sides are swapped")


func _until(condition: Callable, refresh_code: String = "") -> void:
	while not condition.call():
		if refresh_code != "":
			await _client.refresh(refresh_code)
		await get_tree().create_timer(0.1).timeout


## Written under another name first, so the other copy never reads half a file.
func _write(file: String, text: String) -> void:
	var out := FileAccess.open(_folder.path_join(file + ".part"), FileAccess.WRITE)
	out.store_string(text)
	out.close()
	DirAccess.rename_absolute(_folder.path_join(file + ".part"), _folder.path_join(file))


func _read(file: String) -> String:
	while not FileAccess.file_exists(_folder.path_join(file)):
		await get_tree().create_timer(0.1).timeout
	return FileAccess.get_file_as_string(_folder.path_join(file))


func _require(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	printerr("FAIL copy %s: %s" % [_role, message])
	get_tree().quit(1)
