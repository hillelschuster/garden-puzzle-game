extends Node
## Autoload "Feedback": sounds and vibration, honouring the settings. Season turn block owns it.
## Events: tap, plant, undo, mint, shade, wither, bloom, score, season, win, lose.


func play(event: StringName) -> void:
	if event == &"plant":
		vibrate(20)


func vibrate(milliseconds: int) -> void:
	if Save.get_value("settings", "vibration", true):
		Input.vibrate_handheld(milliseconds)
