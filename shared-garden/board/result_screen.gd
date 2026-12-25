extends Control
## Temporary end-of-match screen (Board block replaces it). open() takes {"record": MatchRecord}.


func open(params: Dictionary) -> void:
	var record: MatchRecord = params["record"]
	var state := record.state_at()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	var label := Label.new()
	label.text = Strings.t("board.result", {"player": state.winner() + 1, "a": state.score[0], "b": state.score[1]})
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var view := BoardView.new()
	view.custom_minimum_size = Vector2(374, 374)
	view.show_state(state)
	box.add_child(view)
	for entry in [["board.replay", func(): App.goto("replay", {"record": record})],
			["common.home", func(): App.goto("home")]]:
		var b := Button.new()
		b.text = Strings.t(entry[0])
		b.pressed.connect(entry[1])
		box.add_child(b)
