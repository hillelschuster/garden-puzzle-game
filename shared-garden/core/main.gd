extends Control
## Root of the app: paper background, theme, safe area, the Android back button.

var _host: Control


func _ready() -> void:
	theme = UiTheme.build()
	var paper := ColorRect.new()
	paper.color = Palette.PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	_host = Control.new()
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_host)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	App.host = _host
	App.goto("home")


## Keeps screens clear of notches and system bars.
func _apply_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	if window.x <= 0 or window.y <= 0:
		return
	var ratio := get_viewport_rect().size / Vector2(window)
	_host.offset_left = maxf(0.0, safe.position.x * ratio.x)
	_host.offset_top = maxf(0.0, safe.position.y * ratio.y)
	_host.offset_right = -maxf(0.0, (window.x - safe.end.x) * ratio.x)
	_host.offset_bottom = -maxf(0.0, (window.y - safe.end.y) * ratio.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		App.back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		App.back()
