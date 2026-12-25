class_name UiTheme
## The one theme of the app: the families and sizes of Type, small square-cornered controls,
## hairlines, and a style for every control so no screen shows an engine-default one.
##
## Set `theme_type_variation` for the other looks: Title, Heading, Caption, Note (italic),
## Kicker (small capitals) on a Label; PrimaryButton or EntryButton (a row in a list) on a
## Button. PanelContainer and Panel are cards already.

const SERIF_BOLD := Type.SERIF_PATH  ## for code that loads the serif itself
const CORNER := 12                   ## one corner for every control and card
const SHADOW := Color(0.20, 0.12, 0.05, 0.10)  ## the soft shadow a card throws on the paper


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = Type.sans()
	theme.default_font_size = Type.BODY
	_labels(theme)
	_buttons(theme)
	_toggles(theme)
	_fields(theme)
	_panels(theme)
	_bars(theme)
	return theme


static func _labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_color("default_color", "RichTextLabel", Palette.INK)
	theme.set_font("normal_font", "RichTextLabel", Type.sans())
	theme.set_font("bold_font", "RichTextLabel", Type.sans_bold())
	for entry in [["Title", Type.serif(600), Type.TITLE, Palette.INK],
			["Heading", Type.serif(600), Type.HEADING, Palette.INK],
			["Caption", Type.sans(), Type.CAPTION, Palette.MUTED],
			["Note", Type.italic(), 16, Palette.MUTED],
			["Kicker", Type.label(), Type.LABEL, Palette.MUTED]]:
		theme.set_type_variation(entry[0], "Label")
		theme.set_font("font", entry[0], entry[1])
		theme.set_font_size("font_size", entry[0], entry[2])
		theme.set_color("font_color", entry[0], entry[3])
	for title in ["Title", "Heading"]:
		theme.set_constant("line_spacing", title, -2)


static func _buttons(theme: Theme) -> void:
	var normal := _box(Palette.CARD, CORNER, Palette.LINE.darkened(0.06), 1)
	normal.content_margin_left = 16  # room for a painted icon at the edge
	normal.content_margin_right = 16
	_lift(normal, 4, 2)
	var chosen := _box(Palette.SOIL, CORNER, Palette.INK, 1)
	var off := _box(Color(Palette.SOIL, 0.6), CORNER, Palette.LINE, 1)
	_button_boxes(theme, "Button", normal, chosen, off)
	_button_colors(theme, "Button", Palette.INK, Palette.MUTED)
	theme.set_font("font", "Button", Type.sans_bold())

	theme.set_type_variation("PrimaryButton", "Button")
	var main := enamel(Color8(62, 82, 150), Palette.NIGHT, Color8(24, 33, 70))
	var main_down := enamel(Palette.NIGHT, Color8(30, 41, 84), Color8(20, 27, 58), true)
	_button_boxes(theme, "PrimaryButton", main, main_down, off)
	_button_colors(theme, "PrimaryButton", Palette.CARD, Palette.MUTED)

	# A row of a list: no box, only the hairline under it.
	theme.set_type_variation("EntryButton", "Button")
	_button_boxes(theme, "EntryButton", _row(Color.TRANSPARENT), _row(Palette.SOIL), _row(Color.TRANSPARENT))

	theme.set_icon("arrow", "OptionButton", _icon(16, '<path d="M3 6 L8 11 L13 6" fill="none" stroke="#1F3029" stroke-width="2" stroke-linecap="round"/>'))


static func _row(fill: Color) -> StyleBoxFlat:
	var box := _box(fill, 0)
	box.border_color = Palette.LINE
	box.border_width_bottom = 1
	return box


static func _button_boxes(theme: Theme, type: String, normal: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, normal)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())


static func _button_colors(theme: Theme, type: String, color: Color, disabled: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, color)
	theme.set_color("font_disabled_color", type, disabled)


static func _toggles(theme: Theme) -> void:
	var plain := StyleBoxEmpty.new()
	plain.set_content_margin_all(8)
	for type in ["CheckBox", "CheckButton"]:
		_button_boxes(theme, type, plain, plain, plain)
		_button_colors(theme, type, Palette.INK, Palette.MUTED)

	# The switches and radios are pieces of the game: a track of soil or leaf, a pot for a knob.
	var sheen := '<defs><linearGradient id="t" gradientUnits="userSpaceOnUse" x1="0" y1="12" x2="0" y2="36">' \
		+ '<stop offset="0" stop-color="#245A3D"/><stop offset="1" stop-color="#3E8A5E"/></linearGradient></defs>'
	var on := _painted(48, sheen + '<rect x="2" y="12" width="44" height="24" rx="12" fill="url(#t)" stroke="#59331A" stroke-width="1.6"/>' \
		+ _pot_at(1, 33.5, 24.0, 11.0))
	var off := _painted(48, '<rect x="2" y="12" width="44" height="24" rx="12" fill="#E5D7B6" stroke="#8B7A55" stroke-width="1.6"/>' \
		+ _pot_at(1, 14.5, 24.0, 10.0))
	for suffix in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
		theme.set_icon("checked" + suffix, "CheckButton", on)
		theme.set_icon("unchecked" + suffix, "CheckButton", off)

	var box_on := _painted(24, '<rect x="2" y="2" width="20" height="20" rx="5" fill="#2C6B49" stroke="#59331A" stroke-width="1.4"/><path d="M7 12 L11 16 L18 8" fill="none" stroke="#FAF5E8" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>')
	var box_off := _painted(24, '<rect x="3" y="3" width="18" height="18" rx="4" fill="#FAF5E8" stroke="#8B7A55" stroke-width="1.6"/>')
	var radio_on := _painted(26, _pot_at(0, 13.0, 13.0, 12.0) + '<circle cx="13" cy="13" r="4.4" fill="#FAF5E8"/>')
	var radio_off := _painted(26, _pot_at(1, 13.0, 13.0, 11.0))
	for suffix in ["", "_disabled"]:
		theme.set_icon("checked" + suffix, "CheckBox", box_on)
		theme.set_icon("unchecked" + suffix, "CheckBox", box_off)
		theme.set_icon("radio_checked" + suffix, "CheckBox", radio_on)
		theme.set_icon("radio_unchecked" + suffix, "CheckBox", radio_off)


## A pot of the game drawn inside another drawing.
static func _pot_at(player: int, x: float, y: float, radius: float) -> String:
	var svg: String = ArtShapes.SVG["pot_%d" % player]
	var body := svg.substr(svg.find(">") + 1).trim_suffix("</svg>")
	var scale := radius / 47.0
	return '<g transform="translate(%f %f) scale(%f)">%s</g>' % [x - 50.0 * scale, y - 50.0 * scale, scale, body]


## A drawing `size` units square, made sharp enough for a phone.
static func _painted(size: int, body: String) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>'
		% [size, size, size, size, body], 3.0)
	var texture := ImageTexture.create_from_image(image)
	texture.set_size_override(Vector2i(size, size))
	return texture


static func _fields(theme: Theme) -> void:
	for type in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", type, _box(Palette.CARD, CORNER, Palette.RULE, 1))
		theme.set_stylebox("read_only", type, _box(Palette.SOIL, CORNER, Palette.LINE, 1))
		var focus := _box(Color.TRANSPARENT, CORNER, Palette.NIGHT, 2)
		focus.draw_center = false
		theme.set_stylebox("focus", type, focus)
		theme.set_color("font_color", type, Palette.INK)
		theme.set_color("font_placeholder_color", type, Palette.MUTED)
		theme.set_color("font_uneditable_color", type, Palette.MUTED)
		theme.set_color("font_readonly_color", type, Palette.MUTED)
		theme.set_color("caret_color", type, Palette.INK)
		theme.set_color("selection_color", type, Color(Palette.SUN, 0.45))


static func _panels(theme: Theme) -> void:
	var card := _box(Palette.CARD, CORNER, Palette.LINE, 1)
	card.set_content_margin_all(16)
	_lift(card, 10, 3)
	for type in ["Panel", "PanelContainer", "PopupPanel", "PopupMenu", "TooltipPanel"]:
		theme.set_stylebox("panel", type, card)
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_color("font_color", "TooltipLabel", Palette.INK)
	theme.set_stylebox("hover", "PopupMenu", _box(Palette.SOIL, 8))
	theme.set_color("font_color", "PopupMenu", Palette.INK)
	theme.set_color("font_hover_color", "PopupMenu", Palette.INK)

	# Dialogs: a card with its title on top.
	var frame := _box(Palette.CARD, CORNER, Palette.INK, 1)
	frame.expand_margin_top = 36
	theme.set_stylebox("embedded_border", "Window", frame)
	theme.set_stylebox("embedded_unfocused_border", "Window", frame)
	theme.set_constant("title_height", "Window", 36)
	theme.set_color("title_color", "Window", Palette.INK)
	theme.set_font("title_font", "Window", Type.serif(600))
	theme.set_font_size("title_font_size", "Window", 20)
	var close := Icons.sized("close", 16)
	theme.set_icon("close", "Window", close)
	theme.set_icon("close_pressed", "Window", close)
	theme.set_stylebox("panel", "AcceptDialog", _box(Palette.CARD, CORNER))

	var rule := StyleBoxLine.new()
	rule.color = Palette.LINE
	rule.thickness = 1
	theme.set_stylebox("separator", "HSeparator", rule)
	var upright: StyleBoxLine = rule.duplicate()
	upright.vertical = true
	theme.set_stylebox("separator", "VSeparator", upright)


static func _bars(theme: Theme) -> void:
	var track := _box(Palette.SOIL, 6)
	track.set_content_margin_all(5)
	var filled := _box(Palette.NIGHT, 6)
	filled.set_content_margin_all(5)
	var knob := _icon(28, '<circle cx="14" cy="14" r="12" fill="#FAF5E8" stroke="#263468" stroke-width="3"/>')
	for type in ["HSlider", "VSlider"]:
		theme.set_stylebox("slider", type, track)
		theme.set_stylebox("grabber_area", type, filled)
		theme.set_stylebox("grabber_area_highlight", type, filled)
		for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
			theme.set_icon(icon, type, knob)

	theme.set_stylebox("background", "ProgressBar", track)
	theme.set_stylebox("fill", "ProgressBar", filled)
	theme.set_color("font_color", "ProgressBar", Palette.INK)

	for type in ["HScrollBar", "VScrollBar"]:
		var rail := StyleBoxEmpty.new()
		rail.set_content_margin_all(2)
		var thumb := _box(Palette.LINE, 3)
		thumb.set_content_margin_all(3)
		theme.set_stylebox("scroll", type, rail)
		theme.set_stylebox("scroll_focus", type, rail)
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, thumb)

	for type in ["TabBar", "TabContainer"]:
		theme.set_stylebox("tab_selected", type, _box(Palette.CARD, CORNER, Palette.INK, 1))
		theme.set_stylebox("tab_unselected", type, _box(Palette.SOIL, CORNER))
		theme.set_stylebox("tab_hovered", type, _box(Palette.SOIL, CORNER))
		theme.set_stylebox("tab_disabled", type, _box(Palette.SOIL, CORNER))
		theme.set_stylebox("tab_focus", type, StyleBoxEmpty.new())
		theme.set_color("font_selected_color", type, Palette.INK)
		theme.set_color("font_unselected_color", type, Palette.MUTED)
		theme.set_color("font_hovered_color", type, Palette.INK)
	theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())


## A soft shadow under a box, as if it lay on the paper.
static func _lift(box: StyleBoxFlat, spread: int, drop: int) -> void:
	box.shadow_color = SHADOW
	box.shadow_size = spread
	box.shadow_offset = Vector2(0, drop)
	box.anti_aliasing = true


## Glazed enamel for the one main button of a screen: lighter at the top where the light falls,
## a thin bright edge along the top, and a soft shadow under it. `down` is the pressed look.
static func enamel(top: Color, bottom: Color, edge: Color, down := false) -> StyleBoxTexture:
	var u := 48  # drawing units; the box is 48 square with room for the shadow
	var inset := 5.0
	var drop := 1.0 if down else 3.0
	var body := ""
	for i in 4:  # the shadow: rounded boxes laid one over another, softer outward
		var g := 4.0 - i
		body += '<rect x="%f" y="%f" width="%f" height="%f" rx="%f" fill="#2A1A0C" opacity="%f"/>' % [
			inset - g, inset - g + drop, u - 2 * inset + 2 * g, u - 2 * inset + 2 * g, CORNER + g, 0.035 + 0.02 * i]
	body += '<defs><linearGradient id="e" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#%s"/>' % top.to_html(false)
	body += '<stop offset="1" stop-color="#%s"/></linearGradient></defs>' % bottom.to_html(false)
	var w := u - 2 * inset
	body += '<rect x="%f" y="%f" width="%f" height="%f" rx="%d" fill="url(#e)" stroke="#%s" stroke-width="1"/>' % [
		inset, inset, w, w, CORNER, edge.to_html(false)]
	if not down:  # light caught along the top edge
		body += '<path d="M%f %f L%f %f" stroke="#FFFFFF" stroke-opacity="0.32" stroke-width="1.2" stroke-linecap="round"/>' % [
			inset + CORNER * 0.8, inset + 1.4, u - inset - CORNER * 0.8, inset + 1.4]
	var box := StyleBoxTexture.new()
	box.texture = _painted(u, body)
	var corner := inset + CORNER + 2.0
	box.texture_margin_left = corner
	box.texture_margin_right = corner
	box.texture_margin_top = corner
	box.texture_margin_bottom = corner
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_expand_margin(side, inset)
		box.set_content_margin(side, 16.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 10.0)
	return box


static func _box(fill: Color, radius: int, edge: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(10)
	if width > 0:
		box.border_color = edge
		box.set_border_width_all(width)
	return box


## A small drawing for a control, `size` units square.
static func _icon(size: int, body: String) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string(
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [size, size, size, size, body])
	return ImageTexture.create_from_image(image)
