extends RefCounted
## Pictures of the online screens with something in them: friends with an invite and matches,
## the gardener screen signed out and in, and a friend match with its bar. A stand-in answers
## for the server while they are taken.

const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224]
const ME := {"provider": "google", "name": "Iris Moss", "findable": true,
	"invites": [{"id": "1", "from": "Fern Gully", "code": "ABC234", "at": 0}],
	"blocked": [{"id": "ab", "name": "Weed"}]}


static func shots() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	if not OS.get_environment("SHOTS_DIR").is_empty():
		tree.root.add_child.call_deferred(Camera.new())
	return []


class Camera extends Node:
	func _ready() -> void:
		var folder := OS.get_environment("SHOTS_DIR")
		OnlineClient.fake = func(_method, path: String, _key, _body):
			if path == "/v1/health":
				return {"status": 200, "data": {"ok": true, "sign_in": ["google", "apple"], "contact": "help@example.org"}}
			if path == "/v1/me":
				return {"status": 200, "data": ME}
			return {"status": 409, "data": {"error": "old_game"}}
		var now := int(Time.get_unix_time_from_system())
		var games := {"SHOT23": ["Sage", "playing", SAMPLE.slice(0, 4), 200], "SHOT24": ["Thyme", "over", [], 9000]}
		for code in games:
			var view := {"code": code, "game": 0, "you": 0, "status": games[code][1], "moves": games[code][2],
				"resigned": 1 if games[code][1] == "over" else -1, "you_rematch": false, "friend_rematch": true, "rev": 2}
			OnlineClient._put(code, {"key": "0".repeat(32), "view": view, "seen_game": 0, "seen": 0,
				"recorded": -1, "outbox": [], "created": now, "changed": now - games[code][3], "friend": games[code][0]})
		await _take(folder, "online_friends", "friends", Vector2i(390, 1500), ME)
		await _take(folder, "online_account_signed_out", "account", Vector2i(390, 844), {})
		await _take(folder, "online_account", "account", Vector2i(390, 1100), ME)
		await _take(folder, "online_match", "match", Vector2i(390, 844), {},
			{"record": OnlineClient.record_for("SHOT23")})
		for code in games:
			OnlineClient._erase(code)
		# Not left set: a function held by a static variable at exit crashes the engine.
		OnlineClient.fake = Callable()
		OnlineClient.reachable = true
		queue_free()

	func _take(folder: String, shot: String, screen: String, size: Vector2i, me: Dictionary,
			params := {}) -> void:
		Save.set_value("account", "token", "" if me.is_empty() else "f".repeat(64))
		Save.set_value("account", "me", me)
		Save.set_value("account", "providers", ["google", "apple"])
		Save.set_value("account", "contact", "help@example.org")
		# The screen reads the address as it is made.
		OS.set_environment("SHARED_GARDEN_SERVER", "http://server.invalid")
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var page := Control.new()
		page.size = Vector2(size)
		page.theme = UiTheme.build()
		viewport.add_child(page)
		var paper := PaperBackground.new()
		paper.size = page.size
		page.add_child(paper)
		var shown: Control = load(Screens.PATHS[screen]).instantiate()
		shown.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.add_child(shown)
		if shown.has_method("open"):
			shown.open(params)
		OS.set_environment("SHARED_GARDEN_SERVER", "off")
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(folder.path_join(shot + ".png"))
		print("shot " + shot)
		viewport.queue_free()
		Save.set_value("account", "token", "")
		Save.set_value("account", "me", {})
