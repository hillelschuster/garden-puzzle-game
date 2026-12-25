extends Control
## Asked before a new match while an unfinished one is kept, because planting in the new one
## would replace it. Covers the match screen until it is answered.

signal start_new
signal keep_old

var continue_button: Button
var start_button: Button
var cancel_button: Button


func ask(kept: MatchRecord) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := PaperBackground.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var box := VBoxContainer.new()
	box.name = "Layout"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	_line(box, Strings.t("board.replace_title"), &"Heading").add_theme_font_size_override("font_size", 26)
	_line(box, Strings.t("board.replace_text", {"match": BoardText.kept_line(kept)}))
	continue_button = _button(box, "board.replace_continue", func(): keep_old.emit())
	BoardUi.primary(continue_button)
	start_button = _button(box, "board.replace_new", func(): start_new.emit())
	BoardUi.secondary(start_button)
	cancel_button = _button(box, "board.replace_cancel", func(): App.back())
	BoardUi.word(cancel_button)
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _line(box: Control, text: String, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return label


func _button(box: Control, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = Strings.t(key)
	button.pressed.connect(func():
		Feedback.play(&"tap")
		action.call())
	box.add_child(button)
	return button
