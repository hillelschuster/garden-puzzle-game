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
	var page := VBoxContainer.new()
	page.name = "Layout"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 20
	page.offset_right = -20
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 14)
	add_child(page)

	# The question on a card lying on the paper, with the kept game's pots at its head.
	var card := PanelContainer.new()
	var style := BoardUi.card()
	style.set_content_margin_all(20)
	style.content_margin_top = 16
	card.add_theme_stylebox_override("panel", style)
	card.draw.connect(func(): BoardUi.draw_light(card, Rect2(Vector2.ZERO, card.size), 0.8))
	page.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	var pots := Control.new()
	pots.custom_minimum_size = Vector2(0, 40)
	pots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pots.draw.connect(func():
		var middle := Vector2(pots.size.x * 0.5, 20.0)
		for p in 2:
			var at := middle + Vector2(-13.0 if p == 0 else 13.0, 0.0)
			BedArt.draw_contact_shadow(pots, at, 14.0, 0.8)
			PlantArt.draw_pot(pots, at, 14.0, p))
	box.add_child(pots)

	_line(box, Strings.t("board.replace_title"), &"Heading").add_theme_font_size_override("font_size", 26)
	_line(box, Strings.t("board.replace_text", {"match": BoardText.kept_line(kept)})).add_theme_color_override(
		"font_color", Palette.MUTED)
	var gap := Control.new()
	gap.custom_minimum_size.y = 2
	box.add_child(gap)
	continue_button = _button(box, "board.replace_continue", func(): keep_old.emit())
	BoardUi.primary(continue_button)
	Icons.on_button(continue_button, "play", 18, true)
	start_button = _button(box, "board.replace_new", func(): start_new.emit())
	BoardUi.secondary(start_button)
	Icons.on_button(start_button, "sprout", 20)
	cancel_button = _button(page, "board.replace_cancel", func(): App.back())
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
