extends Node
## Autoload "Feedback": sounds and vibration, honouring the settings. Season turn block owns it.
## Events: tap, plant, undo, mint, shade, wither, bloom, bee, score, season, win, lose.

const Sounds := preload("res://season_turn/sounds.gd")
const EVENTS: Array[StringName] = [&"tap", &"plant", &"undo", &"mint", &"shade", &"wither",
	&"bloom", &"bee", &"score", &"season", &"win", &"lose"]
## Milliseconds. Events not listed do not vibrate.
const VIBRATION := {&"plant": 20, &"season": 30, &"wither": 45, &"win": 80, &"lose": 60}
const VOICES := 8

var sounds_started := 0  ## for tests
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(event: StringName, pitch: float = 1.0) -> void:
	if VIBRATION.has(event):
		vibrate(VIBRATION[event])
	if not Save.get_value("settings", "sound", true):
		return
	var stream := stream_for(event)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = pitch
	player.play()
	sounds_started += 1


## Made the first time it is asked for, then kept.
func stream_for(event: StringName) -> AudioStreamWAV:
	if not _streams.has(event):
		_streams[event] = Sounds.build(event)
	return _streams[event]


func stop() -> void:
	for player in _players:
		player.stop()


func vibrate(milliseconds: int) -> void:
	if Save.get_value("settings", "vibration", true):
		Input.vibrate_handheld(milliseconds)
