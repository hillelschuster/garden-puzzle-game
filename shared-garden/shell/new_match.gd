extends Control
## The neighbour ladder: five computer gardeners, easiest first. Pick who plants first, then
## tap a neighbour.

const Ui := preload("res://shell/ui.gd")
const Neighbours := preload("res://neighbours/neighbours.gd")
const Rewards := preload("res://rewards/rewards.gd")
const StarRow := preload("res://rewards/star_row.gd")
const Collection := preload("res://rewards/collection.gd")

const EMBLEMS := {
	"beginner": Garden.LETTUCE, "rose_grower": Garden.ROSE, "mint_spreader": Garden.MINT,
	"shade_maker": Garden.SUNFLOWER, "old_hand": Garden.HIVE,
}

var cards: Dictionary = {}  ## neighbour id -> Button
var you_first: CheckBox
var they_first: CheckBox


func _ready() -> void:
	var column := Ui.page(self, Strings.t("shell.ladder_title"))

	Ui.label(column, Strings.t("shell.who_first").to_upper(), &"Kicker")
	var track := PanelContainer.new()
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(Palette.SOIL, 0.75)
	groove.set_corner_radius_all(14)
	groove.border_color = Color(Palette.LINE, 0.9)
	groove.set_border_width_all(1)
	groove.set_content_margin_all(4)
	groove.anti_aliasing = true
	track.add_theme_stylebox_override("panel", groove)
	column.add_child(track)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	track.add_child(row)
	var group := ButtonGroup.new()
	you_first = _choice(row, "shell.you_first", group)
	they_first = _choice(row, "shell.they_first", group)
	var mine: bool = Save.get_value("shell", "you_first", true)
	(you_first if mine else they_first).set_pressed_no_signal(true)
	you_first.toggled.connect(func(on): Save.set_value("shell", "you_first", on))
	Ui.label(column, Strings.t("shell.first_rule"), &"Caption")
	Ui.gap(column, 2)

	var goals := Ui.painted_card(column, 5, 14, Palette.LINE)
	var heading := Ui.label(goals, Strings.t("rewards.goals_title"), &"Caption")
	heading.add_theme_color_override("font_color", Palette.INK)
	for goal in Rewards.GOALS:
		Collection.goal_line(goals, goal)
	Ui.gap(column, 4)

	var ladder := VBoxContainer.new()
	ladder.add_theme_constant_override("separation", 10)
	column.add_child(ladder)
	Rewards.sync()
	var have := Rewards.stars()
	var next_found := false
	for id in Neighbours.LADDER:
		var earned: Array = Rewards.GOALS.map(func(goal): return "%s.%s" % [id, goal] in have)
		var next: bool = not next_found and earned.has(false)
		next_found = next_found or next
		cards[id] = _neighbour(ladder, id, earned, next)


func seats_against(id: String) -> Array:
	var me := {"type": "human"}
	var them := {"type": "bot", "id": id}
	return [me, them] if you_first.button_pressed else [them, me]


## One half of the switch: the chosen half is a card raised out of the groove.
func _choice(parent: Control, key: String, group: ButtonGroup) -> CheckBox:
	var box := CheckBox.new()
	box.text = Strings.t(key)
	box.button_group = group
	box.custom_minimum_size.y = 46
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var flat := StyleBoxEmpty.new()
	flat.set_content_margin_all(8)
	var raised := Ui.Card.new(Palette.LINE, false, 8.0)
	raised.radius = 11.0
	for state in ["normal", "hover", "disabled"]:
		box.add_theme_stylebox_override(state, flat)
	for state in ["pressed", "hover_pressed"]:
		box.add_theme_stylebox_override(state, raised)
	box.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	box.add_theme_font_override("font", Type.sans_bold())
	box.add_theme_color_override("font_color", Palette.MUTED)
	box.add_theme_color_override("font_hover_color", Palette.MUTED)
	box.add_theme_color_override("font_pressed_color", Palette.INK)
	box.add_theme_color_override("font_hover_pressed_color", Palette.INK)
	box.pressed.connect(func(): Feedback.play(&"tap"))
	parent.add_child(box)
	return box


## A card for each neighbour: their portrait, name and style, and the stars earned there. The
## next one to beat has a gilded edge.
func _neighbour(column: Control, id: String, earned: Array, next: bool) -> Button:
	var card := Ui.button(column, "", func(): App.goto("match", {"seats": seats_against(id)}))
	Ui.card_button(card, Ui.GOLD_EDGE if next else Palette.LINE)
	card.name = id
	card.custom_minimum_size.y = 86
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -14
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var all_three: bool = not earned.has(false)
	Ui.drawing(row, Vector2(64, 64), func(on: Control):
		Ui.medallion(on, on.size * 0.5, 29.0, EMBLEMS[id], all_three))

	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 1)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	Ui.label(words, Strings.t("neighbours." + id), &"Heading")
	Ui.label(words, Strings.t("neighbours.%s_about" % id), &"Caption")

	var stars := StarRow.new(earned, 10.0)
	stars.name = "Stars"
	row.add_child(stars)
	return card
