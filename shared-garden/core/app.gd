extends Node
## Autoload "App": moves between screens. A screen's root may define open(params: Dictionary),
## called once it is on screen.

signal screen_changed(screen: String)

const Looks := preload("res://rewards/looks.gd")

var host: Control           ## set by core/main.gd
var current: String = ""
var current_screen: Node
var _history: Array = []    ## [name, params] of the screens behind this one


func goto(screen: String, params: Dictionary = {}, remember: bool = true) -> void:
	assert(Screens.PATHS.has(screen), "unknown screen " + screen)
	if remember and current != "" and current != screen:
		_history.append([current, current_screen.get_meta("params", {})])
	if screen == "home":
		_history.clear()
	else:
		_trim_history(screen)
	_show.call_deferred(screen, params)


## Returns to the previous screen; on the home screen it leaves the app.
func back() -> void:
	if current == "home":
		get_tree().quit()
		return
	var last: Array = _history.pop_back() if not _history.is_empty() else ["home", {}]
	# A match that has been left is never re-entered this way (home offers to continue it).
	while last[0] == "match" and not _history.is_empty():
		last = _history.pop_back()
	if last[0] == "match":
		last = ["home", {}]
	_show.call_deferred(last[0], last[1])


## Going to a screen that is already behind us goes back to it, so Back never walks round in a
## circle. A new match also leaves the finished one and its replay behind.
func _trim_history(screen: String) -> void:
	for i in _history.size():
		var behind: String = _history[i][0]
		if behind == screen or (screen == "match" and behind in ["result", "replay"]):
			_history.resize(i)
			return


func _show(screen: String, params: Dictionary) -> void:
	if host == null:
		return
	if current_screen != null:
		host.remove_child(current_screen)
		current_screen.queue_free()
	current = screen
	Looks.dress([])  # pots are plain until a screen with a garden says whose they are
	current_screen = load(Screens.PATHS[screen]).instantiate()
	current_screen.set_meta("params", params)
	host.add_child(current_screen)
	if current_screen.has_method("open"):
		current_screen.open(params)
	_settle(current_screen)
	screen_changed.emit(screen)


## The new screen comes up out of the paper, so a change of page is seen and not jumped.
func _settle(screen: Node) -> void:
	var page := screen as Control
	if page == null or bool(Save.get_value("settings", "reduced_motion", false)):
		return
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
