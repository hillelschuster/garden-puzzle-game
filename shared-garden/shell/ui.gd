## The parts the menus are built from, so they all look and behave alike. Styles come from the
## app theme (art/ui_theme.gd); nothing here draws an engine-default control.

const MARGIN := 20.0
const MAX_WIDTH := 460.0  ## on a tablet the menus stay a column
const INSET := 8.0        ## room inside the scrolling list, so a card's soft shadow is not cut off
const RADIUS := 14.0      ## the corner of a painted card
const GOLD_EDGE := Color8(205, 164, 86)   ## a gilded hairline: the edge of something good
const GOLD_PALE := Color8(255, 239, 190)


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
		var side := maxf(MARGIN, (screen.size.x - MAX_WIDTH) * 0.5) - INSET
		outer.offset_left = side
		outer.offset_right = -side
		outer.offset_top = 8
		outer.offset_bottom = -12
	screen.resized.connect(place)
	place.call()
	if not title.is_empty():
		var head := MarginContainer.new()
		for side in ["left", "right"]:
			head.add_theme_constant_override("margin_" + side, int(INSET))
		outer.add_child(head)
		header(head, title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_PASS
	for side in ["left", "right", "top"]:
		room.add_theme_constant_override("margin_" + side, int(INSET) if side != "top" else 4)
	room.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(room)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	if centred:
		room.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
	room.add_child(column)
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
	drawing(out, Vector2(18, 18), func(on: Control):
		Icons.draw(on, "chevron", on.size * 0.5, 9.0))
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


# --- Painted cards and rows -------------------------------------------------------------------
# A card lying on the paper in afternoon light: a soft warm shadow, lighter at the upper left
# where the light falls, a fine bright edge along the top. Lists sit on one card, row under row.


## Draws a painted card into `rect` (from a draw callback). `edge` colours its hairline (Ui.GOLD_EDGE
## for something good), `pressed` lowers it into the paper.
static func draw_card(ci: CanvasItem, rect: Rect2, edge: Color = Palette.LINE, pressed := false,
		radius: float = RADIUS) -> void:
	paint_card(ci.get_canvas_item(), rect, edge, pressed, radius)


## The same, onto a canvas item by its id.
static func paint_card(item: RID, rect: Rect2, edge: Color = Palette.LINE, pressed := false,
		radius: float = RADIUS) -> void:
	Card.paint(item, rect, edge, pressed, radius)


## A painted card as a style, for a button or a panel.
class Card extends StyleBox:
	const LIGHT := Color(1.0, 0.995, 0.97)    ## where the afternoon light falls on it
	const WARM := Color8(244, 234, 211)       ## away from the light

	static var _shadow_box: StyleBoxFlat
	static var _pressed_box: StyleBoxFlat

	var edge := Palette.LINE
	var pressed := false
	var radius := 14.0

	func _init(p_edge: Color = Palette.LINE, p_pressed := false, padding := 16.0) -> void:
		edge = p_edge
		pressed = p_pressed
		set_content_margin_all(padding)

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		paint(to_canvas_item, rect, edge, pressed, radius)

	static func paint(item: RID, rect: Rect2, p_edge: Color, p_pressed: bool, p_radius: float) -> void:
		if _shadow_box == null:
			_shadow_box = StyleBoxFlat.new()
			_shadow_box.bg_color = Palette.CARD
			_shadow_box.shadow_color = Color(0.20, 0.12, 0.05, 0.11)
			_shadow_box.shadow_size = 12
			_shadow_box.shadow_offset = Vector2(0, 4)
			_shadow_box.anti_aliasing = true
			_pressed_box = _shadow_box.duplicate()
			_pressed_box.shadow_size = 4
			_pressed_box.shadow_offset = Vector2(0, 1)
		var box: StyleBoxFlat = _pressed_box if p_pressed else _shadow_box
		box.set_corner_radius_all(int(p_radius))
		box.draw(item, rect)
		var inner := rect.grow(-0.5)
		var light: Color = WARM.darkened(0.02) if p_pressed else LIGHT
		var away: Color = WARM.darkened(0.07) if p_pressed else WARM
		var points := outline(inner, p_radius - 0.5)
		var colors := PackedColorArray()
		for point in points:
			var along := (point - inner.position) / inner.size
			colors.append(light.lerp(away, clampf(along.x * 0.35 + along.y * 0.65, 0.0, 1.0)))
		RenderingServer.canvas_item_add_polygon(item, points, colors)
		points.append(points[0])
		RenderingServer.canvas_item_add_polyline(item, points, PackedColorArray([p_edge]), 1.0, true)
		if not p_pressed:  # light caught along the top edge
			RenderingServer.canvas_item_add_polyline(item, PackedVector2Array([
				Vector2(rect.position.x + p_radius, rect.position.y + 1.5),
				Vector2(rect.end.x - p_radius, rect.position.y + 1.5)]),
				PackedColorArray([Color(1, 1, 1, 0.9)]), 1.0, true)

	## The outline of a rounded box, clockwise from the upper-left corner.
	static func outline(rect: Rect2, p_radius: float, steps := 6) -> PackedVector2Array:
		var r := minf(p_radius, minf(rect.size.x, rect.size.y) * 0.5)
		var points := PackedVector2Array()
		var corners := [[rect.position + Vector2(r, r), PI], [Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5],
			[rect.end - Vector2(r, r), 0.0], [Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5]]
		for corner in corners:
			for i in steps + 1:
				points.append(corner[0] + Vector2.from_angle(float(corner[1]) + PI * 0.5 * i / steps) * r)
		return points


## Gives a button the painted card's look, lowered into the paper while pressed.
static func card_button(out: Button, edge: Color = Palette.LINE, padding := 14.0) -> Button:
	var up := Card.new(edge, false, padding)
	var down := Card.new(edge, true, padding)
	for state in ["normal", "hover", "disabled"]:
		out.add_theme_stylebox_override(state, up)
	for state in ["pressed", "hover_pressed"]:
		out.add_theme_stylebox_override(state, down)
	out.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return out


## The outline of a rounded box, clockwise from the upper-left corner.
static func rounded(rect: Rect2, radius: float, steps := 6) -> PackedVector2Array:
	return Card.outline(rect, radius, steps)


## A painted card holding its own column, `padding` from its edge.
static func painted_card(parent: Control, separation := 8, padding := 16, edge: Color = Palette.LINE,
		vertical := -1) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var room := Card.new(edge, false, padding)
	if vertical >= 0:
		room.content_margin_top = vertical
		room.content_margin_bottom = vertical
	panel.add_theme_stylebox_override("panel", room)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	panel.add_child(box)
	return box


## One card for a list of rows (Ui.list_row), with a hairline between rows.
static func list_card(parent: Control) -> VBoxContainer:
	return painted_card(parent, 0, 0, Palette.LINE, 3)


## A row of a list card: a painted icon if named, serif words, a leaf pointing on. Every row but
## the first has a hairline above it, starting under the words.
static func list_row(list: Control, text: String, action: Callable, icon := "", height := 50.0) -> Button:
	var out := button(list, text, action)
	out.alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.custom_minimum_size.y = height
	out.add_theme_font_override("font", Type.serif(600))
	out.add_theme_font_size_override("font_size", 19)
	var plain := StyleBoxEmpty.new()
	plain.content_margin_left = 14
	plain.content_margin_right = 40
	var down := StyleBoxFlat.new()
	down.bg_color = Color(Palette.SOIL, 0.55)
	down.set_corner_radius_all(10)
	down.content_margin_left = 14
	down.content_margin_right = 40
	down.expand_margin_left = -4
	down.expand_margin_right = -4
	for state in ["normal", "hover", "disabled", "focus"]:
		out.add_theme_stylebox_override(state, plain)
	for state in ["pressed", "hover_pressed"]:
		out.add_theme_stylebox_override(state, down)
	if not icon.is_empty():
		Icons.on_button(out, icon, 30)
		out.add_theme_constant_override("h_separation", 14)
	var words_at := 58.0 if not icon.is_empty() else 14.0
	out.draw.connect(func():
		if out.get_index() > 0:
			out.draw_line(Vector2(words_at, 0.5), Vector2(out.size.x - 14, 0.5), Color(Palette.LINE, 0.9), 1.0)
		Icons.draw(out, "chevron", Vector2(out.size.x - 22, out.size.y * 0.5), 8.5))
	return out


## Small capitals over a hairline that fades at both ends, for the parts of a page on cards.
static func soft_rule(parent: Control) -> Control:
	var out := drawing(parent, Vector2(0, 1), func(on: Control):
		var clear := Color(Palette.RULE, 0.0)
		var ink := Color(Palette.RULE, 0.7)
		on.draw_polyline_colors(PackedVector2Array([Vector2(0, 0.5), Vector2(on.size.x * 0.5, 0.5), Vector2(on.size.x, 0.5)]),
			PackedColorArray([clear, ink, clear]), 1.0, true))
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.resized.connect(out.queue_redraw)
	return out


## A neighbour's portrait: their plant in a glazed light pot, sitting on a round of worked soil
## inside a gilded ring, lit from the upper left. `lit` adds a little warm light for a neighbour
## fully beaten.
static func medallion(ci: CanvasItem, center: Vector2, radius: float, plant: int, lit := false) -> void:
	if lit:
		BedArt.draw_glow(ci, center, radius * 1.75, Color(1.0, 0.84, 0.40, 0.75))
	BedArt.draw_contact_shadow(ci, center + Vector2(0, radius * 0.06), radius * 0.92, 0.55)
	ci.draw_circle(center, radius, GOLD_EDGE, true, -1.0, true)
	ci.draw_arc(center, radius - 0.8, PI * 0.95, PI * 1.6, 24, Color(GOLD_PALE, 0.95), 1.4, true)
	ci.draw_arc(center, radius - 0.8, PI * 0.05, PI * 0.6, 24, Color(0.45, 0.30, 0.10, 0.45), 1.2, true)
	var soil := radius - 3.0
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		points.append(center + way * soil)
		uvs.append(Vector2(0.5, 0.5) + way * 0.30)
	var pixels := 128
	if ci.is_inside_tree():
		pixels = ceili(soil * 2.0 * ci.get_screen_transform().get_scale().abs().x * 1.4)
	ci.draw_colored_polygon(points, Color.WHITE, uvs, BedArt.texture("soil_1", pixels))
	# The soil sits a little below the ring: in shadow at the upper left.
	ci.draw_arc(center, soil - 1.5, PI * 0.9, PI * 1.75, 32, Color(0.13, 0.08, 0.04, 0.35), 3.0, true)
	var pot := radius * 0.72
	BedArt.draw_contact_shadow(ci, center, pot, 0.8)
	PlantArt.draw_pot(ci, center, pot, 1)
	PlantArt.draw_plant(ci, plant, center, pot * 0.72, 1)
	if lit:  # a glint on the gilded ring
		Shine.spark(ci, center + Vector2.from_angle(PI * 1.25) * (radius - 1.0), radius * 0.55, Color(1, 1, 1, 0.95))
