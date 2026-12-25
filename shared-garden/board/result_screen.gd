extends Control
## The end of a match: the final bed, both scores, the winner and what to do next.
## open() takes {"record": MatchRecord}.

var view: BoardView
var winner_label: Label
var rematch_button: Button


func open(params: Dictionary) -> void:
	var record: MatchRecord = params["record"]
	var state := record.state_at()
	var seats := record.seats
	var winner := 1 if state.score[1] > state.score[0] else 0

	var box := VBoxContainer.new()
	box.name = "Layout"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 10
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_label(box, Strings.t("board.year_ends"), 24, Palette.INK).theme_type_variation = &"Heading"

	view = BoardView.new()
	view.custom_minimum_size = Vector2(300, 300)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.show_state(state)
	box.add_child(view)

	var scores := HBoxContainer.new()
	scores.alignment = BoxContainer.ALIGNMENT_CENTER
	scores.add_theme_constant_override("separation", 40)
	box.add_child(scores)
	for p in 2:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 150
		scores.add_child(column)
		var pot := Control.new()
		pot.custom_minimum_size = Vector2(150, 34)
		pot.draw.connect(func(): PlantArt.draw_pot(pot, Vector2(pot.size.x * 0.5, 17), 16.0, p))
		column.add_child(pot)
		_label(column, str(state.score[p]), 34, Palette.INK)
		var who := BoardText.seat_name(seats, p)
		_label(column, who, 13, Palette.MUTED)
		var bonus := record.config.first_bonus if record.start.is_empty() else 0
		if p == 0 and bonus > 0:
			_label(column, Strings.t("board.head_start",
				{"planted": state.score[0] - bonus, "bonus": bonus}), 12, Palette.MUTED)

	winner_label = _label(box, BoardText.win_line(seats, winner), 22, Palette.TERRA)
	winner_label.theme_type_variation = &"Heading"
	winner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if state.score[0] == state.score[1]:
		_label(box, Strings.t("board.level"), 13, Palette.MUTED)

	_button(box, "board.replay", true, func(): App.goto("replay", {"record": record}))
	if seats.all(func(seat): return seat.get("type", "human") != "remote"):
		rematch_button = _button(box, "board.rematch", false, _rematch.bind(record))
	elif _can_ask_friend(record):
		var asked: bool = OnlineClient.view_of(str(record.meta["code"])).get("friend_rematch", false)
		rematch_button = _button(box, "online.accept_rematch" if asked else "board.rematch", false,
			_ask_friend.bind(record.meta["code"]))
	_button(box, "common.home", false, func(): App.goto("home"))


## True for the friend match just finished, while it is still the friend's current game and
## this phone has not asked yet. The record may have been through JSON, so numbers are cast.
func _can_ask_friend(record: MatchRecord) -> bool:
	var view := OnlineClient.view_of(str(record.meta.get("code", "")))
	return not view.is_empty() and int(view["game"]) == int(record.meta.get("game", -1)) \
		and not view["you_rematch"]


## Asks the server for another game; the friends screen then shows it waiting for the friend.
func _ask_friend(code: String) -> void:
	rematch_button.disabled = true
	rematch_button.text = Strings.t("online.working")
	var client := OnlineClient.shared()
	client.run(client.rematch.bind(code), _on_friend_asked)


func _on_friend_asked(answer: Dictionary) -> void:
	if answer["ok"]:
		App.goto("friends")
		return
	rematch_button.disabled = false
	rematch_button.text = Strings.t("board.rematch")
	var key := "online.error_" + str(answer["error"])
	winner_label.text = Strings.t(key if Strings.has(key) else "online.error_server")


## The same bed and gardeners with the sides swapped.
func _rematch(record: MatchRecord) -> void:
	var again := MatchRecord.new()
	again.config = record.config
	again.seats = [record.seats[1].duplicate(), record.seats[0].duplicate()]
	again.meta = record.meta.duplicate(true)
	App.goto("match", {"record": again})


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, main: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = Strings.t(key)
	if main:
		BoardUi.primary(button)
	else:
		BoardUi.secondary(button)
	button.custom_minimum_size.y = 46
	button.pressed.connect(action)
	parent.add_child(button)
	return button
