extends Node
## Temporary: drives the real share flow on an emulator. Removed before the pull request.

const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


func _ready() -> void:
	add_child(load("res://core/main.tscn").instantiate())
	await get_tree().create_timer(3.0).timeout
	var record := MatchRecord.new()
	record.moves = PackedInt32Array(SAMPLE)
	App.goto("replay", {"record": record})
	await get_tree().create_timer(2.0).timeout
	var screen: Node = App.current_screen
	var started := Time.get_ticks_msec()
	await screen.share_clip()
	print("PROBE clip: status '%s', %d ms, %d bytes" % [screen.status.text,
		Time.get_ticks_msec() - started, FileAccess.get_file_as_bytes(screen.CLIP_PATH).size()])
	# The share sheet covers the app; this runs on once it is closed.
	await get_tree().create_timer(12.0).timeout
	print("PROBE text: %s" % Share.text("Play me in Shared Garden. My code: ABCD-EFGH"))
