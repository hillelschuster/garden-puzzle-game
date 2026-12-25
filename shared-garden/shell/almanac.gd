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

	Ui.label(column, Strings.t("shell.neighbours_beaten",
		{"count": stats["beaten"].size(), "total": Neighbours.LADDER.size()}), &"Heading")
	var ladder := VBoxContainer.new()
	ladder.add_theme_constant_override("separation", 4)
	column.add_child(ladder)
	Ui.rule(ladder)
	for id in Neighbours.LADDER:
		var line: Dictionary = stats["neighbours"][id]
		var row := HBoxContainer.new()
		ladder.add_child(row)
		if id in stats["beaten"]:
			Ui.tick(row)
		else:
			Ui.drawing(row, Vector2(28, 28), func(on: Control):
				on.draw_arc(on.size * 0.5, 12.0, 0.0, TAU, 32, Palette.LINE, 2.0, true))
		var who := Ui.label(row, Strings.t("neighbours." + id))
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var score := Ui.label(row, Strings.t("shell.won_lost", line), &"Caption")
		score.autowrap_mode = TextServer.AUTOWRAP_OFF

	Ui.gap(column, 8)
	var others := VBoxContainer.new()
	others.add_theme_constant_override("separation", 6)
	column.add_child(others)
	Ui.rule(others)
	_fact(others, "shell.against_friends", Strings.t("shell.won_lost", stats["friends"]))
	_fact(others, "shell.on_one_phone", Strings.t("shell.matches", {"count": stats["same_phone"]}))
	var today := Time.get_date_string_from_system()
	var days := Stats.streak(today, str(Save.get_value("daily", "last_solved", "")),
		int(Save.get_value("daily", "streak", 0)))
	_fact(others, "shell.streak", Strings.t("shell.days", {"count": days}))
	_fact(others, "shell.best_streak",
		Strings.t("shell.days", {"count": int(Save.get_value("daily", "best", 0))}))

	if stats["recent"].is_empty():
		Ui.gap(column, 6)
		Ui.label(column, Strings.t("shell.no_matches"), &"", true)
		Ui.button(column, Strings.t("shell.play_neighbour"), func(): App.goto("new_match"), true)
		return
	Ui.gap(column, 8)
	Ui.section(column, Strings.t("shell.recent"))
	var recent := VBoxContainer.new()
	recent.add_theme_constant_override("separation", 0)
	column.add_child(recent)
	for game in stats["recent"]:
		var record: MatchRecord = game["record"]
		var out := Ui.entry(recent, _line(game), func(): App.goto("result", {"record": record}))
		out.add_theme_font_size_override("font_size", 17)
		out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recent_buttons.append(out)


func _fact(parent: Control, key: String, value: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	Ui.label(row, Strings.t(key)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(row, value, &"Caption").autowrap_mode = TextServer.AUTOWRAP_OFF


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
