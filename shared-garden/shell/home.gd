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

const CORNER := Vector2(58, 54)  ## a corner button: a painted disc with its word under it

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
	title.custom_minimum_size.y = 58
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	Ui.label(head, Strings.t("shell.tagline"), &"Note", true)
	# Stats and settings wait quietly in the top corners, beside the title.
	for screen in ["almanac", "settings"]:
		var out := _corner(title, screen)
		if screen == "settings":
			out.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			out.offset_left = -CORNER.x
			out.offset_right = 4
		else:
			out.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			out.offset_left = -4
			out.offset_right = CORNER.x - 4
		out.offset_top = -4
		out.offset_bottom = CORNER.y - 4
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
	Moment.show_new(self)  # anything earned that was not seen, such as stars from older matches


## A small button in a corner of the title: the painted icon on a cream disc, its word under it.
func _corner(parent: Control, screen: String) -> Button:
	var out := Ui.button(parent, Strings.t("shell." + screen), App.goto.bind(screen))
	out.custom_minimum_size = CORNER
	out.icon = Icons.sized(MARKS[screen], 24)
	out.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	out.add_theme_constant_override("h_separation", 0)
	out.add_theme_font_override("font", Type.sans_bold())
	out.add_theme_font_size_override("font_size", 11)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		out.add_theme_color_override(state, Palette.MUTED)
	var up := Disc.new()
	var down := Disc.new()
	down.pressed = true
	for state in ["normal", "hover", "disabled"]:
		out.add_theme_stylebox_override(state, up)
	for state in ["pressed", "hover_pressed"]:
		out.add_theme_stylebox_override(state, down)
	out.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	buttons[screen] = out
	return out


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
	buttons[key] = Ui.list_row(parent, Strings.t("shell." + key), action, MARKS[key], 44)


## The cream disc behind a corner button's icon, lying on the paper with a soft shadow.
class Disc extends StyleBox:
	const RADIUS := 17.0
	var pressed := false

	func _init() -> void:
		content_margin_top = 8
		content_margin_bottom = 2
		content_margin_left = 0
		content_margin_right = 0

	func _draw(item: RID, rect: Rect2) -> void:
		var centre := Vector2(rect.get_center().x, rect.position.y + 19)
		var drop := 1.0 if pressed else 3.0
		for i in 4:
			RenderingServer.canvas_item_add_circle(item, centre + Vector2(0, drop), RADIUS + 4.0 - i,
				Color(0.20, 0.12, 0.05, 0.025 + 0.012 * i), true)
		RenderingServer.canvas_item_add_circle(item, centre, RADIUS + 0.5, Palette.LINE, true)
		RenderingServer.canvas_item_add_circle(item, centre, RADIUS - 0.5,
			Color8(238, 228, 204) if pressed else Palette.CARD, true)
		if not pressed:  # light on the upper left of the disc
			var arc := PackedVector2Array()
			for i in 13:
				arc.append(centre + Vector2.from_angle(PI * 1.05 + PI * 0.5 * i / 12.0) * (RADIUS - 1.6))
			RenderingServer.canvas_item_add_polyline(item, arc, PackedColorArray([Color(1, 1, 1, 0.95)]), 1.2, true)
