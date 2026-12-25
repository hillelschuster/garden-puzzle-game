extends Control
## "Play a friend": make or type a code, and the list of this phone's matches.
## open() may take {"notice": "friend_resigned" | "gone"}.

const REFRESH_SECONDS := 10.0

var _client: OnlineClient
var _notice: Label
var _code_field: LineEdit
var _list: VBoxContainer
var _invite: Button
var _join: Button
var _shown := ""      ## what the list was last built from
var _confirm := ""    ## code whose Resign button waits for a second tap


func open(params: Dictionary) -> void:
	if params.has("notice") and _notice != null:
		_say("online." + str(params["notice"]))


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = 16
	box.offset_bottom = -16
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := _label(box, Strings.t("online.title"))
	title.add_theme_font_size_override("font_size", 26)
	_notice = _label(box, "")
	if OnlineConfig.server_url().is_empty():
		_notice.text = Strings.t("online.off")
		_spacer(box)
		_button(box, Strings.t("common.back"), func(): App.back())
		return

	_invite = _button(box, Strings.t("online.invite"), _on_invite)
	var row := HBoxContainer.new()
	box.add_child(row)
	_code_field = LineEdit.new()
	_code_field.placeholder_text = Strings.t("online.code_hint")
	_code_field.max_length = 8
	_code_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_field.custom_minimum_size.y = 48
	_code_field.text_submitted.connect(func(_text): _on_join())
	row.add_child(_code_field)
	_join = _button(row, Strings.t("online.join"), _on_join)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)
	_button(box, Strings.t("common.back"), func(): App.back())

	_client = OnlineClient.shared()
	_client.match_changed.connect(_on_match_changed)
	var timer := Timer.new()
	timer.wait_time = REFRESH_SECONDS
	timer.autostart = true
	timer.timeout.connect(_refresh_all)
	add_child(timer)
	_rebuild()
	_refresh_all()


func _refresh_all() -> void:
	var all := OnlineClient.matches()
	for code in all:
		if not all[code].get("expired", false):
			_client.refresh(code)


func _on_match_changed(_code: String) -> void:
	_rebuild()


# ---- the list ----------------------------------------------------------------

func _rebuild() -> void:
	var all := OnlineClient.matches()
	var codes: Array = all.keys()
	codes.sort_custom(func(a, b): return int(all[a].get("created", 0)) > int(all[b].get("created", 0)))
	var signature := _confirm
	for code in codes:
		signature += "%s:%s:%s:%s;" % [code, all[code]["view"]["rev"], all[code].get("expired", false),
			all[code].get("recorded", -1)]
	if signature == _shown and _list.get_child_count() > 0:
		return
	_shown = signature
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if codes.is_empty():
		_label(_list, Strings.t("online.none"))
	for code in codes:
		_add_match(code, all[code])


func _add_match(code: String, saved: Dictionary) -> void:
	var view: Dictionary = saved["view"]
	var card := VBoxContainer.new()
	_list.add_child(card)
	_label(card, Strings.t("online.match_line", {"code": code, "state": _state_text(saved)}))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	if saved.get("expired", false):
		_button(row, Strings.t("online.remove"), _client.forget.bind(code))
		return
	match str(view["status"]):
		"waiting":
			_button(row, Strings.t("online.send_code"), _send_code.bind(code))
			_button(row, Strings.t("online.cancel"), _on_resign.bind(code))
		"playing":
			_button(row, Strings.t("online.open"), _open_match.bind(code))
			var key := "online.resign_confirm" if _confirm == code else "online.resign"
			_button(row, Strings.t(key), _on_resign.bind(code))
		"over":
			_button(row, Strings.t("online.result"), _open_match.bind(code))
			if not view["you_rematch"]:
				_button(row, Strings.t("online.rematch"), _on_rematch.bind(code))
			_button(row, Strings.t("online.remove"), _client.forget.bind(code))


func _state_text(saved: Dictionary) -> String:
	var view: Dictionary = saved["view"]
	if saved.get("expired", false):
		return Strings.t("online.expired")
	match str(view["status"]):
		"waiting":
			return Strings.t("online.waiting")
		"playing":
			var state := OnlineClient.record_for(view["code"]).state_at()
			return Strings.t("online.your_turn" if state.to_move() == int(view["you"]) else "online.friend_turn")
	var text: String
	if int(view["resigned"]) >= 0:
		text = Strings.t("online.you_resigned" if int(view["resigned"]) == int(view["you"]) else "online.friend_resigned")
	else:
		var state := OnlineClient.record_for(view["code"]).state_at()
		text = Strings.t("online.you_won" if state.winner() == int(view["you"]) else "online.friend_won",
			{"a": state.score[int(view["you"])], "b": state.score[1 - int(view["you"])]})
	if view["you_rematch"]:
		text += " " + Strings.t("online.rematch_sent")
	elif view["friend_rematch"]:
		text += " " + Strings.t("online.rematch_offered")
	return text


# ---- actions -----------------------------------------------------------------

func _on_invite() -> void:
	_busy(true)
	_say("online.working")
	_client.run(_client.create_match, _on_joined)


func _on_join() -> void:
	var code := OnlineClient.normalize(_code_field.text)
	if code.is_empty():
		return
	_busy(true)
	_say("online.working")
	_client.run(_client.join.bind(code), _on_joined)


func _on_joined(answer: Dictionary) -> void:
	_busy(false)
	if answer["ok"]:
		_code_field.text = ""
		var waiting: bool = OnlineClient.view_of(answer["code"]).get("status") == "waiting"
		_say("online.created" if waiting else "online.joined", {"code": answer["code"]})
	else:
		_say_error(answer)
	_rebuild()


func _on_resign(code: String) -> void:
	var view := OnlineClient.view_of(code)
	if view.get("status") == "playing" and _confirm != code:
		_confirm = code
		_rebuild()
		return
	_confirm = ""
	_client.run(_client.resign.bind(code), _on_done)


func _on_rematch(code: String) -> void:
	_client.run(_client.rematch.bind(code), _on_done)


func _on_done(answer: Dictionary) -> void:
	if answer["ok"]:
		_notice.text = ""
	else:
		_say_error(answer)
	_rebuild()


func _send_code(code: String) -> void:
	if not Share.text(Strings.t("online.share_message", {"code": code})):
		DisplayServer.clipboard_set(code)
		_say("online.copied", {"code": code})


## Opens the match where this phone left off, so the friend's new plantings play out; a
## finished one that was already watched goes straight to the result.
func _open_match(code: String) -> void:
	var saved := OnlineClient.entry(code)
	var view: Dictionary = saved["view"]
	var count := OnlineClient.resume_index(code)
	var game := int(view["game"])
	var watched := count >= OnlineClient.known_moves(code).size()
	if str(view["status"]) == "over" and (watched or int(view["resigned"]) >= 0):
		var record := OnlineClient.record_for(code)
		var state := record.state_at()
		if state.is_over() and int(saved.get("recorded", -1)) != game:
			Save.add_finished_match(record, state.winner())
			_client.mark_recorded(code, game)
		if state.is_over():
			App.goto("result", {"record": record})
		return
	App.goto("match", {"record": OnlineClient.record_for(code, count)})


# ---- small helpers -----------------------------------------------------------

func _busy(on: bool) -> void:
	_invite.disabled = on
	_join.disabled = on


func _say(key: String, args: Dictionary = {}) -> void:
	_notice.text = Strings.t(key, args)


func _say_error(answer: Dictionary) -> void:
	var key := "online.error_" + str(answer["error"])
	_say(key if Strings.has(key) else "online.error_server")


func _label(box: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return label


func _button(box: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(88, 48)
	button.pressed.connect(action, CONNECT_DEFERRED)
	box.add_child(button)
	return button


func _spacer(box: Control) -> void:
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(space)
