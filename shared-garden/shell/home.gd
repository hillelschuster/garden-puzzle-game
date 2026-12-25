extends Control
## The title page: the plate of specimens, the kept match if there is one, the ways to play, then
## almanac and settings. Someone who has neither finished a match nor the lessons is offered the
## lessons first.

const Ui := preload("res://shell/ui.gd")
const Plate := preload("res://shell/plate.gd")
const Rewards := preload("res://rewards/rewards.gd")
const StarBar := preload("res://rewards/star_bar.gd")
const Moment := preload("res://rewards/moment.gd")

## The painted icon beside each way in.
const MARKS := {"play_neighbour": "hat", "play_same_phone": "pots", "friends": "letter",
	"daily": "sun", "lessons": "sprout", "continue_match": "play", "almanac": "book", "settings": "tools"}

static var _shone := false  ## the plate catches the light once each time the app opens

var buttons: Dictionary = {}  ## text key -> Button


func _ready() -> void:
	var column := Ui.page(self, "", true)
	column.add_theme_constant_override("separation", 0)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	column.add_child(head)
	# The afternoon light the title sits in.
	head.draw.connect(func():
		BedArt.draw_glow(head, Vector2(head.size.x * 0.5, head.size.y * 0.42), head.size.x * 0.48,
			Color(1.0, 0.93, 0.70, 0.30)))
	var title := Ui.label(head, Strings.t("shell.title"), &"Title", true)
	title.add_theme_font_size_override("font_size", Type.DISPLAY)
	title.add_theme_constant_override("line_spacing", -6)
	Ui.label(head, Strings.t("shell.tagline"), &"Note", true)
	Ui.gap(column, 12)
	var plate := Plate.new()
	column.add_child(plate)
	if not _shone:
		_shone = true
		Shine.sweep(plate, 0.5)
	Ui.gap(column, 16)

	var kept := Save.unfinished_match()
	var fresh: bool = kept == null and Save.finished_matches().is_empty() \
		and not Save.get_value("lessons", "finished", false)
	if fresh:
		_lead(column, "lessons", func(): App.goto("lessons"))
		_under(column, Strings.t("shell.new_here"))
	if kept != null:
		_lead(column, "continue_match", func(): App.goto("match", {"record": kept}))
		_under(column, BoardText.kept_line(kept))
	var list: VBoxContainer
	if kept == null and not fresh:
		_lead(column, "play_neighbour", func(): App.goto("new_match"))
		Ui.gap(column, 12)
		list = Ui.list_card(column)
	else:
		list = Ui.list_card(column)
		_row(list, "play_neighbour", func(): App.goto("new_match"))
	_row(list, "play_same_phone",
		func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]}))
	_row(list, "friends", func(): App.goto("friends"))
	list.add_child(OnlineBadge.new())
	_row(list, "daily", func(): App.goto("daily"))
	if not fresh:
		_row(list, "lessons", func(): App.goto("lessons"))
	Ui.gap(column, 12)
	Rewards.sync()
	var stars := StarBar.new()
	Ui.card_button(stars, Ui.GOLD_EDGE, 0.0)
	stars.pressed.connect(func():
		Feedback.play(&"tap")
		App.goto("collection"))
	column.add_child(stars)
	buttons["collection"] = stars
	Ui.gap(column, 10)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for screen in ["almanac", "settings"]:
		var out := Ui.button(row, Strings.t("shell." + screen), App.goto.bind(screen))
		Ui.card_button(out)
		out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.custom_minimum_size.y = 48
		Icons.on_button(out, MARKS[screen], 28)
		out.add_theme_constant_override("h_separation", 10)
		buttons[screen] = out
	Moment.show_new(self)  # anything earned that was not seen, such as stars from older matches


func _lead(parent: Control, key: String, action: Callable) -> void:
	buttons[key] = Ui.button(parent, Strings.t("shell." + key), action, true)
	buttons[key].custom_minimum_size.y = 56
	buttons[key].add_theme_font_size_override("font_size", 17)
	Icons.on_button(buttons[key], MARKS[key], 24, true)


## The line under the main button, then room before the list.
func _under(parent: Control, text: String) -> void:
	Ui.gap(parent, 6)
	Ui.label(parent, text, &"Caption", true)
	Ui.gap(parent, 10)


func _row(parent: Control, key: String, action: Callable) -> void:
	buttons[key] = Ui.list_row(parent, Strings.t("shell." + key), action, MARKS[key], 46)
