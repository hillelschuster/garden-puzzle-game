class_name OnlineClient
extends Node
## Talks to the friend-match server (server/) and remembers this phone's matches in
## Save section "online". It sits under the tree root, not in a screen, so a planting is still
## sent after the screen closes; what could not be sent is kept and tried again.
## No names or accounts: each match has its own random key.

signal match_changed(code: String)
## The server would not take a planting made here; the screen no longer matches it.
signal move_refused(code: String)
## The server could be reached again, or can't be any more.
signal connection_changed(reachable: bool)

const RULES := 1
const SECTION := "online"
const RETRY_SECONDS := 5.0
## A finished match is asked about for this long, in case the friend wants a rematch.
const REMATCH_WATCH_SECONDS := 7 * 24 * 3600

static var _shared: OnlineClient
## Why a match screen was just left, for the friends screen to say ("" = nothing to say).
static var notice := ""
## False from a call that got no answer until the next one that does.
static var reachable := true
## Tests only: func(method, path, key, body) -> {"status": int, "data": Dictionary}
static var fake := Callable()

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


## The phone's own notices: going to the background and coming back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		TurnNotice.sync()
	elif what == NOTIFICATION_APPLICATION_RESUMED and not OnlineConfig.server_url().is_empty():
		refresh_active()


## Runs a coroutine such as join.bind(code) and hands the answer to `done`, unless the screen
## that asked has been closed in the meantime.
func run(action: Callable, done: Callable) -> void:
	var answer: Variant = await action.call()
	if done.is_valid():
		done.call(answer)


# ---- what this phone knows ---------------------------------------------------

## code -> {key, view, seen_game, seen, recorded, outbox, created, changed, friend}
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
	TurnNotice.sync_soon()


static func _erase(code: String) -> void:
	var all := matches()
	all.erase(code)
	Save.set_value(SECTION, "matches", all)
	TurnNotice.sync_soon()


## The friend's gardener name, when the match began from an invite ("" = a code was passed on).
static func friend_of(code: String) -> String:
	return str(entry(code).get("friend", ""))


static func set_friend(code: String, name: String) -> void:
	var saved := entry(code)
	if not saved.is_empty():
		saved["friend"] = name
		_put(code, saved)


## "turn", "rematch" (the friend asks for one) or "" when nothing waits for this gardener.
static func needs_you(code: String) -> String:
	var saved := entry(code)
	var view: Dictionary = saved.get("view", {})
	if view.is_empty() or saved.get("expired", false):
		return ""
	if view["status"] == "playing":
		var state := record_for(code).state_at()
		return "turn" if not state.is_over() and state.to_move() == int(view["you"]) else ""
	if view["status"] == "over" and view["friend_rematch"] and not view["you_rematch"]:
		return "rematch"
	return ""


static func waiting_for_you() -> int:
	var count := 0
	for code in matches():
		if needs_you(code) != "":
			count += 1
	return count


## True while the server may still have news about a match.
static func is_active(saved: Dictionary) -> bool:
	if saved.get("expired", false):
		return false
	var view: Dictionary = saved.get("view", {})
	if view.get("status") != "over":
		return true
	var changed := int(saved.get("changed", saved.get("created", 0)))
	return int(Time.get_unix_time_from_system()) - changed < REMATCH_WATCH_SECONDS


func refresh_active() -> void:
	var all := matches()
	for code in all:
		if is_active(all[code]):
			refresh(code)


## Adds a finished match to the history, once, whichever screen (or none) showed its end.
func record_if_finished(code: String) -> void:
	var saved := entry(code)
	var view: Dictionary = saved.get("view", {})
	if view.is_empty() or view["status"] != "over" or int(view["resigned"]) >= 0:
		return
	var game := int(view["game"])
	if int(saved.get("recorded", -1)) == game:
		return
	var record := record_for(code)
	var state := record.state_at()
	if state.is_over():
		Save.add_finished_match(record, state.winner())
		mark_recorded(code, game)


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
	saved["changed"] = int(Time.get_unix_time_from_system())
	saved.erase("expired")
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
	var reply := await request(HTTPClient.METHOD_POST, "/v1/matches", key, {"rules": RULES})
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
	var reply := await request(HTTPClient.METHOD_POST, "/v1/matches/%s/join" % code, key, {"rules": RULES})
	return _joined(reply, key)


## Sends anything still waiting, then fetches the match.
func refresh(code: String) -> Dictionary:
	await flush(code)
	var saved := entry(code)
	if saved.is_empty():
		return _answer(code, "no_such_match")
	var reply := await request(HTTPClient.METHOD_GET, "/v1/matches/" + code, saved["key"])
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


## Sends the waiting plantings in order. Stops, and tries again later, when the server can't
## be reached or what answered isn't it (a hotel's sign-in page, say).
func flush(code: String) -> void:
	await _until_idle(code)
	_sending[code] = true
	while true:
		var saved := entry(code)
		var outbox: Array = saved.get("outbox", [])
		if outbox.is_empty():
			break
		var next: Dictionary = outbox[0]
		var reply := await request(HTTPClient.METHOD_POST, "/v1/matches/%s/moves" % code, saved["key"],
			{"game": int(next["game"]), "ply": int(next["ply"]), "move": int(next["move"])})
		var status: int = reply["status"]
		var taken := status == 200 and _is_view(reply["data"], code)
		var refused: bool = status >= 400 and status < 500 and status != 429 and reply["data"].has("error")
		if not taken and not refused:
			break
		saved = entry(code)
		if saved.is_empty():
			break
		outbox = saved.get("outbox", [])
		if taken:
			outbox.pop_front()
		else:
			outbox.clear()  # refused (the friend resigned, say): the server's view wins
		saved["outbox"] = outbox
		_put(code, saved)
		if taken:
			_store(code, reply["data"])
			match_changed.emit(code)
		else:
			var fresh := await request(HTTPClient.METHOD_GET, "/v1/matches/" + code, saved["key"])
			_took(code, fresh)
			match_changed.emit(code)
			move_refused.emit(code)
			break
	_sending.erase(code)


## Also cancels a match nobody has joined yet.
func resign(code: String) -> Dictionary:
	return await _act(code, "resign")


## Asks for another game with sides swapped; it starts once both have asked.
func rematch(code: String) -> Dictionary:
	record_if_finished(code)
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
	var reply := await request(HTTPClient.METHOD_POST, "/v1/matches/%s/%s" % [code, action], saved["key"],
		{"game": int(view.get("game", 0))})
	var cancelled: bool = reply["status"] == 200 and reply["data"].get("status") == "cancelled"
	# Cancelling again after the answer got lost finds nothing: that is what was wanted.
	var already: bool = action == "resign" and view.get("status") == "waiting" and _is_gone(reply)
	if cancelled or already:
		forget(code)
		return _answer(code, "")
	if reply["status"] == 409 and reply["data"].get("error") == "old_game":
		await refresh(code)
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
	if reply["status"] not in [200, 201] or code.is_empty() or not _is_view(data, code):
		return _answer("", _error(reply))
	var now := int(Time.get_unix_time_from_system())
	_put(code, {"key": key, "view": _clean(data), "seen_game": 0, "seen": 0, "recorded": -1,
		"outbox": [], "created": now, "changed": now})
	var keys: Dictionary = Save.get_value(SECTION, "joining", {})
	keys.erase(code)
	Save.set_value(SECTION, "joining", keys)
	match_changed.emit(code)
	return _answer(code, "")


func _took(code: String, reply: Dictionary) -> Dictionary:
	if reply["status"] == 200 and _is_view(reply["data"], code):
		_store(code, reply["data"])
		return _answer(code, "")
	if _is_gone(reply):
		var saved := entry(code)
		if not saved.is_empty() and not saved.get("expired", false):
			saved["expired"] = true
			saved["outbox"] = []
			_put(code, saved)
			match_changed.emit(code)
	return _answer(code, _error(reply))


## A match as the server describes one, and the one that was asked about.
static func _is_view(data: Dictionary, code: String) -> bool:
	return str(data.get("code", "")) == code and str(data.get("status", "")) in ["waiting", "playing", "over"] \
		and data.get("moves") is Array and data.has("rev")


## Only the server's own words say a match is gone; a stray 404 from a network doesn't.
static func _is_gone(reply: Dictionary) -> bool:
	return str(reply["data"].get("error", "")) in ["no_such_match", "not_your_match"]


static func _answer(code: String, error: String) -> Dictionary:
	return {"ok": error.is_empty(), "code": code, "error": error}


static func _error(reply: Dictionary) -> String:
	# No answer, or a friendly page from something that isn't our server.
	if reply["status"] == 0 or (reply["status"] < 300 and not reply["data"].has("error")):
		return "offline"
	return str(reply["data"].get("error", "server"))


static func _new_key() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


static func _is_code(code: String) -> bool:
	for letter in code:
		if not "ABCDEFGHJKMNPQRSTUVWXYZ23456789".contains(letter):
			return false
	return true


## One call to the server, also used for accounts.
## {"status": int (0 = not reached), "data": Dictionary}
func request(method: HTTPClient.Method, path: String, key: String, body: Variant = null) -> Dictionary:
	if not is_inside_tree():
		await tree_entered
	var reply := await _send(method, path, key, body)
	var now: bool = reply["status"] != 0 and reply["status"] < 500
	if now != reachable:
		reachable = now
		connection_changed.emit(now)
	return reply


func _send(method: HTTPClient.Method, path: String, key: String, body: Variant) -> Dictionary:
	var failed := {"status": 0, "data": {}}
	if fake.is_valid():
		return fake.call(method, path, key, body)
	var server := OnlineConfig.server_url()
	if server.is_empty():
		return failed
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var headers := PackedStringArray()
	if not key.is_empty():
		headers.append("Authorization: Bearer " + key)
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
