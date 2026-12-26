class_name SeedCard
extends Button
## One kind of seed in the tray, like a painted seed packet: the plant, its name and how many
## are left. The chosen packet is lifted a little, with a warm gold rim and light under it; a
## used-up one lies faded into the paper.

const LIFT := 3.0
const INK_CHIP := Color8(38, 52, 104)

var plant := Garden.SUNFLOWER
var count := 0
var selected := false

static var _boxes: Dictionary = {}


func _init(p_plant: int = Garden.SUNFLOWER) -> void:
	plant = p_plant
	custom_minimum_size = Vector2(54, 84)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, none)


func set_seed(p_count: int, p_selected: bool) -> void:
	count = p_count
	selected = p_selected
	disabled = count == 0
	queue_redraw()


func _draw() -> void:
	var empty := count == 0
	var lift := LIFT if selected else 0.0
	var card := Rect2(1.0, 3.0 - lift, size.x - 2.0, size.y - 5.0)
	if selected:
		draw_style_box(_box("glow"), card)  # warm light under the chosen packet
	draw_style_box(_box("empty" if empty else ("chosen" if selected else "plain")), card)
	if not empty:
		BoardUi.draw_light(self, card, 1.0 if selected else 0.7)
	var fade := 0.38 if empty else 1.0
	var middle := Vector2(size.x * 0.5, card.position.y + card.size.y * 0.44)
	if selected:
		Shine.glow(self, middle, 24.0, Color(Shine.WARM, 0.35))
	PlantArt.draw_plant(self, plant, middle, 17.0, 1)
	if empty:
		# Drawn first, then veiled with the paper, so it reads as gone rather than as grey.
		draw_style_box(_box("veil"), card)
	var words := BoardText.plant_name(plant)
	var font := Type.serif(600)
	var font_size := 13
	while font_size > 10 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > card.size.x - 8.0:
		font_size -= 1
	draw_string(font, Vector2(card.position.x, card.end.y - 8.0), words,
		HORIZONTAL_ALIGNMENT_CENTER, card.size.x, font_size, Color(Palette.INK, 0.55 if empty else 1.0))
	_draw_chip(card, fade)


## How many are left, as a small rounded chip in the upper right corner.
func _draw_chip(card: Rect2, fade: float) -> void:
	var font := Type.serif(600)
	var words := "×%d" % count
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0
	var chip := Rect2(card.end.x - width - 4.0, card.position.y + 4.0, width, 17.0)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(9)
	box.anti_aliasing = true
	if selected:
		box.bg_color = INK_CHIP
	else:
		box.bg_color = Color(Palette.SOIL, 0.9 * fade)
		box.border_color = Color(Palette.LINE, fade)
		box.set_border_width_all(1)
	draw_style_box(box, chip)
	draw_string(font, Vector2(chip.position.x, chip.position.y + 13.0), words, HORIZONTAL_ALIGNMENT_CENTER,
		chip.size.x, 13, Palette.CARD if selected else Color(Palette.INK if count > 0 else Palette.MUTED, fade))


static func _box(kind: String) -> StyleBoxFlat:
	if _boxes.has(kind):
		return _boxes[kind]
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(UiTheme.CORNER)
	box.anti_aliasing = true
	match kind:
		"plain":
			box.bg_color = Palette.CARD
			box.border_color = Palette.LINE.darkened(0.04)
			box.set_border_width_all(1)
			box.shadow_color = BoardUi.SHADOW
			box.shadow_size = 6
			box.shadow_offset = Vector2(0, 2)
		"chosen":
			box.bg_color = Color8(255, 250, 236)
			box.border_color = BoardUi.GOLD_RIM
			box.set_border_width_all(2)
			box.shadow_color = Color(0.22, 0.13, 0.04, 0.2)
			box.shadow_size = 9
			box.shadow_offset = Vector2(0, 5)
		"glow":
			box.draw_center = false
			box.shadow_color = BoardUi.GOLD_LIGHT
			box.shadow_size = 10
		"empty":
			box.bg_color = Color(Palette.SOIL, 0.35)
			box.border_color = Color(Palette.RULE, 0.3)
			box.set_border_width_all(1)
		"veil":
			box.bg_color = Color(Palette.PAPER, 0.62)
	_boxes[kind] = box
	return box
