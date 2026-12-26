class_name OnlineMatchBar
extends Label
## What a friend match adds to the match screen: Resign (tap twice) beside Home, and a line above
## the bed only when there is something to say about the connection. It also notices a friend
## resigning during this turn. The line takes no room otherwise: short phones have none to spare.

const CHECK_SECONDS := 15.0

var code := ""
var resign: Button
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
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 13)
	add_theme_color_override("font_color", Palette.INK)
	# Said quietly, on a soft band of paper, so it reads as news and not as an alarm.
	var band := StyleBoxFlat.new()
	band.bg_color = Color(Palette.SOIL, 0.6)
	band.border_color = Color(Palette.LINE, 0.9)
	band.set_border_width_all(1)
	band.set_corner_radius_all(UiTheme.CORNER)
	band.content_margin_left = 12
	band.content_margin_right = 12
	band.content_margin_top = 2
	band.content_margin_bottom = 2
	band.anti_aliasing = true
	add_theme_stylebox_override("normal", band)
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


## Puts the Resign button just before `next` in its row.
func place_resign(next: Button) -> void:
	resign = Button.new()
	BoardUi.word(resign)
	resign.icon = null
	resign.custom_minimum_size.x = 72
	resign.pressed.connect(_on_resign)
	var row := next.get_parent()
	row.add_child(resign)
	row.move_child(resign, next.get_index())
	_update()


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
	if not OnlineClient.reachable:
		_say("online.bar_offline_kept" if waiting else "online.bar_offline")
	elif waiting:
		_say("online.bar_sending")
	else:
		_say("")
	if resign != null:
		resign.visible = view["status"] == "playing"
		resign.text = Strings.t("online.resign_confirm" if _confirm else "online.resign")


func _say(key: String) -> void:
	text = "" if key.is_empty() else Strings.t(key)
	visible = not key.is_empty()


func _on_resign() -> void:
	Feedback.play(&"tap")
	if not _confirm:
		_confirm = true
		_update()
		return
	_confirm = false
	resign.disabled = true
	var client := OnlineClient.shared()
	client.run(client.resign.bind(code), _on_resigned)


func _on_resigned(answer: Dictionary) -> void:
	resign.disabled = false
	if answer["ok"]:
		_update()
	else:
		var key := "online.error_" + str(answer["error"])
		_say(key if Strings.has(key) else "online.error_server")
