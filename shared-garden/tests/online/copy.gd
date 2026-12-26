extends Node
## One of two test copies of the app, started by server/ci_test.sh with
##   COPY=host|guest  EXCHANGE=<shared folder>  SHARED_GARDEN_SERVER=<url>
##   AUTH_TEST_PRIVATE=<key file that stands in for Google>
## With LIVE=1 (tools/ci/live_check.sh) they play the matches on the live server, more slowly so
## its per-address limits hold, and skip the accounts part, which needs a real Google sign-in.
## and its own user data folder. Together they: invite and join through the friends screen,
## finish a match (the guest plants once without a connection), rematch with sides swapped and
## finish that (the guest closes the screen halfway and comes back), then start a third game in
## which the guest resigns. Then both sign in, the host finds the guest by name and invites
## them, the guest accepts, and at the end blocks the host and deletes their account.

var _role := OS.get_environment("COPY")
var _folder := OS.get_environment("EXCHANGE")
var _client: OnlineClient
var _screen: Control
var _controller: MatchController
var _winner := -1
var _stopped := ""
var _go_offline := _role == "guest"  ## plant once with the server out of reach
var _was_offline := false
var _live := OS.get_environment("LIVE") == "1"
var _wait := 1.0 if _live else 0.1  ## seconds between looks at the server while waiting


func _ready() -> void:
	RemoteGardener.show_delay = 0.0
	var poll: float = 1.5 if _live else 0.2
	RemoteGardener.poll_seconds = [poll, poll, poll]
	get_tree().create_timer(420.0 if _live else 150.0).timeout.connect(_fail.bind("timed out"))
	_client = OnlineClient.shared()
	_screen = load("res://online/friends_screen.tscn").instantiate()
	add_child(_screen)
	var code := await _meet()

	await _play(code, -1)
	await _finish_game(code, 0)
	await _until(func(): return _role == "host" or _was_offline)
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
		_controller.queue_free()
	_screen._rebuild()
	if not _live:
		await _by_name()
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
		if _go_offline and _controller.record.moves.size() >= 4:
			_go_offline = false
			_drop_connection(str(_controller.record.meta["code"]))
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


## The server goes out of reach, a planting is made, and later the connection comes back.
func _drop_connection(code: String) -> void:
	var server := OS.get_environment("SHARED_GARDEN_SERVER")
	OS.set_environment("SHARED_GARDEN_SERVER", "http://127.0.0.1:1")
	var cut_off := func() -> bool:
		return not OnlineClient.reachable and not OnlineClient.entry(code)["outbox"].is_empty()
	await _until(cut_off)
	_require(OnlineClient.known_moves(code).size() > OnlineClient.view_of(code)["moves"].size(),
		"the waiting planting stays on the bed")
	OS.set_environment("SHARED_GARDEN_SERVER", server)
	await _until(func(): return OnlineClient.entry(code)["outbox"].is_empty(), code)
	_require(OnlineClient.reachable, "the connection is noticed again")
	_was_offline = true
	print("copy %s: planted without a connection; sent when it came back" % _role)


# ---- accounts ----------------------------------------------------------------

func _by_name() -> void:
	var server := OS.get_environment("SHARED_GARDEN_SERVER")
	await _sign_in(server)
	var mine := "%s %d" % [_role.capitalize(), Time.get_ticks_usec() % 1000000]
	var named := await OnlineAccount.choose_name(mine)
	_require(named["ok"], "name: " + str(named["error"]))
	_write(_role + "_name", mine)
	var other := await _read(("guest" if _role == "host" else "host") + "_name")

	if _role == "host":
		_screen._find_field.text = other
		_screen._on_find()
		await _until(func(): return _screen._found.get_child_count() > 0)
		_screen._on_invite_name(other)
		await _until(func(): return _with_friend(other) != "")
		var code := _with_friend(other)
		await _until(func(): return OnlineClient.view_of(code)["status"] == "playing", code)
		_screen._rebuild()
		await _read("guest_blocked")
		var found := await OnlineAccount.search(other)
		_require(found["ok"] and found["data"]["players"] == [], "a player who blocked me stays hidden")
		_write("host_done", "yes")
	else:
		while OnlineAccount.invites().is_empty():
			await OnlineAccount.refresh()
			await get_tree().create_timer(0.2).timeout
		var invite: Dictionary = OnlineAccount.invites()[0]
		_require(str(invite["from"]) == other, "the invite is from the host")
		_screen._rebuild()
		_screen._on_accept(invite)
		await _until(func(): return _with_friend(other) != "")
		await _until(func(): return OnlineAccount.invites().is_empty())
		var blocked := await OnlineAccount.block(other)
		_require(blocked["ok"], "block: " + str(blocked["error"]))
		var reported := await OnlineAccount.report(other, "behaviour")
		_require(reported["ok"], "report: " + str(reported["error"]))
		_write("guest_blocked", "yes")
		await _read("host_done")
		var deleted := await OnlineAccount.delete_account()
		_require(deleted["ok"] and not OnlineAccount.signed_in(), "delete: " + str(deleted["error"]))
	print("copy %s: found, invited and blocked by name" % _role)


## The code of the match against this gardener, or "".
func _with_friend(name: String) -> String:
	for code in OnlineClient.matches():
		if OnlineClient.friend_of(code) == name:
			return code
	return ""


## The app starts a sign-in; this test then plays the browser and Google.
func _sign_in(server: String) -> void:
	await OnlineAccount.fetch_info()
	_require("google" in OnlineAccount.providers(), "the server offers Google")
	var started := await OnlineAccount.start_sign_in("google")
	_require(started["ok"], "start: " + str(started["error"]))
	var nonce := str(started["data"]["url"]).get_slice("nonce=", 1).get_slice("&", 0)
	var claims := {"iss": "https://accounts.google.com", "aud": "test-google", "sub": "copy-" + _role,
		"nonce": nonce, "exp": int(Time.get_unix_time_from_system()) + 600}
	var head := _base64url(JSON.stringify({"alg": "RS256", "kid": "test"}).to_utf8_buffer())
	var signed := head + "." + _base64url(JSON.stringify(claims).to_utf8_buffer())
	var key := CryptoKey.new()
	var loaded := key.load_from_string(FileAccess.get_file_as_string(OS.get_environment("AUTH_TEST_PRIVATE")))
	_require(loaded == OK, "the test key loads")
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(signed.to_utf8_buffer())
	var signature := Crypto.new().sign(HashingContext.HASH_SHA256, hasher.finish(), key)

	var http := HTTPRequest.new()
	add_child(http)
	http.request(server + "/v1/auth/callback/google", ["Content-Type: application/x-www-form-urlencoded"],
		HTTPClient.METHOD_POST, "state=%s&id_token=%s.%s" % [OnlineAccount.pending()["flow"], signed,
		_base64url(signature)])
	var result: Array = await http.request_completed
	http.queue_free()
	var page := (result[3] as PackedByteArray).get_string_from_utf8()
	var digits := page.get_slice("class=\"digits\">", 1).get_slice("<", 0)
	var finished := await OnlineAccount.finish_sign_in(digits)
	_require(finished["ok"], "finish: %s (%s)" % [finished["error"], result[1]])


static func _base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").replace("=", "")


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
		await get_tree().create_timer(_wait).timeout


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
