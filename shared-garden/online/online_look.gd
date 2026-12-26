extends RefCounted
## The small painted parts of the online screens: a round medallion holding a painted icon or a
## pot, and the quieter buttons that sit beside a card's one main action. Everything else comes
## from shell/ui.gd and the app theme, so these screens look like the rest of the game.

const RING := Color8(201, 166, 92)          ## a thin gilt ring round a medallion
const DANGER := Color8(170, 70, 40)         ## words of a step that cannot be taken back


## A painted medallion `side` units across: a cream disc lit from the upper left, a thin gilt
## ring and a soft shadow, holding the painted icon `icon`. `glow` lays warm light behind it,
## for something waiting for this gardener.
static func medallion(parent: Control, icon: String, side := 44.0, glow := false) -> Control:
	var out := Control.new()
	out.custom_minimum_size = Vector2(side, side)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.draw.connect(func(): draw_medallion(out, out.size * 0.5, side * 0.5, icon, glow))
	parent.add_child(out)
	return out


## The same, drawn from a _draw(). Icons named "pot_0" and "pot_1" are the game's own pots.
static func draw_medallion(ci: CanvasItem, center: Vector2, radius: float, icon: String, glow := false) -> void:
	if glow:
		BedArt.draw_glow(ci, center, radius * 1.9, Color(1.0, 0.82, 0.38, 0.55))
	if icon.begins_with("pot_"):
		BedArt.draw_contact_shadow(ci, center, radius * 0.86, 0.8)
		PlantArt.draw_pot(ci, center, radius * 0.86, int(icon.right(1)))
		if glow:
			ci.draw_arc(center, radius * 0.98, 0.0, TAU, 48, Color(Shine.GOLD, 0.9), 1.6, true)
		return
	BedArt.draw_contact_shadow(ci, center, radius * 0.92, 0.55)
	ci.draw_circle(center, radius - 1.0, Palette.CARD, true, -1.0, true)
	# Light from the upper left, a little shade to the lower right.
	ci.draw_circle(center + Vector2(radius, radius) * 0.10, radius * 0.86, Color(Palette.SOIL, 0.55), true, -1.0, true)
	ci.draw_circle(center - Vector2(radius, radius) * 0.08, radius * 0.84, Palette.CARD, true, -1.0, true)
	ci.draw_arc(center, radius - 1.2, 0.0, TAU, 48, RING, 1.4, true)
	ci.draw_arc(center, radius - 3.6, PI * 1.05, PI * 1.55, 16, Color(1, 1, 1, 0.75), 1.2, true)
	Icons.draw(ci, icon, center, radius * 0.62)


## A row of a card: the medallion, then words that take the room left.
static func headed(parent: Control, icon: String, glow := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	medallion(row, icon, 44.0, glow)
	return row


## A label left to right beside a medallion, in the serif of names.
static func name_label(parent: Control, text: String, size := 19) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = &"Heading"
	label.add_theme_font_size_override("font_size", size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


## A button that steps back beside the main one: its words only, muted, with a hairline under
## them when pressed. `danger` for a step that cannot be undone.
static func quiet(button: Button, danger := false) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(Palette.SOIL, 0.55) if state.contains("pressed") else Color.TRANSPARENT
		box.set_corner_radius_all(UiTheme.CORNER)
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.anti_aliasing = true
		button.add_theme_stylebox_override(state, box)
	var ink := DANGER if danger else Palette.MUTED
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_font_size_override("font_size", 14)
	button.custom_minimum_size = Vector2(0, 44)


## A smaller cream button for a card's action row.
static func compact(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 15)
	button.custom_minimum_size = Vector2(0, 46)


## A thin rule inside a card, between its parts.
static func hairline(parent: Control) -> void:
	var out := Control.new()
	out.custom_minimum_size = Vector2(0, 1)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.draw.connect(func(): out.draw_rect(Rect2(0, 0, out.size.x, 1), Color(Palette.LINE, 0.8)))
	parent.add_child(out)


## The friendly empty page: a large medallion and a quiet sentence, in a card.
static func empty_card(parent: Control, icon: String, text: String) -> VBoxContainer:
	var card := VBoxContainer.new()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	card.add_theme_constant_override("separation", 12)
	panel.add_child(card)
	var art := medallion(card, icon, 76.0, true)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var words := Label.new()
	words.text = text
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.theme_type_variation = &"Note"
	card.add_child(words)
	return card


## Keeps a wide button's painted icon beside its words, the two centred together (a button
## otherwise pins its icon to the left edge, far from the words). Call again when the words
## change.
static func center_icon(button: Button) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not button.has_meta(&"centred"):
		button.set_meta(&"centred", true)
		button.resized.connect(_fit_icon.bind(button))
	_fit_icon.call_deferred(button)


static func _fit_icon(button: Button) -> void:
	if not is_instance_valid(button) or button.size.x <= 0.0:
		return
	var font := button.get_theme_font("font")
	var font_size := button.get_theme_font_size("font_size")
	var group := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if button.icon != null:
		group += button.icon.get_width() + button.get_theme_constant("h_separation")
	var side := floorf(maxf(12.0, (button.size.x - group) * 0.5))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state)
		if box == null or is_equal_approx(box.content_margin_left, side):
			continue
		box = box.duplicate()
		box.content_margin_left = side
		button.add_theme_stylebox_override(state, box)
