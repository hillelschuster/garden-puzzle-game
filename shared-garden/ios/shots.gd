extends Node
## Only in CI's simulator build (SHOTS=1): when the app is started with --shots it goes through
## the screens, and ios/simulator.sh takes a picture of each. The two talk through files in
## user://: "shot" names the screen that is ready, "ack_<name>" says its picture is taken.

## The sample match of the design document.
const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


func _ready() -> void:
	if not "--shots" in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		return
	var mid := MatchRecord.new()
	mid.moves = PackedInt32Array(SAMPLE.slice(0, 22))
	var full := MatchRecord.new()
	full.moves = PackedInt32Array(SAMPLE)
	await get_tree().create_timer(2.0).timeout
	for screen in ["home", "match", "result", "replay", "new_match", "lessons", "daily",
			"almanac", "settings", "friends"]:
		if not Screens.PATHS.has(screen) or not ResourceLoader.exists(Screens.PATHS[screen]):
			continue
		var params := {}
		if screen == "match":
			params = {"record": mid}
		elif screen == "result" or screen == "replay":
			params = {"record": full}
		App.goto(screen, params)
		await _picture(screen)
	# The two things the native class does: a web page inside the app, then the share sheet on it.
	App.goto("home")
	await get_tree().create_timer(1.0).timeout
	Share.web_page("https://github.com/hillelschuster/garden-puzzle-game/blob/shared-garden/shared-garden/store/privacy-policy.md")
	await get_tree().create_timer(8.0).timeout
	await _picture("web_page")
	# Closing the page must bring the game back, still running.
	print("page closed: ", ClassDB.class_call_static(&"GardenNative", &"close_page"))
	await get_tree().create_timer(2.0).timeout
	await _picture("back_from_web_page")
	var sent := Share.file(_sample_file(), "text/plain", "Shared Garden")
	print("share sheet opened: ", sent)
	await _picture("share_sheet" if sent else "share_sheet_failed")
	_write("shot", "done")


func _sample_file() -> String:
	_write("shared-garden.txt", "Shared Garden")
	return "user://shared-garden.txt"


func _picture(screen: String) -> void:
	await get_tree().create_timer(2.0).timeout
	_write("shot", screen)
	for i in 1800:  # up to 3 minutes: a picture can take that long on CI's Intel Macs
		if FileAccess.file_exists("user://ack_" + screen):
			return
		await get_tree().create_timer(0.1).timeout


func _write(name: String, text: String) -> void:
	var file := FileAccess.open("user://" + name, FileAccess.WRITE)
	file.store_string(text)
	file.close()
