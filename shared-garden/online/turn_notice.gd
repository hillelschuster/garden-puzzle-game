class_name TurnNotice
extends RefCounted
## The "your turn" notice while the app is closed, on Android. No push service and no account:
## a small job (notice/android/) wakes about every 15 minutes, asks the match server, and shows
## a notification. The app writes it what to ask about, in its own private folder.

const FILE := "user://turn_notice.json"
const CLASS := "app.sharedgarden.turns.TurnCheck"
const PERMISSION := "android.permission.POST_NOTIFICATIONS"

static var _queued := false


static func supported() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func enabled() -> bool:
	return bool(Save.get_value("online", "notify", false))


static func set_enabled(on: bool) -> void:
	Save.set_value("online", "notify", on)
	if on and OS.get_name() == "Android":
		OS.request_permission(PERMISSION)  # the phone asks once; a no is kept by Android
	sync()


## Several changes in one frame are written once.
static func sync_soon() -> void:
	if not _queued and supported():
		_queued = true
		TurnNotice.sync.call_deferred()


static func sync() -> void:
	_queued = false
	if not supported():
		return
	var data := payload()
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()
	var job: Variant = JavaClassWrapper.wrap(CLASS)
	if job == null:
		return
	var context: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if enabled() and (not (data["matches"] as Array).is_empty() or data["session"] != ""):
		job.schedule(context)
	else:
		job.cancel(context)


## What the job needs: where to ask, for which matches, and the words to show.
static func payload() -> Dictionary:
	var list: Array = []
	var all := OnlineClient.matches()
	for code in all:
		var saved: Dictionary = all[code]
		var view: Dictionary = saved.get("view", {})
		if view.is_empty() or not OnlineClient.is_active(saved):
			continue
		if view["status"] == "over" and view["you_rematch"]:
			continue
		list.append({"code": code, "key": saved["key"], "seen_rev": int(view["rev"]),
			"name": str(saved.get("friend", ""))})
	var seen: Array = []
	for invite in OnlineAccount.invites():
		seen.append(invite["id"])
	var words := {}
	for key in ["turn", "turn_name", "rematch", "resigned", "invite"]:
		words[key] = Strings.t("online.notice_" + key)
	words["title"] = Strings.t("shell.title")
	words["channel"] = Strings.t("online.notice_channel")
	return {"server": OnlineConfig.server_url() if enabled() else "", "session": OnlineAccount.token() if enabled() else "",
		"matches": list if enabled() else [], "seen_invites": seen, "words": words}
