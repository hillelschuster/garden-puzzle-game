extends Control
## The end of a match: the final bed, both scores, the winner and what to do next.
## open() takes {"record": MatchRecord}.

const Ledger := preload("res://board/ledger.gd")
const Rewards := preload("res://rewards/rewards.gd")
const Looks := preload("res://rewards/looks.gd")
const Moment := preload("res://rewards/moment.gd")
const StarRow := preload("res://rewards/star_row.gd")

var view: BoardView
var winner_label: Label
var rematch_button: Button


func open(params: Dictionary) -> void:
	var record: MatchRecord = params["record"]
	var state := record.state_at()
	var seats := record.seats
	var winner := 1 if state.score[1] > state.score[0] else 0
	Looks.dress(seats)

	var box := VBoxContainer.new()
	box.name = "Layout"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 10
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", -2)
	box.add_child(head)
	_label(head, Strings.t("board.year_ends"), 16, Palette.MUTED).theme_type_variation = &"Note"
	winner_label = _label(head, BoardText.win_line(seats, winner), Type.TITLE, Palette.INK)
	winner_label.theme_type_variation = &"Title"
	winner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	view = BoardView.new()
	view.custom_minimum_size = Vector2(240, 240)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.show_state(state)
	box.add_child(view)

	var table := Ledger.new()
	table.fill(record, seats, winner)
	box.add_child(table)
	if state.score[0] == state.score[1]:
		_label(box, Strings.t("board.level"), 13, Palette.MUTED)
	_star_line(box, seats)

	Icons.on_button(_button(box, "board.replay", true, func(): App.goto("replay", {"record": record})),
		"play", 18, true)
	if seats.all(func(seat): return seat.get("type", "human") != "remote"):
		rematch_button = _button(box, "board.rematch", false, _rematch.bind(record))
	elif _can_ask_friend(record):
		var asked: bool = OnlineClient.view_of(str(record.meta["code"])).get("friend_rematch", false)
		rematch_button = _button(box, "online.accept_rematch" if asked else "board.rematch", false,
			_ask_friend.bind(record.meta["code"]))
	if rematch_button != null:
		Icons.on_button(rematch_button, "again", 20)
	Icons.on_button(_button(box, "common.home", false, func(): App.goto("home")), "home", 20)

	# A person won: the warm rays behind the winning score (the ledger draws them), and one
	# band of light across the headline. No confetti.
	if seats[winner].get("type", "human") == "human":
		Shine.sweep(winner_label, 0.5)
	Moment.show_new(self)


## Against a computer player: the stars held there and the next one to play for.
func _star_line(parent: Control, seats: Array) -> void:
	var rivals := seats.filter(func(seat): return seat.get("type", "human") == "bot")
	if rivals.size() != 1:
		return
	Rewards.sync()
	var id := str(rivals[0].get("id", ""))
	var row := HBoxContainer.new()
	row.name = "Stars"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var have := Rewards.stars()
	row.add_child(StarRow.new(Rewards.GOALS.map(func(goal): return "%s.%s" % [id, goal] in have), 9.0))
	var next := Rewards.next_goal(id)
	var label := Label.new()
	label.theme_type_variation = &"Caption"
	label.text = Strings.t("rewards.all_three") if next.is_empty() \
		else Strings.t("rewards.next_star", {"goal": Moment.goal_words(next)})
	row.add_child(label)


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
