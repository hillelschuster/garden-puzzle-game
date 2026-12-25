extends Control
## The first screen: the kept match if there is one, the ways to play, then almanac and settings.
## Someone who has neither finished a match nor the lessons is offered the lessons first.

const Ui := preload("res://shell/ui.gd")
const Neighbours := preload("res://neighbours/neighbours.gd")
const EMBLEM := [Garden.SUNFLOWER, Garden.ROSE, Garden.HIVE, Garden.FERN, Garden.LETTUCE]

var buttons: Dictionary = {}  ## text key -> Button


func _ready() -> void:
	var column := Ui.page(self, "", true)
	Ui.drawing(column, Vector2(300, 66), _paint_emblem)
	Ui.label(column, Strings.t("shell.title"), &"Title", true).add_theme_font_size_override("font_size", 36)
	Ui.label(column, Strings.t("shell.tagline"), &"Caption", true)
	Ui.gap(column, 10)

	var kept := Save.unfinished_match()
	var fresh: bool = kept == null and Save.finished_matches().is_empty() \
		and not Save.get_value("lessons", "finished", false)
	if fresh:
		_button(column, "lessons", func(): App.goto("lessons"), true)
		Ui.label(column, Strings.t("shell.new_here"), &"Caption", true)
	if kept != null:
		_button(column, "continue_match", func(): App.goto("match", {"record": kept}), true)
		Ui.label(column, _describe(kept), &"Caption", true)
	_button(column, "play_neighbour", func(): App.goto("new_match"), kept == null and not fresh)
	_button(column, "play_same_phone",
		func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]}))
	_button(column, "friends", func(): App.goto("friends"))
	column.add_child(OnlineBadge.new())
	_button(column, "daily", func(): App.goto("daily"))
	if not fresh:
		_button(column, "lessons", func(): App.goto("lessons"))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for screen in ["almanac", "settings"]:
		_button(row, screen, App.goto.bind(screen)).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _button(parent: Control, key: String, action: Callable, main := false) -> Button:
	var out := Ui.button(parent, Strings.t("shell." + key), action, main)
	buttons[key] = out
	return out


## "Season 2 of 4, against Rose Grower"
func _describe(record: MatchRecord) -> String:
	var state := record.state_at()
	var args := {"season": mini(state.season + 1, record.config.seasons), "total": record.config.seasons}
	for seat in record.seats:
		if seat.get("type", "human") == "bot":
			args["name"] = Strings.t("neighbours." + str(seat.get("id", Neighbours.LADDER[0])))
			return Strings.t("shell.kept_neighbour", args)
	return Strings.t("shell.kept_same_phone", args)


## A row of pots from the game, dark and light in turn.
func _paint_emblem(on: Control) -> void:
	var step := 58.0
	var x := on.size.x * 0.5 - step * (EMBLEM.size() - 1) * 0.5
	for i in EMBLEM.size():
		var at := Vector2(x + step * i, on.size.y * 0.5 + (6.0 if i % 2 == 1 else -6.0))
		PlantArt.draw_pot(on, at, 25.0, i % 2)
		PlantArt.draw_plant(on, EMBLEM[i], at, 16.0, i % 2)
