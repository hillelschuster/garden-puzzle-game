class_name OnlineMatchBar
extends HBoxContainer
## The line above the bed in a friend match: who it is against, whether the server can be
## reached, and Resign (tap twice). It also notices a friend resigning during this turn.

const CHECK_SECONDS := 15.0

var code := ""
var _label: Label
var _resign: Button
var _confirm := false

static var _left: Node  ## the match screen already on its way out


## Back to where the match was opened from, saying why. Safe to call twice.
static func leave(reason: String) -> void:
	if App.current != "match" or _left == App.current_screen:
		return
	_left = App.current_screen
	OnlineClient.notice = reason
	App.back()


func _ready() -> void:
	_label = Label.new()
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 13)
	add_child(_label)
	_resign = Button.new()
	_resign.custom_minimum_size = Vector2(88, 40)
	_resign.add_theme_font_size_override("font_size", 14)
	_resign.pressed.connect(_on_resign)
	add_child(_resign)
	var client := OnlineClient.shared()
	client.match_changed.connect(_on_match_changed)
	client.connection_changed.connect(_on_connection)
	var timer := Timer.new()
	timer.wait_time = CHECK_SECONDS
	timer.autostart = true
	timer.timeout.connect(_check_server)
	add_child(timer)
	_update()
	_check_server()


func text() -> String:
	return _label.text


func _check_server() -> void:
	if not OnlineConfig.server_url().is_empty():
		OnlineClient.shared().refresh(code)


func _on_match_changed(changed: String) -> void:
	if changed == code:
		_update()


func _on_connection(_reachable: bool) -> void:
	_update()


func _update() -> void:
	var saved := OnlineClient.entry(code)
	var view: Dictionary = saved.get("view", {})
	if view.is_empty() or saved.get("expired", false):
		leave("gone")
		return
	if int(view["resigned"]) >= 0:
		leave("you_resigned" if int(view["resigned"]) == int(view["you"]) else "friend_resigned")
		return
	var waiting: bool = not (saved.get("outbox", []) as Array).is_empty()
	var friend := OnlineClient.friend_of(code)
	if not OnlineClient.reachable:
		_label.text = Strings.t("online.bar_offline_kept" if waiting else "online.bar_offline")
	elif waiting:
		_label.text = Strings.t("online.bar_sending")
	elif friend != "":
		_label.text = Strings.t("online.bar_against", {"name": friend})
	else:
		_label.text = Strings.t("online.bar_match", {"code": code})
	_resign.visible = view["status"] == "playing"
	_resign.text = Strings.t("online.resign_confirm" if _confirm else "online.resign")


func _on_resign() -> void:
	Feedback.play(&"tap")
	if not _confirm:
		_confirm = true
		_update()
		return
	_confirm = false
	_resign.disabled = true
	var client := OnlineClient.shared()
	client.run(client.resign.bind(code), _on_resigned)


func _on_resigned(answer: Dictionary) -> void:
	_resign.disabled = false
	if answer["ok"]:
		_update()
	else:
		var key := "online.error_" + str(answer["error"])
		_label.text = Strings.t(key if Strings.has(key) else "online.error_server")
