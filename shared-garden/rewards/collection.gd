extends Control
## The collection: how many stars, every look (tap one that is yours to use it) and how the
## rest are earned. open() may take {"moment": ids} or {"looks": {"pot": id, "bed": id}} (put on
## whether earned or not), which only the screen pictures use.

const Ui := preload("res://shell/ui.gd")
const Rewards := preload("res://rewards/rewards.gd")
const Stars := preload("res://rewards/stars.gd")
const StarBar := preload("res://rewards/star_bar.gd")
const StarRow := preload("res://rewards/star_row.gd")
const LookPicture := preload("res://rewards/look_picture.gd")
const Moment := preload("res://rewards/moment.gd")
const Neighbours := preload("res://neighbours/neighbours.gd")

const WORN_RIM := Color8(212, 160, 58)

var tiles: Dictionary = {}  ## look id -> Button

var _shelves: Dictionary = {}  ## "pot" / "bed" -> Container


func _ready() -> void:
	Rewards.sync()
	var column := Ui.page(self, Strings.t("rewards.collection"))
	var bar := StarBar.new(false)
	column.add_child(bar)

	for kind in ["pot", "bed"]:
		Ui.gap(column, 4)
		Ui.section(column, Strings.t("rewards.%ss" % kind))
		var shelf := GridContainer.new()
		shelf.columns = 4 if kind == "pot" else 3
		shelf.add_theme_constant_override("h_separation", 8)
		shelf.add_theme_constant_override("v_separation", 8)
		column.add_child(shelf)
		_shelves[kind] = shelf
		_fill(kind)
	Ui.label(column, Strings.t("rewards.note"), &"Caption", true)

	Ui.gap(column, 8)
	Ui.section(column, Strings.t("rewards.how"))
	var have := Rewards.stars()
	Ui.label(column, Strings.t("rewards.how_neighbours"), &"Heading")
	for goal in Rewards.GOALS:
		goal_line(column, goal)
	for id in Neighbours.LADDER:
		_source(column, Strings.t("neighbours." + id),
			StarRow.new(Rewards.GOALS.map(func(goal): return "%s.%s" % [id, goal] in have)))
	Ui.gap(column, 4)
	_single(column, Strings.t("rewards.how_lessons"), Rewards.LESSONS in have)
	for days in Rewards.STREAKS:
		_single(column, Strings.t("rewards.how_streak", {"days": days}), "streak.%d" % days in have)
	Ui.gap(column, 6)
	Ui.button(column, Strings.t("rewards.how_neighbours"), func(): App.goto("new_match"), true)


func open(params: Dictionary) -> void:
	if params.has("looks"):
		var looks: Dictionary = params["looks"]
		for kind in looks:
			Save.set_value("rewards", kind, str(looks[kind]))
		_fill("pot")
		_fill("bed")
	if params.has("moment"):
		var ids: Array = params["moment"]
		var moment := Moment.show_for(self, ids, maxi(0, Rewards.count() - ids.size()))
		moment.skip_ahead()


## A goal in words, behind a small star. The neighbour screen lists them the same way.
static func goal_line(parent: Control, goal: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	Ui.drawing(row, Vector2(16, 16), func(on: Control): Stars.star(on, on.size * 0.5, 7.0, true))
	Ui.label(row, Moment.goal_words(goal), &"Caption").size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _source(parent: Control, text: String, mark: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	Ui.label(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mark)


func _single(parent: Control, text: String, earned: bool) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	Ui.label(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.drawing(row, Vector2(24, 20), func(on: Control): Stars.star(on, on.size * 0.5, 8.0, earned))


func _fill(kind: String) -> void:
	var shelf: Control = _shelves[kind]
	for old in shelf.get_children():
		shelf.remove_child(old)
		old.queue_free()
	var count := Rewards.count()
	for item in Rewards.LOOKS:
		if item["kind"] == kind:
			tiles[item["id"]] = _tile(shelf, item, count >= item["stars"], Rewards.worn(kind) == item["id"])


func _tile(shelf: Control, item: Dictionary, open_now: bool, worn: bool) -> Button:
	var tile := Ui.button(shelf, "", func():
		if Rewards.wear(item["id"]):
			_fill(item["kind"]))
	tile.name = item["id"]
	tile.custom_minimum_size = Vector2(80, 112)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if worn:
		# A rim of gold and a little warm light round the look in use.
		var frame := BoardUi.card()
		frame.border_color = WORN_RIM
		frame.set_border_width_all(2)
		frame.shadow_color = Color(Shine.GOLD, 0.32)
		frame.shadow_size = 7
		frame.anti_aliasing = true
		for state in ["normal", "hover", "pressed"]:
			tile.add_theme_stylebox_override(state, frame)
	var inside := VBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_top = 6
	inside.offset_left = 6
	inside.offset_right = -6
	inside.offset_bottom = -4
	inside.add_theme_constant_override("separation", 0)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(inside)
	var picture := LookPicture.new(item["id"], item["kind"], not open_now)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.add_child(picture)
	Ui.label(inside, Strings.t("rewards.look_" + item["id"]), &"", true).add_theme_font_size_override("font_size", 13)
	var state := Strings.t("rewards.using") if worn else ("" if open_now else StarBar.stars_word(item["stars"]))
	var note := Ui.label(inside, state if not state.is_empty() else " ", &"Caption", true)
	note.add_theme_font_size_override("font_size", 11)
	if worn:
		note.add_theme_color_override("font_color", Stars.GOLD_DEEP)
	return tile
