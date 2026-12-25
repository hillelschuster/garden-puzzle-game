extends Control
## The record of the garden: the neighbour ladder, friends, the daily streak and recent matches.

const Ui := preload("res://shell/ui.gd")
const Stats := preload("res://shell/almanac_stats.gd")
const Neighbours := preload("res://neighbours/neighbours.gd")

var stats: Dictionary
var recent_buttons: Array[Button] = []


func _ready() -> void:
	var column := Ui.page(self, Strings.t("shell.almanac"))
	stats = Stats.from_history(Save.finished_matches())
	var plants := {"beginner": Garden.LETTUCE, "rose_grower": Garden.ROSE, "mint_spreader": Garden.MINT,
		"shade_maker": Garden.SUNFLOWER, "old_hand": Garden.HIVE}

	var board := Ui.painted_card(column, 0, 16, Palette.LINE, 12)
	Ui.label(board, Strings.t("shell.neighbours_beaten",
		{"count": stats["beaten"].size(), "total": Neighbours.LADDER.size()}), &"Heading")
	Ui.gap(board, 8)
	for id in Neighbours.LADDER:
		var line: Dictionary = stats["neighbours"][id]
		var beaten: bool = id in stats["beaten"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.custom_minimum_size.y = 46
		board.add_child(row)
		if row.get_index() > 2:
			row.draw.connect(func():
				row.draw_line(Vector2(48, 0.5), Vector2(row.size.x, 0.5), Color(Palette.LINE, 0.9), 1.0))
		Ui.drawing(row, Vector2(38, 38), func(on: Control):
			Ui.medallion(on, on.size * 0.5, 18.0, plants.get(id, Garden.LETTUCE), false))
		var who := Ui.label(row, Strings.t("neighbours." + id))
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_theme_font_override("font", Type.serif(600))
		who.add_theme_font_size_override("font_size", 18)
		who.add_theme_color_override("font_color", Palette.INK if beaten else Palette.MUTED)
		var score := Ui.label(row, Strings.t("shell.won_lost", line), &"Caption")
		score.autowrap_mode = TextServer.AUTOWRAP_OFF
		if beaten:
			Ui.drawing(row, Vector2(28, 36), func(on: Control):
				BedArt.draw_glow(on, on.size * 0.5, 17.0, Color(1.0, 0.82, 0.38, 0.45))
				Icons.draw(on, "ribbon", on.size * 0.5, 14.0))
		else:
			Ui.drawing(row, Vector2(28, 36), func(on: Control):
				Icons.draw(on, "seed", on.size * 0.5, 10.0, false, Color(1, 1, 1, 0.7)))

	Ui.gap(column, 2)
	var today := Time.get_date_string_from_system()
	var days := Stats.streak(today, str(Save.get_value("daily", "last_solved", "")),
		int(Save.get_value("daily", "streak", 0)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	_figure(grid, "shell.streak", _days(days), "sun", days > 0)
	_figure(grid, "shell.best_streak", _days(int(Save.get_value("daily", "best", 0))), "laurel")
	_figure(grid, "shell.against_friends", Strings.t("shell.won_lost", stats["friends"]), "letter")
	_figure(grid, "shell.on_one_phone", Strings.t("shell.matches", {"count": stats["same_phone"]}), "pots")

	if stats["recent"].is_empty():
		Ui.gap(column, 6)
		Ui.label(column, Strings.t("shell.no_matches"), &"Note", true)
		Icons.on_button(Ui.button(column, Strings.t("shell.play_neighbour"),
			func(): App.goto("new_match"), true), "hat", 24, true)
		return
	Ui.gap(column, 6)
	Ui.label(column, Strings.t("shell.recent").to_upper(), &"Kicker")
	var recent := Ui.list_card(column)
	for game in stats["recent"]:
		var record: MatchRecord = game["record"]
		var out := Ui.list_row(recent, _line(game), func(): App.goto("result", {"record": record}),
			_mark(game), 48)
		out.add_theme_font_size_override("font_size", 17)
		out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		out.add_theme_constant_override("icon_max_width", 26)
		if not game["won"] and game["kind"] != "same_phone":
			out.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.6))
			out.add_theme_color_override("icon_pressed_color", Color(1, 1, 1, 0.6))
			out.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 0.6))
		recent_buttons.append(out)


## Won: a laurel. Lost: an empty seed. Two people on one phone: their two pots.
func _mark(game: Dictionary) -> String:
	if str(game["kind"]) == "same_phone":
		return "pots"
	return "laurel" if game["won"] else "seed"


func _days(count: int) -> String:
	return Strings.t("shell.day_one" if count == 1 else "shell.days", {"count": count})


## A figure of the almanac on its own small card: what it counts in small capitals, the figure in
## serif under it, a painted mark in the corner. `lit` warms a figure worth being proud of.
func _figure(parent: Control, key: String, value: String, mark: String, lit := false) -> void:
	var box := Ui.painted_card(parent, 2, 14, Ui.GOLD_EDGE if lit else Palette.LINE, 12)
	var panel := box.get_parent() as Control
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y = 84
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	var caption := Ui.label(top, Strings.t(key).to_upper(), &"Kicker")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var corner := Ui.drawing(top, Vector2(24, 24), func(on: Control):
		if lit:
			BedArt.draw_glow(on, on.size * 0.5, 22.0, Color(1.0, 0.84, 0.40, 0.6))
		Icons.draw(on, mark, on.size * 0.5, 12.0))
	corner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var figure := Ui.label(box, value)
	figure.add_theme_font_override("font", Type.serif(600))
	figure.add_theme_font_size_override("font_size", 24)
	figure.autowrap_mode = TextServer.AUTOWRAP_OFF


func _line(game: Dictionary) -> String:
	var args := {"you": game["you"], "them": game["them"]}
	var result := "won" if game["won"] else "lost"
	match str(game["kind"]):
		"neighbour":
			args["name"] = Strings.t("neighbours." + str(game["id"]))
			return Strings.t("shell.%s_neighbour" % result, args)
		"friend":
			return Strings.t("shell.%s_friend" % result, args)
	# Two people on one phone: say which pots won.
	return Strings.t("shell.dark_won" if game["won"] else "shell.light_won", args)
