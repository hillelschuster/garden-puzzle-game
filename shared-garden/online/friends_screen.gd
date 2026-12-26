extends Control
## "Play a friend": invites waiting for you, this phone's matches (the ones waiting for you
## first), and the ways to start one: by a gardener's name, or with a code.

const Ui := preload("res://shell/ui.gd")
const Look := preload("res://online/online_look.gd")
const REFRESH_SECONDS := 15.0

var _client: OnlineClient
var _notice: Label
var _offline: Label
var _who: VBoxContainer      ## the account card
var _invites: VBoxContainer
var _list: VBoxContainer
var _find_card: Control
var _find_field: LineEdit
var _found: VBoxContainer
var _code_field: LineEdit
var _invite: Button
var _join: Button
var _shown := ""             ## what the lists were last built from
var _confirm := ""           ## code whose Resign button waits for a second tap
var _more := ""              ## code whose Report and Block buttons are open


func _ready() -> void:
	var box := Ui.page(self, Strings.t("online.title"))
	_notice = _label(box, "")
	if OnlineConfig.server_url().is_empty():
		_notice.hide()
		Ui.gap(box, 6)
		var empty := Look.empty_card(box, "pots", Strings.t("online.off"))
		Ui.gap(empty, 2)
		var same := Ui.button(empty, Strings.t("shell.play_same_phone"),
			func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]}), true)
		Icons.on_button(same, "pots", 26)
		Look.center_icon(same)
		var computer := Ui.button(empty, Strings.t("shell.play_neighbour"), func(): App.goto("new_match"))
		Icons.on_button(computer, "hat", 26)
		Look.center_icon(computer)
		return
	_notice.hide()  # shown when there is something to say
	_offline = _label(box, Strings.t("online.offline_banner"))
	_offline.theme_type_variation = &"Caption"

	_who = _section(box)
	_invites = _section(box)
	_list = _section(box)

	var invite := Ui.card(box, 12)
	_lead(Look.headed(invite, "share"), Strings.t("online.invite_note"))
	_invite = _button(invite, Strings.t("online.invite"), _on_invite)
	_invite.custom_minimum_size.y = 52

	var join := Ui.card(box, 12)
	_lead(Look.headed(join, "letter"), Strings.t("online.have_code"))
	var row := _pair(join)
	_code_field = _field(row, "online.code_hint", 8)
	_code_field.text_submitted.connect(func(_text): _on_join())
	_join = _button(row, Strings.t("online.join"), _on_join)
	Look.compact(_join)

	_find_card = Ui.card(box, 12)
	_lead(Look.headed(_find_card, "search"), Strings.t("online.find_note"))
	var find_row := _pair(_find_card)
	_find_field = _field(find_row, "online.find_hint", 16)
	_find_field.text_submitted.connect(func(_text): _on_find())
	Look.compact(_button(find_row, Strings.t("online.find"), _on_find))
	_found = _section(_find_card)

	if TurnNotice.supported():
		var notices := Ui.card(box, 4)
		var head := Look.headed(notices, "bell")
		_lead(head, Strings.t("online.notify"))
		var notify := CheckButton.new()
		notify.mouse_filter = Control.MOUSE_FILTER_PASS
		notify.tooltip_text = Strings.t("online.notify")
		notify.button_pressed = TurnNotice.enabled()
		notify.toggled.connect(TurnNotice.set_enabled)
		head.add_child(notify)
		var note := _label(notices, Strings.t("online.notify_note"))
		note.theme_type_variation = &"Caption"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_client = OnlineClient.shared()
	_client.match_changed.connect(_on_match_changed)
	_client.connection_changed.connect(_on_connection)
	var timer := Timer.new()
	timer.wait_time = REFRESH_SECONDS
	timer.autostart = true
	timer.timeout.connect(_refresh_all)
	add_child(timer)
	if OnlineClient.notice != "":
		_say("online." + OnlineClient.notice)
		OnlineClient.notice = ""
	_rebuild()
	_refresh_all()
	_client.run(OnlineAccount.fetch_info, _on_news)


func _refresh_all() -> void:
	_client.refresh_active()
	if OnlineAccount.signed_in():
		_client.run(OnlineAccount.refresh, _on_news)


func _on_match_changed(_code: String) -> void:
	_rebuild()


func _on_connection(_reachable: bool) -> void:
	_rebuild()


func _on_news(_answer: Dictionary) -> void:
	_rebuild()


# ---- what is on screen --------------------------------------------------------

func _rebuild() -> void:
	_offline.visible = not OnlineClient.reachable
	var all := OnlineClient.matches()
	var codes: Array = all.keys()
	var rank := {}
	for code in codes:
		rank[code] = _rank(code, all[code])
	codes.sort_custom(func(a, b):
		if rank[a] != rank[b]:
			return rank[a] < rank[b]
		return int(all[a].get("changed", 0)) > int(all[b].get("changed", 0)))
	var me := OnlineAccount.me()
	var signature := str([_confirm, _more, OnlineAccount.signed_in(), OnlineAccount.providers(),
		me.get("name", ""), me.get("invites", [])])
	for code in codes:
		signature += "%s:%s:%s:%s:%s;" % [code, all[code]["view"]["rev"], all[code].get("expired", false),
			all[code].get("friend", ""), rank[code]]
	# The card itself, not only the column inside it.
	(_find_card.get_parent() as Control).visible = OnlineAccount.signed_in() and OnlineAccount.my_name() != ""
	if signature == _shown:
		return
	_shown = signature
	_build_who()
	_build_invites()
	_clear(_list)
	if codes.is_empty():
		var none := _label(Ui.card(_list), Strings.t("online.none"))
		none.theme_type_variation = &"Note"
	for code in codes:
		_add_match(code, all[code])
	# One filled button leads: Invite, unless an invite or a turn already waits for this gardener.
	var waiting := not OnlineAccount.invites().is_empty()
	for code in codes:
		waiting = waiting or (str(all[code]["view"]["status"]) == "playing" and OnlineClient.needs_you(code) == "turn")
	_invite.theme_type_variation = &"" if waiting else &"PrimaryButton"
	Icons.on_button(_invite, "share", 22, not waiting)
	Look.center_icon(_invite)


## 0 waits for this gardener, then playing, waiting to be joined, finished, gone.
func _rank(code: String, saved: Dictionary) -> int:
	if saved.get("expired", false):
		return 4
	if OnlineClient.needs_you(code) != "":
		return 0
	return {"playing": 1, "waiting": 2}.get(str(saved["view"]["status"]), 3)


func _build_who() -> void:
	_clear(_who)
	if OnlineAccount.signed_in():
		var card := Ui.card(_who, 10)
		var mine := OnlineAccount.my_name()
		var head := Look.headed(card, "person")
		if mine != "":
			var words := VBoxContainer.new()
			words.add_theme_constant_override("separation", -4)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(words)
			Look.name_label(words, Strings.t("online.you_are", {"name": mine}))
			var open := _button(words, Strings.t("account.title"), func(): App.goto("account"))
			Look.quiet(open)
			open.custom_minimum_size.y = 34
			open.alignment = HORIZONTAL_ALIGNMENT_LEFT
			open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			open.icon = Icons.sized("chevron", 12)
			open.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			open.add_theme_constant_override("h_separation", 6)
			open.add_theme_color_override("font_color", Palette.GREEN)
			for state in ["normal", "hover", "pressed", "hover_pressed"]:
				(open.get_theme_stylebox(state) as StyleBoxFlat).content_margin_left = 0
		else:
			_lead(head, Strings.t("online.no_name"))
			_button(card, Strings.t("account.choose_name"), func(): App.goto("account"), true)
	elif not OnlineAccount.providers().is_empty():
		var card := Ui.card(_who, 12)
		_lead(Look.headed(card, "person"), Strings.t("online.sign_in_note"))
		_button(card, Strings.t("online.sign_in"), func(): App.goto("account"))


func _build_invites() -> void:
	_clear(_invites)
	for invite in OnlineAccount.invites():
		var card := Ui.card(_invites, 12)
		_warm(card)
		Look.name_label(Look.headed(card, "letter", true), Strings.t("online.invites_you", {"name": invite["from"]}))
		var row := _pair(card)
		var accept := _button(row, Strings.t("online.accept"), _on_accept.bind(invite), true)
		accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Look.compact(_button(row, Strings.t("online.decline"), _on_decline.bind(str(invite["id"]))))
		Look.quiet(_button(row, Strings.t("online.block"), _on_block.bind(str(invite["from"]))), true)


func _add_match(code: String, saved: Dictionary) -> void:
	var view: Dictionary = saved["view"]
	var friend := str(saved.get("friend", ""))
	var yours := str(view["status"]) == "playing" and OnlineClient.needs_you(code) == "turn"
	var card := Ui.card(_list, 8)
	if yours:
		_warm(card)
	var head := Look.headed(card, _mark(saved), yours)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	Look.name_label(words, friend if friend != "" else code)
	var state := _lead(words, _state_text(saved))
	state.add_theme_font_size_override("font_size", 14)
	var detail := _detail_text(saved)
	if detail != "":
		_lead(words, detail).theme_type_variation = &"Caption"
	# The main steps as buttons; the ones to think twice about as words under them.
	var row := _pair(card)
	var aside := HFlowContainer.new()
	aside.alignment = FlowContainer.ALIGNMENT_END
	card.add_child(aside)
	if saved.get("expired", false):
		_main(row, Strings.t("online.remove"), _client.forget.bind(code), "close")
		_tidy(row, aside)
		return
	match str(view["status"]):
		"waiting":
			_main(row, Strings.t("online.send_code"), _send_code.bind(code), "share")
			Look.quiet(_button(aside, Strings.t("online.cancel"), _on_resign.bind(code)))
		"playing":
			_main(row, Strings.t("online.open"), _open_match.bind(code), "play", yours)
			var key := "online.resign_confirm" if _confirm == code else "online.resign"
			Look.quiet(_button(aside, Strings.t(key), _on_resign.bind(code)), _confirm == code)
		"over":
			# A resigned match has no finished bed to show.
			if int(view["resigned"]) < 0:
				_main(row, Strings.t("online.result"), _open_match.bind(code), "laurel")
			if not view["you_rematch"]:
				var again := "online.accept_rematch" if view["friend_rematch"] else "online.rematch"
				_main(row, Strings.t(again), _on_rematch.bind(code), "again")
			Look.quiet(_button(aside, Strings.t("online.remove"), _client.forget.bind(code)))
	# A named gardener can be reported or blocked from the match.
	if friend != "" and OnlineAccount.signed_in():
		if _more != code:
			Look.quiet(_button(aside, Strings.t("online.more"), _on_more.bind(code)))
		else:
			Look.hairline(card)
			var more := HFlowContainer.new()
			more.alignment = FlowContainer.ALIGNMENT_END
			card.add_child(more)
			Look.quiet(_button(more, Strings.t("online.report_name"), _on_report.bind(friend, "name")))
			Look.quiet(_button(more, Strings.t("online.report_behaviour"), _on_report.bind(friend, "behaviour")))
			Look.quiet(_button(more, Strings.t("online.block"), _on_block.bind(friend)), true)
	_tidy(row, aside)


## The painted mark of a match: whose pot plays next, a seed while it waits, a laurel when won.
func _mark(saved: Dictionary) -> String:
	var view: Dictionary = saved["view"]
	if saved.get("expired", false):
		return "seed"
	match str(view["status"]):
		"waiting":
			return "seed"
		"playing":
			return "pot_0" if OnlineClient.needs_you(view["code"]) == "turn" else "pot_1"
	var you := int(view["you"])
	if int(view["resigned"]) >= 0:
		return "sprout" if int(view["resigned"]) == you else "laurel"
	return "laurel" if OnlineClient.record_for(view["code"]).state_at().winner() == you else "sprout"


## A card's main step: a button that shares the row with the others.
func _main(row: Control, text: String, action: Callable, icon: String, filled := false) -> Button:
	var button := _button(row, text, action, filled)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.compact(button)
	Icons.on_button(button, icon, 20, filled)
	Look.center_icon(button)
	return button


## Rows left empty take no room; the quiet words sit close under the buttons.
func _tidy(row: Control, aside: Control) -> void:
	row.visible = row.get_child_count() > 0
	aside.visible = aside.get_child_count() > 0
	for quiet in aside.get_children():
		(quiet as Control).custom_minimum_size.y = 36


func _state_text(saved: Dictionary) -> String:
	var view: Dictionary = saved["view"]
	if saved.get("expired", false):
		return Strings.t("online.expired")
	match str(view["status"]):
		"waiting":
			return Strings.t("online.waiting")
		"playing":
			return Strings.t("online.your_turn" if OnlineClient.needs_you(view["code"]) == "turn"
				else "online.friend_turn")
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


## "Season 2 of 4 · you 5, friend 3 · 2 hours ago"
func _detail_text(saved: Dictionary) -> String:
	var view: Dictionary = saved["view"]
	var parts: PackedStringArray = []
	if view["status"] == "playing":
		var state := OnlineClient.record_for(view["code"]).state_at()
		var you := int(view["you"])
		parts.append(Strings.t("online.progress", {"season": mini(state.season + 1, state.config.seasons),
			"total": state.config.seasons, "a": state.score[you], "b": state.score[1 - you]}))
	var changed := int(saved.get("changed", 0))
	if changed > 0:
		parts.append(ago(int(Time.get_unix_time_from_system()) - changed))
	return " · ".join(parts)


static func ago(seconds: int) -> String:
	if seconds < 90:
		return Strings.t("online.just_now")
	if seconds < 5400:
		return Strings.t("online.minutes_ago", {"n": roundi(seconds / 60.0)})
	if seconds < 129600:
		return Strings.t("online.hours_ago", {"n": roundi(seconds / 3600.0)})
	return Strings.t("online.days_ago", {"n": roundi(seconds / 86400.0)})


# ---- actions: codes ------------------------------------------------------------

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
		_notice.hide()
	else:
		_say_error(answer)
	_rebuild()


func _send_code(code: String) -> void:
	if not Share.text(Strings.t("online.share_message", {"code": code})):
		DisplayServer.clipboard_set(code)
		_say("online.copied", {"code": code})


# ---- actions: gardeners by name -------------------------------------------------

func _on_find() -> void:
	var text := _find_field.text.strip_edges()
	_clear(_found)
	if text.length() < 3:
		_label(_found, Strings.t("online.find_short"))
		return
	_client.run(OnlineAccount.search.bind(text), _on_found)


func _on_found(answer: Dictionary) -> void:
	_clear(_found)
	if not answer["ok"]:
		_say_error(answer)
		return
	var players: Array = answer["data"].get("players", [])
	if players.is_empty():
		_label(_found, Strings.t("online.find_none"))
	for player in players:
		var row := _row(_found)
		var label := _label(row, str(player))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(row, Strings.t("online.invite_them"), _on_invite_name.bind(str(player)))


## A match for them: make a code, then leave it for that gardener.
func _on_invite_name(gardener: String) -> void:
	_clear(_found)
	_say("online.working")
	_client.run(_invite_gardener.bind(gardener), _on_name_invited.bind(gardener))


func _invite_gardener(gardener: String) -> Dictionary:
	var made := await _client.create_match()
	if not made["ok"]:
		return made
	var sent := await OnlineAccount.invite(gardener, made["code"])
	if not sent["ok"]:
		await _client.resign(made["code"])  # nobody will join it
		return sent
	OnlineClient.set_friend(made["code"], str(sent["data"].get("to", gardener)))
	return made


func _on_name_invited(answer: Dictionary, gardener: String) -> void:
	if answer["ok"]:
		_find_field.text = ""
		_say("online.invited", {"name": gardener})
	else:
		_say_error(answer)
	_rebuild()


func _on_accept(invite: Dictionary) -> void:
	_say("online.working")
	_client.run(_take_invite.bind(invite), _on_joined)


func _take_invite(invite: Dictionary) -> Dictionary:
	var joined := await _client.join(str(invite["code"]))
	# Kept if the server couldn't be reached; done with if joined or no longer possible.
	if joined["ok"] or joined["error"] in ["no_such_match", "match_full", "own_match", "not_your_match"]:
		await OnlineAccount.answer_invite(str(invite["id"]))
	if joined["ok"]:
		OnlineClient.set_friend(joined["code"], str(invite["from"]))
	return joined


func _on_decline(id: String) -> void:
	_client.run(OnlineAccount.answer_invite.bind(id), _on_done)


func _on_more(code: String) -> void:
	_more = code
	_rebuild()


func _on_block(gardener: String) -> void:
	_more = ""
	_client.run(OnlineAccount.block.bind(gardener), _on_said.bind("online.blocked", gardener))


func _on_report(gardener: String, reason: String) -> void:
	_more = ""
	_client.run(OnlineAccount.report.bind(gardener, reason), _on_said.bind("online.reported", gardener))


func _on_said(answer: Dictionary, key: String, gardener: String) -> void:
	if answer["ok"]:
		_say(key, {"name": gardener})
	else:
		_say_error(answer)
	_rebuild()


## Opens the match where this phone left off, so the friend's new plantings play out; a
## finished one that was already watched goes straight to the result.
func _open_match(code: String) -> void:
	var saved := OnlineClient.entry(code)
	var view: Dictionary = saved["view"]
	var count := OnlineClient.resume_index(code)
	var watched := count >= OnlineClient.known_moves(code).size()
	if str(view["status"]) == "over" and (watched or int(view["resigned"]) >= 0):
		var record := OnlineClient.record_for(code)
		_client.record_if_finished(code)
		if record.state_at().is_over():
			App.goto("result", {"record": record})
		return
	App.goto("match", {"record": OnlineClient.record_for(code, count)})


# ---- small helpers -----------------------------------------------------------

func _busy(on: bool) -> void:
	_invite.disabled = on
	_join.disabled = on


func _say(key: String, args: Dictionary = {}) -> void:
	_notice.text = Strings.t(key, args)
	_notice.show()


func _say_error(answer: Dictionary) -> void:
	var key := "online.error_" + str(answer["error"])
	_say(key if Strings.has(key) else "online.error_server")


func _section(box: Control) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", 10)
	box.add_child(out)
	return out


## A card that holds something waiting for this gardener: a warmer paper and a gilt edge.
func _warm(column: Control) -> void:
	var panel := column.get_parent() as PanelContainer
	var box: StyleBoxFlat = panel.get_theme_stylebox("panel").duplicate()
	box.bg_color = Color8(253, 247, 230)
	box.border_color = Color(Look.RING, 0.75)
	box.shadow_color = Color(0.55, 0.38, 0.08, 0.16)
	panel.add_theme_stylebox_override("panel", box)


## Words beside a medallion or under a name, left to right.
func _lead(box: Control, text: String) -> Label:
	var label := _label(box, text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## A row of a field and its button, or of buttons side by side.
func _pair(box: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	return row


func _row(box: Control) -> HFlowContainer:
	var row := HFlowContainer.new()  # wraps on a narrow phone
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(row)
	return row


func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _field(box: Control, hint: String, length: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = Strings.t(hint)
	field.max_length = length
	field.context_menu_enabled = false  # the engine's own menu would not match the app
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 48
	box.add_child(field)
	return field


func _label(box: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if box is HFlowContainer:
		label.custom_minimum_size.x = 150
	box.add_child(label)
	return label


func _button(box: Control, text: String, action: Callable, main := false) -> Button:
	var button := Button.new()
	button.text = text
	if main:
		button.theme_type_variation = &"PrimaryButton"
	button.custom_minimum_size = Vector2(88, 48)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(func(): Feedback.play(&"tap"))
	button.pressed.connect(action, CONNECT_DEFERRED)
	box.add_child(button)
	return button
