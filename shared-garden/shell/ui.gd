## The parts the menus are built from, so they all look and behave alike. Styles come from the
## app theme (art/ui_theme.gd); nothing here draws an engine-default control.

const MARGIN := 20.0
const MAX_WIDTH := 460.0  ## on a tablet the menus stay a column


## Fills `screen` with a scrolling column and returns it. With a title there is a header with
## a Back button above it; `centred` puts a short column in the middle of the screen.
static func page(screen: Control, title := "", centred := false) -> VBoxContainer:
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.name = "Page"
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 14)
	screen.add_child(outer)
	var place := func():
		var side := maxf(MARGIN, (screen.size.x - MAX_WIDTH) * 0.5)
		outer.offset_left = side
		outer.offset_right = -side
		outer.offset_top = 8
		outer.offset_bottom = -12
	screen.resized.connect(place)
	place.call()
	if not title.is_empty():
		header(outer, title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	if centred:
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(column)
	return column


## A page's head: Back on the left, the title in the middle, a double rule under both.
static func header(parent: Control, title: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	var back := button(row, Strings.t("common.back"), func(): App.back())
	back.name = "Back"
	back.custom_minimum_size = Vector2(80, 48)
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	quiet(back)
	back.icon = chevron(true)
	back.add_theme_constant_override("h_separation", 6)
	var name_label := label(row, title, &"Title", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var balance := Control.new()  # as wide as Back, so the title sits in the middle
	balance.custom_minimum_size.x = 80
	row.add_child(balance)
	rule(box, true)


static func label(parent: Control, text: String, variation := &"", centred := false) -> Label:
	var out := Label.new()
	out.text = text
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.theme_type_variation = variation
	if centred:
		out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(out)
	return out


## Every button answers with a soft tap. A drag that starts on it still scrolls the page.
static func button(parent: Control, text: String, action: Callable, main := false) -> Button:
	var out := Button.new()
	out.text = text
	out.custom_minimum_size = Vector2(88, 52)
	out.mouse_filter = Control.MOUSE_FILTER_PASS
	if main:
		out.theme_type_variation = &"PrimaryButton"
	out.pressed.connect(func():
		Feedback.play(&"tap")
		action.call())
	parent.add_child(out)
	return out


## Takes the box off a button that should read as a word on the page.
static func quiet(out: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		out.add_theme_stylebox_override(state, StyleBoxEmpty.new())


## A row of a list: a painted icon if named, serif words, a leaf pointing on, a hairline under.
static func entry(parent: Control, text: String, action: Callable, icon := "") -> Button:
	var out := button(parent, text, action)
	out.theme_type_variation = &"EntryButton"
	out.alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.add_theme_font_override("font", Type.serif(600))
	out.add_theme_font_size_override("font_size", 21)
	if not icon.is_empty():
		Icons.on_button(out, icon, 34)
		out.add_theme_constant_override("h_separation", 14)
	var mark := chevron(false)
	drawing(out, Vector2(16, 16), func(on: Control):
		on.draw_texture_rect(mark, Rect2(Vector2.ZERO, on.size), false))
	var arrow: Control = out.get_child(0)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	arrow.offset_left = -28
	arrow.offset_right = -10
	arrow.offset_top = -9
	arrow.offset_bottom = 9
	return out


## The way back (a painted arrow) or the way on (a leaf).
static func chevron(left: bool) -> Texture2D:
	return Icons.sized("back" if left else "chevron", 18)


## The name of a part of a page in small capitals, with a hairline under it.
static func section(parent: Control, text: String) -> Label:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	var out := label(box, text.to_upper(), &"Kicker")
	rule(box)
	return out


## A hairline, or the double rule of a printed page.
static func rule(parent: Control, double := false) -> Control:
	var out := drawing(parent, Vector2(0, 4.0 if double else 1.0), func(on: Control):
		on.draw_rect(Rect2(0, 0, on.size.x, 1), Palette.RULE if double else Palette.LINE)
		if double:
			on.draw_rect(Rect2(0, 3, on.size.x, 1), Palette.LINE))
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.resized.connect(out.queue_redraw)
	return out


## A card with its own column inside.
static func card(parent: Control, separation := 8) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	panel.add_child(box)
	return box


static func gap(parent: Control, height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(space)


## A small drawing: `paint` is called with the control to draw on.
static func drawing(parent: Control, size: Vector2, paint: Callable) -> Control:
	var out := Control.new()
	out.custom_minimum_size = size
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.draw.connect(func(): paint.call(out))
	parent.add_child(out)
	return out


## The mark for a neighbour already beaten: a rosette, told apart by shape.
static func tick(parent: Control) -> Control:
	return drawing(parent, Vector2(30, 30), func(on: Control):
		Icons.draw(on, "ribbon", on.size * 0.5, 16.0))


## Not beaten yet: an empty seed.
static func blank(parent: Control) -> Control:
	return drawing(parent, Vector2(30, 30), func(on: Control):
		Icons.draw(on, "seed", on.size * 0.5, 15.0))
