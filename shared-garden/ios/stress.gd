extends Node
## Diagnosis only (branch sg/ios-stress): writes down how far a start got, and whether the app
## was asked to leave, in user://boot.txt.

func _ready() -> void:
	note("autoload")
	await get_tree().process_frame
	note("first frame")
	while App.current != "home" or App.current_screen == null:
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	note("home")


func _notification(what: int) -> void:
	for pair in [[NOTIFICATION_WM_CLOSE_REQUEST, "close request"], [NOTIFICATION_WM_GO_BACK_REQUEST, "go back request"],
			[NOTIFICATION_APPLICATION_PAUSED, "paused"], [NOTIFICATION_APPLICATION_FOCUS_OUT, "focus out"],
			[NOTIFICATION_OS_MEMORY_WARNING, "memory warning"]]:
		if what == pair[0]:
			note(pair[1])


func _exit_tree() -> void:
	note("exiting by itself")


func note(text: String) -> void:
	var path := "user://boot.txt"
	var file := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) \
		else FileAccess.open(path, FileAccess.WRITE)
	file.seek_end()
	file.store_line("%d ms %s" % [Time.get_ticks_msec(), text])
	file.close()
