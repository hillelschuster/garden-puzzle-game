extends RefCounted
## Gives the menu pictures something to show, and takes the states the ordinary walk over the
## screens does not reach: a first start, the ladder after a few wins, a friend match list.

const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


static func shots() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	Save.set_value("history", "matches", [])
	# The dark pots win the sample match, so whoever sits there is the winner.
	var me := {"type": "human"}
	var beginner := {"type": "bot", "id": "beginner"}
	var rose := {"type": "bot", "id": "rose_grower"}
	for seats in [[me, beginner], [rose, me], [me, rose], [me, me]]:
		var finished := MatchRecord.new()
		finished.moves = PackedInt32Array(SAMPLE)
		finished.seats = seats
		Save.add_finished_match(finished, 0)
	Save.set_value("daily", "streak", 6)
	Save.set_value("daily", "best", 11)
	Save.set_value("daily", "last_solved", Time.get_date_string_from_system())
	var kept := MatchRecord.new()
	kept.seats = [{"type": "human"}, {"type": "bot", "id": "mint_spreader"}]
	kept.moves = PackedInt32Array(SAMPLE.slice(0, 8))
	Save.set_value("match", "current", kept.to_dict())
	tree.root.add_child.call_deferred(Camera.new())
	return []


class Camera extends Node:
	func _ready() -> void:
		var folder := OS.get_environment("SHOTS_DIR")
		if folder.is_empty():
			queue_free()
			return
		var history: Array = Save.finished_matches()
		await _take(folder, "shell_first_start", "home", Vector2i(390, 844), func():
			Save.set_value("match", "current", {})
			Save.set_value("history", "matches", [])
			Save.set_value("lessons", "finished", false),
			func(): Save.set_value("history", "matches", history))
		await _take(folder, "shell_home_short", "home", Vector2i(390, 750))
		await _take(folder, "shell_almanac_empty", "almanac", Vector2i(390, 844), func():
			Save.set_value("history", "matches", []),
			func(): Save.set_value("history", "matches", history))
		await _take(folder, "shell_almanac_long", "almanac", Vector2i(390, 1400))
		await _take(folder, "shell_settings_long", "settings", Vector2i(390, 1100))
		await _take_friends(folder)
		queue_free()

	## `before` changes what is saved just while the screen is being made; `after` puts it back.
	func _take(folder: String, shot: String, screen: String, size: Vector2i,
			before := Callable(), after := Callable()) -> void:
		var kept: Variant = Save.get_value("match", "current", {})
		if before.is_valid():
			before.call()
		var viewport := _page(size, screen)
		Save.set_value("match", "current", kept)
		if after.is_valid():
			after.call()
		await _save(viewport, folder, shot)

	func _take_friends(folder: String) -> void:
		var code := "SHOT22"
		var view := {"code": code, "game": 0, "you": 0, "status": "playing", "moves": [290],
			"resigned": -1, "you_rematch": false, "friend_rematch": false, "rev": 1}
		OnlineClient._put(code, {"key": "0".repeat(32), "view": view, "seen_game": 0, "seen": 0,
			"recorded": -1, "outbox": [], "created": 0})
		# The screen reads the address as it is made; nothing listens there.
		OS.set_environment("SHARED_GARDEN_SERVER", "http://127.0.0.1:9")
		var viewport := _page(Vector2i(390, 844), "friends")
		OS.set_environment("SHARED_GARDEN_SERVER", "off")
		await _save(viewport, folder, "shell_friends_on")
		OnlineClient._erase(code)

	func _page(size: Vector2i, screen: String) -> SubViewport:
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
		page.add_child(shown)
		return viewport

	func _save(viewport: SubViewport, folder: String, shot: String) -> void:
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(folder.path_join(shot + ".png"))
		print("shot " + shot)
		viewport.queue_free()
