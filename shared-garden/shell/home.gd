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
	var title := Ui.label(column, Strings.t("shell.title"), &"Title", true)
	title.add_theme_font_size_override("font_size", Type.DISPLAY)
	Ui.label(column, Strings.t("shell.tagline"), &"Note", true)
	Ui.gap(column, 14)
	var plate := Plate.new()
	column.add_child(plate)
	if not _shone:
		_shone = true
		Shine.sweep(plate, 0.5)
	Ui.gap(column, 18)

	var kept := Save.unfinished_match()
	var fresh: bool = kept == null and Save.finished_matches().is_empty() \
		and not Save.get_value("lessons", "finished", false)
	if fresh:
		_lead(column, "lessons", func(): App.goto("lessons"))
		Ui.gap(column, 6)
		Ui.label(column, Strings.t("shell.new_here"), &"Caption", true)
	if kept != null:
		_lead(column, "continue_match", func(): App.goto("match", {"record": kept}))
		Ui.gap(column, 6)
		Ui.label(column, BoardText.kept_line(kept), &"Caption", true)
	if kept == null and not fresh:
		_lead(column, "play_neighbour", func(): App.goto("new_match"))
	else:
		_row(column, "play_neighbour", func(): App.goto("new_match"))
	_row(column, "play_same_phone",
		func(): App.goto("match", {"seats": [{"type": "human"}, {"type": "human"}]}))
	_row(column, "friends", func(): App.goto("friends"))
	column.add_child(OnlineBadge.new())
	_row(column, "daily", func(): App.goto("daily"))
	if not fresh:
		_row(column, "lessons", func(): App.goto("lessons"))
	Ui.gap(column, 12)
	Rewards.sync()
	var stars := StarBar.new()
	stars.pressed.connect(func():
		Feedback.play(&"tap")
		App.goto("collection"))
	column.add_child(stars)
	buttons["collection"] = stars
	Ui.gap(column, 8)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for screen in ["almanac", "settings"]:
		var out := Ui.button(row, Strings.t("shell." + screen), App.goto.bind(screen))
		out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.custom_minimum_size.y = 48
		Icons.on_button(out, MARKS[screen], 30)
		buttons[screen] = out
	Moment.show_new(self)  # anything earned that was not seen, such as stars from older matches


func _lead(parent: Control, key: String, action: Callable) -> void:
	buttons[key] = Ui.button(parent, Strings.t("shell." + key), action, true)
	Icons.on_button(buttons[key], MARKS[key], 24, true)


func _row(parent: Control, key: String, action: Callable) -> void:
	buttons[key] = Ui.entry(parent, Strings.t("shell." + key), action, MARKS[key])
