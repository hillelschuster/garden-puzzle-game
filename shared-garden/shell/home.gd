extends Control
## Temporary home screen (Shell block replaces it): every part is one tap away.


func _ready() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = Strings.t("shell.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)
	var kept := Save.unfinished_match()
	if kept != null:
		_button(box, "shell.continue_match", func(): App.goto("match", {"record": kept}))
	_button(box, "shell.play_neighbour", func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "bot", "id": "beginner"}]}))
	_button(box, "shell.play_same_phone", func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]}))
	for screen in ["daily", "new_match", "friends", "lessons", "almanac", "settings"]:
		_button(box, "shell." + screen, App.goto.bind(screen))


func _button(box: Control, key: String, action: Callable) -> void:
	var b := Button.new()
	b.text = Strings.t(key)
	b.custom_minimum_size.y = 48
	b.pressed.connect(action)
	box.add_child(b)
