extends Control
## "Your gardener": signing in with Google or Apple, the name friends search for, who is
## blocked, signing out and deleting the account.

const Ui := preload("res://shell/ui.gd")
const Look := preload("res://online/online_look.gd")

var _box: VBoxContainer
var _notice: Label
var _body: VBoxContainer
var _code_field: LineEdit
var _name_field: LineEdit
var _confirm_delete := false
var _client: OnlineClient


func _ready() -> void:
	_box = Ui.page(self, Strings.t("account.title"))
	_notice = Ui.label(_box, "", &"", true)
	_notice.hide()
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_box.add_child(_body)
	if OnlineConfig.server_url().is_empty():
		Ui.gap(_body, 6)
		Look.empty_card(_body, "person", Strings.t("online.off"))
		return
	_client = OnlineClient.shared()
	_build()
	_client.run(OnlineAccount.fetch_info, _on_news)
	if OnlineAccount.signed_in():
		_client.run(OnlineAccount.refresh, _on_news)


func _on_news(answer: Dictionary) -> void:
	if not answer["ok"] and answer["error"] in ["offline", "signed_out"]:
		_say_error(answer)
	# Not while someone types: rebuilding would take the words away.
	var typing := (_code_field != null and _code_field.text != "") or (_name_field != null
		and _name_field.has_focus())
	if not typing:
		_build()


func _build() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_code_field = null
	_name_field = null
	if OnlineAccount.signed_in():
		_build_profile()
	elif not OnlineAccount.pending().is_empty():
		_build_code()
	else:
		_build_sign_in()
	_build_links()


func _build_sign_in() -> void:
	var card := Ui.card(_body, 12)
	var art := Look.medallion(card, "person", 76.0, true)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Ui.label(card, Strings.t("account.why"), &"Heading", true).add_theme_font_size_override("font_size", 20)
	var offered := OnlineAccount.providers()
	if offered.is_empty():
		Ui.label(card, Strings.t("account.not_offered"), &"Caption", true)
	for provider in ["google", "apple"]:
		if provider in offered:
			Ui.button(card, Strings.t("account.with_" + provider), _on_sign_in.bind(provider))
	if not offered.is_empty():
		Ui.label(card, Strings.t("account.what_is_kept"), &"Caption", true)


func _build_code() -> void:
	var card := Ui.card(_body, 12)
	var art := Look.medallion(card, "lock", 60.0, true)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Ui.label(card, Strings.t("account.enter_code"), &"", true)
	_code_field = _field(card, "account.code_hint", 7)
	_code_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_code_field.text_submitted.connect(func(_text): _on_code())
	Ui.button(card, Strings.t("account.finish"), _on_code, true)
	Ui.button(card, Strings.t("online.cancel"), func():
		OnlineAccount.cancel_sign_in()
		_notice.hide()
		_build())


func _build_profile() -> void:
	var me := OnlineAccount.me()
	var mine := str(me.get("name", ""))
	var card := Ui.card(_body, 12)
	var head := Look.headed(card, "person")
	Look.name_label(head, Strings.t("account.name"), 20)
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 8)
	card.add_child(entry)
	_name_field = _field(entry, "account.name_hint", 16)
	_name_field.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var save := Ui.button(entry, Strings.t("account.save_name"), _on_name, mine == "")
	save.custom_minimum_size = Vector2(0, 48)
	save.add_theme_font_size_override("font_size", 15)
	_name_field.text = mine
	_name_field.text_submitted.connect(func(_text): _on_name())
	Ui.label(card, Strings.t("account.name_note"), &"Caption")

	var findable := Ui.card(_body, 0)
	var row := Look.headed(findable, "search")
	var words := Ui.label(row, Strings.t("account.findable"))
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var find := CheckButton.new()
	find.tooltip_text = Strings.t("account.findable")
	find.mouse_filter = Control.MOUSE_FILTER_PASS
	find.button_pressed = bool(me.get("findable", true))
	find.toggled.connect(func(on: bool): _client.run(OnlineAccount.set_findable.bind(on), _on_done.bind("")))
	row.add_child(find)

	var blocked: Array = me.get("blocked", [])
	if not blocked.is_empty():
		var list := Ui.card(_body, 6)
		Look.name_label(Look.headed(list, "lock"), Strings.t("account.blocked"), 20)
		for one in blocked:
			var label := str(one["name"]) if str(one["name"]) != "" else Strings.t("account.unnamed")
			var unblock := Ui.button(list, Strings.t("account.unblock", {"name": label}), func():
				_client.run(OnlineAccount.unblock.bind(str(one["id"])), _on_done.bind("")))
			Icons.on_button(unblock, "close", 16)
			Look.center_icon(unblock)
			unblock.add_theme_font_size_override("font_size", 15)
			unblock.custom_minimum_size.y = 46

	var leave := Ui.card(_body, 8)
	var out := Ui.button(leave, Strings.t("account.sign_out"), func():
		_client.run(OnlineAccount.sign_out, _on_signed_out))
	Icons.on_button(out, "back", 20)
	Look.center_icon(out)
	var delete := Ui.button(leave, Strings.t("account.delete_confirm" if _confirm_delete else "account.delete"), _on_delete)
	Look.quiet(delete, true)
	delete.add_theme_font_size_override("font_size", 15)
	if _confirm_delete:
		# The second tap deletes for good: say so in the button itself.
		for state in ["normal", "hover"]:
			var box := (delete.get_theme_stylebox(state) as StyleBoxFlat)
			box.bg_color = Color(Look.DANGER, 0.08)
			box.border_color = Color(Look.DANGER, 0.5)
			box.set_border_width_all(1)
	Ui.label(leave, Strings.t("account.delete_note"), &"Caption", true)


func _build_links() -> void:
	var card := Ui.card(_body, 0)
	var privacy := Ui.entry(card, Strings.t("account.privacy"), func(): OS.shell_open(OnlineAccount.privacy_url()), "book")
	var support := Ui.entry(card, Strings.t("account.support"), func(): OS.shell_open(OnlineAccount.support_url()), "letter")
	for link in [privacy, support]:
		link.custom_minimum_size.y = 54
		link.add_theme_font_size_override("font_size", 18)
		Icons.on_button(link, "book" if link == privacy else "letter", 26)
		link.add_theme_constant_override("h_separation", 12)
	# The last row needs no hairline under it.
	support.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	support.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	if OnlineAccount.contact() != "":
		Ui.gap(card, 6)
		Ui.label(card, Strings.t("account.contact", {"contact": OnlineAccount.contact()}), &"Caption", true)


# ---- actions -----------------------------------------------------------------

func _on_sign_in(provider: String) -> void:
	_say("online.working")
	_client.run(OnlineAccount.start_sign_in.bind(provider), _on_started)


func _on_started(answer: Dictionary) -> void:
	if not answer["ok"]:
		_say_error(answer)
		return
	_notice.hide()
	_build()
	# On iPhone the page opens inside the app, as App Review asks (ios/ provides it); the class
	# exists nowhere else.
	var url := str(answer["data"]["url"])
	if not (ClassDB.class_exists(&"GardenNative") and ClassDB.class_call_static(&"GardenNative", &"open_url", url)):
		OS.shell_open(url)


func _on_code() -> void:
	var digits := _code_field.text.replace(" ", "")
	if digits.length() != 6:
		_say("account.six_digits")
		return
	_say("online.working")
	_client.run(OnlineAccount.finish_sign_in.bind(digits), _on_signed_in)


func _on_signed_in(answer: Dictionary) -> void:
	if answer["ok"]:
		_notice.hide()
	else:
		_say_error(answer)
	_code_field = null
	_build()


func _on_name() -> void:
	var wanted := _name_field.text.strip_edges()
	if wanted.is_empty():
		return
	_name_field.release_focus()
	_say("online.working")
	_client.run(OnlineAccount.choose_name.bind(wanted), _on_done.bind("account.saved"))


func _on_done(answer: Dictionary, said: String) -> void:
	if not answer["ok"]:
		_say_error(answer)
		if answer["error"] != "signed_out":
			return  # keep what was typed
	elif said != "":
		_say(said)
	else:
		_notice.hide()
	_build()


func _on_signed_out(_answer: Dictionary) -> void:
	_build()


func _on_delete() -> void:
	if not _confirm_delete:
		_confirm_delete = true
		_build()
		return
	_confirm_delete = false
	_say("online.working")
	_client.run(OnlineAccount.delete_account, _on_done.bind("account.deleted"))


# ---- small helpers -----------------------------------------------------------

func _field(box: Control, hint: String, length: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = Strings.t(hint)
	field.max_length = length
	field.context_menu_enabled = false
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size.y = 48
	box.add_child(field)
	return field


func _say(key: String, args: Dictionary = {}) -> void:
	_notice.text = Strings.t(key, args)
	_notice.show()


func _say_error(answer: Dictionary) -> void:
	var key := "online.error_" + str(answer["error"])
	_say(key if Strings.has(key) else "online.error_server")
