## The parts the menus are built from, so they all look and behave alike. Styles come from the
## app theme (art/ui_theme.gd); nothing here draws an engine-default control.

const MARGIN := 16.0
const MAX_WIDTH := 460.0  ## on a tablet the menus stay a column


## Fills `screen` with a scrolling column and returns it. With a title there is a header with
## a Back button above it; `centred` puts a short column in the middle of the screen.
static func page(screen: Control, title := "", centred := false) -> VBoxContainer:
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.name = "Page"
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 12)
	screen.add_child(outer)
	var place := func():
		var side := maxf(MARGIN, (screen.size.x - MAX_WIDTH) * 0.5)
		outer.offset_left = side
		outer.offset_right = -side
		outer.offset_top = 12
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


## Back on the left, the title in the middle.
static func header(parent: Control, title: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var back := button(row, Strings.t("common.back"), func(): App.back())
	back.name = "Back"
	back.custom_minimum_size = Vector2(76, 48)
	var name_label := label(row, title, &"Title", true)
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var balance := Control.new()  # as wide as Back, so the title sits in the middle
	balance.custom_minimum_size.x = 76
	row.add_child(balance)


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


## The mark for a neighbour already beaten: a ring with a tick, told apart by shape.
static func tick(parent: Control) -> Control:
	return drawing(parent, Vector2(28, 28), func(on: Control):
		var at := on.size * 0.5
		on.draw_circle(at, 13.0, Palette.GREEN)
		on.draw_polyline(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-2, 5), at + Vector2(7, -5)]),
			Palette.CARD, 3.0, true))
