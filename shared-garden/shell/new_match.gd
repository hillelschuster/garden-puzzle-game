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

	Ui.section(column, Strings.t("shell.who_first"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var group := ButtonGroup.new()
	you_first = _choice(row, "shell.you_first", group)
	they_first = _choice(row, "shell.they_first", group)
	var mine: bool = Save.get_value("shell", "you_first", true)
	(you_first if mine else they_first).set_pressed_no_signal(true)
	you_first.toggled.connect(func(on): Save.set_value("shell", "you_first", on))
	Ui.label(column, Strings.t("shell.first_rule"), &"Caption")
	Ui.gap(column, 8)
	Ui.label(column, Strings.t("rewards.goals_title"), &"Caption")
	for goal in Rewards.GOALS:
		Collection.goal_line(column, goal)

	var ladder := VBoxContainer.new()
	ladder.add_theme_constant_override("separation", 0)
	column.add_child(ladder)
	Ui.rule(ladder)
	Rewards.sync()
	var have := Rewards.stars()
	for id in Neighbours.LADDER:
		cards[id] = _neighbour(ladder, id,
			Rewards.GOALS.map(func(goal): return "%s.%s" % [id, goal] in have))


func seats_against(id: String) -> Array:
	var me := {"type": "human"}
	var them := {"type": "bot", "id": id}
	return [me, them] if you_first.button_pressed else [them, me]


func _choice(parent: Control, key: String, group: ButtonGroup) -> CheckBox:
	var box := CheckBox.new()
	box.text = Strings.t(key)
	box.button_group = group
	box.custom_minimum_size.y = 48
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.pressed.connect(func(): Feedback.play(&"tap"))
	parent.add_child(box)
	return box


## A button as tall as its two lines: plant, name and style, and the stars earned there.
func _neighbour(column: Control, id: String, earned: Array) -> Button:
	var card := Ui.button(column, "", func(): App.goto("match", {"seats": seats_against(id)}))
	card.theme_type_variation = &"EntryButton"
	card.name = id
	card.custom_minimum_size.y = 88
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -4
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var plant := TextureRect.new()
	plant.texture = PlantArt.plant_texture(EMBLEMS[id], 1, 128)
	plant.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plant.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plant.custom_minimum_size = Vector2(52, 52)
	plant.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(plant)

	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	Ui.label(words, Strings.t("neighbours." + id), &"Heading")
	Ui.label(words, Strings.t("neighbours.%s_about" % id), &"Caption")

	var stars := StarRow.new(earned, 9.0)
	stars.name = "Stars"
	row.add_child(stars)
	return card
