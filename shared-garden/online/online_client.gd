class_name OnlineClient
extends Node
## Talks to the friend-match server (server/) and remembers this phone's matches in
## Save section "online". It sits under the tree root, not in a screen, so a planting is still
## sent after the screen closes; what could not be sent is kept and tried again.
## No names or accounts: each match has its own random key.

signal match_changed(code: String)
## The server would not take a planting made here; the screen no longer matches it.
signal move_refused(code: String)

const RULES := 1
const SECTION := "online"
const RETRY_SECONDS := 5.0

static var _shared: OnlineClient
## Why a match screen was just left, for the friends screen to say ("" = nothing to say).
static var notice := ""

var _sending: Dictionary = {}  ## codes whose outbox is being sent


static func shared() -> OnlineClient:
	if not is_instance_valid(_shared):
		_shared = OnlineClient.new()
		_shared.name = "OnlineClient"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


func _ready() -> void:
	var retry := Timer.new()
	retry.wait_time = RETRY_SECONDS
	retry.autostart = true
	retry.timeout.connect(_retry)
	add_child(retry)


## Runs a coroutine such as join.bind(code) and hands the answer to `done`, unless the screen
## that asked has been closed in the meantime.
func run(action: Callable, done: Callable) -> void:
	var answer: Variant = await action.call()
	if done.is_valid():
		done.call(answer)


# ---- what this phone knows ---------------------------------------------------

## code -> {key, view, seen_game, seen, recorded, outbox, created}
static func matches() -> Dictionary:
	return (Save.get_value(SECTION, "matches", {}) as Dictionary).duplicate(true)


static func entry(code: String) -> Dictionary:
	return matches().get(code, {})


## The match as the server last told it: {code, game, you, status, moves, resigned (-1 = nobody),
## you_rematch, friend_rematch, rev}. Empty if unknown.
static func view_of(code: String) -> Dictionary:
	return entry(code).get("view", {})


static func _put(code: String, data: Dictionary) -> void:
	var all := matches()
	all[code] = data
	Save.set_value(SECTION, "matches", all)


static func _erase(code: String) -> void:
	var all := matches()
	all.erase(code)
	Save.set_value(SECTION, "matches", all)


static func _clean(data: Dictionary) -> Dictionary:
	var moves: Array = []
	for m in data.get("moves", []):
		moves.append(int(m))
	var resigned: Variant = data.get("resigned")
	var offers: Dictionary = data.get("rematch", {})
	return {
		"code": str(data.get("code", "")), "game": int(data.get("game", 0)),
		"you": int(data.get("you", 0)), "status": str(data.get("status", "")), "moves": moves,
		"resigned": -1 if resigned == null else int(resigned),
		"you_rematch": bool(offers.get("you", false)), "friend_rematch": bool(offers.get("friend", false)),
		"rev": int(data.get("rev", 0)),
	}


## Keeps a newer view from the server; an older answer arriving late is ignored.
func _store(code: String, data: Dictionary) -> void:
	var saved := entry(code)
	if saved.is_empty():
		return
	var view := _clean(data)
	var old: Dictionary = saved.get("view", {})
	if not old.is_empty() and int(view["rev"]) <= int(old["rev"]):
		return
	saved["view"] = view
	_put(code, saved)
	match_changed.emit(code)


## The screen has shown `count` plantings of a game. Finished games are noted so they are
## added to the history once.
func mark_seen(code: String, game: int, count: int, over: bool = false) -> void:
	var saved := entry(code)
	if saved.is_empty():
		return
	saved["seen_game"] = game
	saved["seen"] = count
	if over:
		saved["recorded"] = game
	_put(code, saved)


func mark_recorded(code: String, game: int) -> void:
	var saved := entry(code)
	if not saved.is_empty():
		saved["recorded"] = game
		_put(code, saved)


# ---- a match on screen -------------------------------------------------------

## The server's plantings, followed by ours that are still waiting to be sent, so that a match
## reopened without a connection shows what was already planted.
static func known_moves(code: String) -> Array:
	var saved := entry(code)
	var view: Dictionary = saved.get("view", {})
	if view.is_empty():
		return []
	var moves: Array = (view["moves"] as Array).duplicate()
	var state := GardenState.new_game()
	for m in moves:
		state.apply(int(m))
	for waiting in saved.get("outbox", []):
		if int(waiting["game"]) != int(view["game"]) or int(waiting["ply"]) < moves.size():
			continue
		# Turns with no free plot pass by themselves and are not in the outbox.
		while moves.size() < int(waiting["ply"]) and state.is_legal(Garden.SKIP):
			state.apply(Garden.SKIP)
			moves.append(Garden.SKIP)
		if moves.size() != int(waiting["ply"]) or not state.is_legal(int(waiting["move"])):
			break
		state.apply(int(waiting["move"]))
		moves.append(int(waiting["move"]))
	return moves


## How many plantings to start the screen with: those already seen here and at least up to
## our own last one. The friend's newer ones are then played out one by one.
static func resume_index(code: String) -> int:
	var saved := entry(code)
	var view: Dictionary = saved.get("view", {})
	if view.is_empty():
		return 0
	var moves := known_moves(code)
	var seen := int(saved.get("seen", 0)) if int(saved.get("seen_game", -1)) == int(view["game"]) else 0
	var state := GardenState.new_game()
	for i in moves.size():
		var mine := state.to_move() == int(view["you"]) and int(moves[i]) != Garden.SKIP
		state.apply(int(moves[i]))
		if mine:
			seen = maxi(seen, i + 1)
	return mini(seen, moves.size())


## The record for the match or result screen, with the first `count` plantings (-1 = all).
static func record_for(code: String, count: int = -1) -> MatchRecord:
	var view := view_of(code)
	var record := MatchRecord.new()
	var friend := {"type": "remote", "code": code, "game": int(view["game"])}
	record.seats = [{"type": "human"}, friend] if int(view["you"]) == 0 else [friend, {"type": "human"}]
	var moves := known_moves(code)
	for i in (moves.size() if count < 0 else mini(count, moves.size())):
		record.moves.append(int(moves[i]))
	record.meta = {"mode": "online", "code": code, "game": int(view["game"])}
	return record


# ---- server calls ------------------------------------------------------------
# Each returns {"ok": bool, "code": String, "error": String}.

func create_match() -> Dictionary:
	var key := _new_key()
	var reply := await _request(HTTPClient.METHOD_POST, "/v1/matches", key, {"rules": RULES})
	return _joined(reply, key)


func join(code: String) -> Dictionary:
	code = normalize(code)
	if not entry(code).is_empty():
		return await refresh(code)
	if code.length() != 6 or not _is_code(code):
		return _answer(code, "no_such_match")
	# The key is kept before asking, so a lost answer can be asked for again.
	var keys: Dictionary = Save.get_value(SECTION, "joining", {})
	var key: String = keys.get(code, _new_key())
	keys[code] = key
	Save.set_value(SECTION, "joining", keys)
	var reply := await _request(HTTPClient.METHOD_POST, "/v1/matches/%s/join" % code, key, {"rules": RULES})
	return _joined(reply, key)


## Sends anything still waiting, then fetches the match.
func refresh(code: String) -> Dictionary:
	await flush(code)
	var saved := entry(code)
	if saved.is_empty():
		return _answer(code, "no_such_match")
	var reply := await _request(HTTPClient.METHOD_GET, "/v1/matches/" + code, saved["key"])
	return _took(code, reply)


func queue_move(code: String, game: int, ply: int, move: int) -> void:
	var saved := entry(code)
	if saved.is_empty():
		return
	var view: Dictionary = saved.get("view", {})
	if int(view.get("game", -1)) == game and (view.get("moves", []) as Array).size() > ply:
		return  # the server has it already
	var outbox: Array = saved.get("outbox", [])
	for waiting in outbox:
		if int(waiting["game"]) == game and int(waiting["ply"]) == ply:
			return
	outbox.append({"game": game, "ply": ply, "move": move})
	saved["outbox"] = outbox
	_put(code, saved)
	flush(code)


## Sends the waiting plantings in order. Stops if the server can't be reached.
func flush(code: String) -> void:
	await _until_idle(code)
	_sending[code] = true
	while true:
		var saved := entry(code)
		var outbox: Array = saved.get("outbox", [])
		if outbox.is_empty():
			break
		var next: Dictionary = outbox[0]
		var reply := await _request(HTTPClient.METHOD_POST, "/v1/matches/%s/moves" % code, saved["key"],
			{"game": int(next["game"]), "ply": int(next["ply"]), "move": int(next["move"])})
		var status: int = reply["status"]
		if status == 0 or status >= 500 or status == 429:
			break  # try again later
		saved = entry(code)
		if saved.is_empty():
			break
		outbox = saved.get("outbox", [])
		if status == 200:
			outbox.pop_front()
		else:
			outbox.clear()  # refused (the friend resigned, say): the server's view wins
		saved["outbox"] = outbox
		_put(code, saved)
		if status == 200:
			_store(code, reply["data"])
		else:
			var fresh := await _request(HTTPClient.METHOD_GET, "/v1/matches/" + code, saved["key"])
			if fresh["status"] == 200:
				_store(code, fresh["data"])
			match_changed.emit(code)
			move_refused.emit(code)
			break
	_sending.erase(code)


## Also cancels a match nobody has joined yet.
func resign(code: String) -> Dictionary:
	return await _act(code, "resign")


## Asks for another game with sides swapped; it starts once both have asked.
func rematch(code: String) -> Dictionary:
	return await _act(code, "rematch")


## Takes a match off this phone's list.
func forget(code: String) -> void:
	_erase(code)
	match_changed.emit(code)


static func normalize(code: String) -> String:
	return code.to_upper().replace(" ", "").replace("-", "").strip_edges()


func _act(code: String, action: String) -> Dictionary:
	await flush(code)
	var saved := entry(code)
	if saved.is_empty():
		return _answer(code, "no_such_match")
	var view: Dictionary = saved.get("view", {})
	var reply := await _request(HTTPClient.METHOD_POST, "/v1/matches/%s/%s" % [code, action], saved["key"],
		{"game": int(view.get("game", 0))})
	if reply["status"] == 200 and reply["data"].get("status") == "cancelled":
		forget(code)
		return _answer(code, "")
	return _took(code, reply)


func _until_idle(code: String) -> void:
	if not is_inside_tree():
		await tree_entered
	while _sending.has(code):
		await get_tree().process_frame


func _retry() -> void:
	if OnlineConfig.server_url().is_empty():
		return
	var all := matches()
	for code in all:
		if not (all[code].get("outbox", []) as Array).is_empty() and not _sending.has(code):
			flush(code)


func _joined(reply: Dictionary, key: String) -> Dictionary:
	var data: Dictionary = reply["data"]
	var code := str(data.get("code", ""))
	if reply["status"] not in [200, 201] or code.is_empty():
		return _answer("", _error(reply))
	_put(code, {"key": key, "view": _clean(data), "seen_game": 0, "seen": 0, "recorded": -1,
		"outbox": [], "created": int(Time.get_unix_time_from_system())})
	var keys: Dictionary = Save.get_value(SECTION, "joining", {})
	keys.erase(code)
	Save.set_value(SECTION, "joining", keys)
	match_changed.emit(code)
	return _answer(code, "")


func _took(code: String, reply: Dictionary) -> Dictionary:
	if reply["status"] == 200:
		_store(code, reply["data"])
		return _answer(code, "")
	if reply["status"] == 404:
		var saved := entry(code)
		if not saved.is_empty():
			saved["expired"] = true
			_put(code, saved)
			match_changed.emit(code)
	return _answer(code, _error(reply))


static func _answer(code: String, error: String) -> Dictionary:
	return {"ok": error.is_empty(), "code": code, "error": error}


static func _error(reply: Dictionary) -> String:
	if reply["status"] == 0:
		return "offline"
	return str(reply["data"].get("error", "server"))


static func _new_key() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


static func _is_code(code: String) -> bool:
	for letter in code:
		if not "ABCDEFGHJKMNPQRSTUVWXYZ23456789".contains(letter):
			return false
	return true


## {"status": int (0 = not reached), "data": Dictionary}
func _request(method: HTTPClient.Method, path: String, key: String, body: Variant = null) -> Dictionary:
	var failed := {"status": 0, "data": {}}
	if not is_inside_tree():
		await tree_entered
	var server := OnlineConfig.server_url()
	if server.is_empty():
		return failed
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var headers := PackedStringArray(["Authorization: Bearer " + key])
	var text := ""
	if body != null:
		headers.append("Content-Type: application/json")
		text = JSON.stringify(body)
	if http.request(server + path, headers, method, text) != OK:
		http.queue_free()
		return failed
	var result: Array = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return failed
	var json := JSON.new()
	var data: Variant = {}
	if json.parse((result[3] as PackedByteArray).get_string_from_utf8()) == OK:
		data = json.data
	return {"status": int(result[1]), "data": data if data is Dictionary else {}}
