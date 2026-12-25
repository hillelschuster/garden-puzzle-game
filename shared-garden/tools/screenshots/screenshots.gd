extends Node
## Saves a picture of each screen into SHOTS_DIR (needs a display; CI uses a virtual one).
## A block adds pictures with tests/<block>/shots.gd: static func shots() -> Array of
## {"name": String, "screen": String, "params": Dictionary}.

## The sample match of the design document.
const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


func _ready() -> void:
	var folder := OS.get_environment("SHOTS_DIR")
	add_child(load("res://core/main.tscn").instantiate())
	await get_tree().process_frame
	for shot in _shots():
		App.goto(shot["screen"], shot.get("params", {}))
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(shot["name"] + ".png"))
		print("shot " + shot["name"])
	get_tree().quit()


func _shots() -> Array:
	var mid := MatchRecord.new()
	mid.moves = PackedInt32Array(SAMPLE.slice(0, 22))
	var full := MatchRecord.new()
	full.moves = PackedInt32Array(SAMPLE)
	var out: Array = []
	for screen in Screens.PATHS:
		var params := {}
		if screen == "match":
			params = {"record": mid}
		elif screen == "result" or screen == "replay":
			params = {"record": full}
		out.append({"name": screen, "screen": screen, "params": params})
	for sub in DirAccess.get_directories_at("res://tests"):
		var extra := "res://tests/%s/shots.gd" % sub
		if ResourceLoader.exists(extra):
			out.append_array(load(extra).shots())
	return out
