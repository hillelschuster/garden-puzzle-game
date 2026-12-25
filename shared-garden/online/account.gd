class_name OnlineAccount
extends RefCounted
## The optional account: signing in with Google or Apple, the gardener name, finding and
## inviting players, blocking, reporting and deleting. Playing by code needs none of it.
## Kept in Save section "account": the session, a copy of the profile, and what the server offers.
## Each call returns {"ok": bool, "error": String, "data": Dictionary}.

const SECTION := "account"
const PENDING_SECONDS := 600


static func token() -> String:
	return str(Save.get_value(SECTION, "token", ""))


static func signed_in() -> bool:
	return not token().is_empty()


## {provider, name, findable, invites: [{id, from, code, at}], blocked: [{id, name}]} or {}.
static func me() -> Dictionary:
	return (Save.get_value(SECTION, "me", {}) as Dictionary).duplicate(true)


static func my_name() -> String:
	return str(me().get("name", ""))


static func invites() -> Array:
	return me().get("invites", []) if signed_in() else []


## The sign-ins the server offers, as last told ([] until the owner sets one up).
static func providers() -> Array:
	return Save.get_value(SECTION, "providers", [])


static func contact() -> String:
	return str(Save.get_value(SECTION, "contact", ""))


static func privacy_url() -> String:
	return OnlineConfig.server_url() + "/privacy"


static func support_url() -> String:
	return OnlineConfig.server_url() + "/support"


static func fetch_info() -> Dictionary:
	var reply := await OnlineClient.shared().request(HTTPClient.METHOD_GET, "/v1/health", "")
	var data: Dictionary = reply["data"]
	if reply["status"] == 200 and data.get("sign_in") is Array:
		Save.set_value(SECTION, "providers", data["sign_in"])
		Save.set_value(SECTION, "contact", str(data.get("contact", "")))
		return _answer("", data)
	return _answer(OnlineClient._error(reply))


# ---- signing in --------------------------------------------------------------

## The sign-in waiting for its six digits, kept so that leaving for the browser loses nothing.
static func pending() -> Dictionary:
	var kept: Dictionary = Save.get_value(SECTION, "pending", {})
	if kept.is_empty() or int(Time.get_unix_time_from_system()) - int(kept.get("at", 0)) > PENDING_SECONDS:
		return {}
	return kept


## data.url is the page to open in the browser.
static func start_sign_in(provider: String) -> Dictionary:
	var reply := await OnlineClient.shared().request(HTTPClient.METHOD_POST, "/v1/auth/start", "",
		{"provider": provider})
	var data: Dictionary = reply["data"]
	if reply["status"] != 200 or not str(data.get("url", "")).begins_with("https://"):
		return _answer(OnlineClient._error(reply))
	Save.set_value(SECTION, "pending", {"flow": str(data["flow"]), "poll": str(data["poll"]),
		"provider": provider, "at": int(Time.get_unix_time_from_system())})
	return _answer("", data)


static func cancel_sign_in() -> void:
	Save.set_value(SECTION, "pending", {})


static func finish_sign_in(digits: String) -> Dictionary:
	var kept := pending()
	if kept.is_empty():
		return _answer("sign_in_expired")
	var reply := await OnlineClient.shared().request(HTTPClient.METHOD_POST, "/v1/auth/finish", "",
		{"flow": kept["flow"], "poll": kept["poll"], "code": digits.strip_edges()})
	var data: Dictionary = reply["data"]
	if reply["status"] != 201 or str(data.get("token", "")).is_empty():
		var error := OnlineClient._error(reply)
		if error in ["sign_in_expired", "banned"]:
			cancel_sign_in()
		return _answer(error)
	cancel_sign_in()
	Save.set_value(SECTION, "token", str(data["token"]))
	_keep(data.get("me", {}))
	return _answer("")


# ---- the gardener ------------------------------------------------------------

static func refresh() -> Dictionary:
	if not signed_in():
		return _answer("signed_out")
	return await _call(HTTPClient.METHOD_GET, "/v1/me")


static func choose_name(gardener: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/me/name", {"name": gardener})


static func set_findable(findable: bool) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/me/findable", {"findable": findable})


## data.players: names that begin like `text` (three letters at least).
static func search(text: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_GET, "/v1/players?q=" + text.strip_edges().uri_encode())


static func invite(to: String, code: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/invites", {"to": to, "code": code})


## The invite is done with, whether it was taken up or not.
static func answer_invite(id: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/invites/answer", {"id": id})


static func block(gardener: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/blocks", {"name": gardener})


static func unblock(id: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/blocks/remove", {"id": id})


## reason: "name" or "behaviour".
static func report(gardener: String, reason: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/reports", {"name": gardener, "reason": reason})


## Signs out here even if the server can't be told.
static func sign_out() -> Dictionary:
	var answer := await _call(HTTPClient.METHOD_POST, "/v1/me/signout", {})
	forget()
	return answer


static func delete_account() -> Dictionary:
	var answer := await _call(HTTPClient.METHOD_POST, "/v1/me/delete", {"confirm": true})
	if answer["ok"]:
		forget()
	return answer


## Signs this phone out without asking the server.
static func forget() -> void:
	Save.set_value(SECTION, "token", "")
	Save.set_value(SECTION, "me", {})
	TurnNotice.sync_soon()


# ---- inside ------------------------------------------------------------------

static func _call(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	var session := token()
	if session.is_empty():
		return _answer("signed_out")
	var reply := await OnlineClient.shared().request(method, path, session, body)
	var data: Dictionary = reply["data"]
	if reply["status"] == 401 and data.get("error") == "signed_out":
		if token() == session:
			forget()
		return _answer("signed_out")
	if reply["status"] not in [200, 201] or data.has("error"):
		return _answer(OnlineClient._error(reply))
	if data.has("invites") and token() == session:  # a profile, and still wanted
		_keep(data)
	return _answer("", data)


static func _keep(profile: Dictionary) -> void:
	Save.set_value(SECTION, "me", profile)
	TurnNotice.sync_soon()


static func _answer(error: String, data: Dictionary = {}) -> Dictionary:
	return {"ok": error.is_empty(), "error": error, "data": data}
