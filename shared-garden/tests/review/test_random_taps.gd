extends TestCase
## Someone tapping at random, everywhere, with Back in between. Any script error fails the run.

const Strip := preload("res://replay/replay_strip.gd")
const TAPS := 700

var _host: Control
var _save: PackedByteArray
var _rng := RandomNumberGenerator.new()


func test_random_taps_never_break_the_app() -> void:
	var visited := {}
	_open_app()
	Engine.time_scale = 6.0
	for seed_value in [1, 2, 3]:
		_rng.seed = seed_value
		App.goto("home")
		await _frames(2)
		for i in TAPS:
			for frame in _rng.randi_range(1, 4):
				await get_tree().process_frame
			visited[App.current] = true
			if App.current != "home" and _rng.randf() < 0.08:
				App.back()  # never on home, where it closes the app
				continue
			_tap(App.current_screen)
	Engine.time_scale = 1.0
	check_eq(_host.get_child_count(), 1, "one screen at a time")
	print("::notice title=random taps::visited %s" % ", ".join(visited.keys()))
	for screen in ["home", "new_match", "match", "lessons", "friends", "daily", "almanac", "settings"]:
		check(visited.has(screen), "never reached " + screen)
	_close_app()


## Presses one of the things on the screen that answers a finger.
func _tap(screen: Node) -> void:
	if screen == null:
		return
	var targets: Array[Control] = []
	for node in screen.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree():
			continue
		if (node is BaseButton and not node.disabled) or node is BoardView or node.get_script() == Strip:
			targets.append(node)
	if targets.is_empty():
		return
	var target: Control = targets[_rng.randi() % targets.size()]
	if target is BoardView:
		target.cell_tapped.emit(_rng.randi_range(0, 48))
	elif target.get_script() == Strip:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = Vector2(_rng.randf() * target.size.x, target.size.y * 0.5)
		target._gui_input(click)
	elif target is CheckBox or target is CheckButton:
		target.button_pressed = not target.button_pressed
		target.pressed.emit()
	else:
		target.pressed.emit()


func _open_app() -> void:
	_save = FileAccess.get_file_as_bytes(Save.PATH)
	Save.set_value("match", "current", {})
	_host = Control.new()
	_host.size = Vector2(390, 844)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null


func _close_app() -> void:
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()
	var file := FileAccess.open(Save.PATH, FileAccess.WRITE)
	file.store_buffer(_save)
	file.close()
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
