class_name SeedCard
extends Button
## One kind of seed in the tray: the plant, its name and how many are left.

var plant := Garden.SUNFLOWER
var count := 0
var selected := false


func _init(p_plant: int = Garden.SUNFLOWER) -> void:
	plant = p_plant
	custom_minimum_size = Vector2(56, 86)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_seed(p_count: int, p_selected: bool) -> void:
	count = p_count
	selected = p_selected
	disabled = count == 0
	modulate.a = 0.45 if count == 0 else 1.0
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.set_corner_radius_all(12)
	box.set_border_width_all(3 if selected else 1)
	box.border_color = Palette.INK if selected else Palette.COMPOST
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, box)
	queue_redraw()


func _draw() -> void:
	PlantArt.draw_plant(self, plant, Vector2(size.x * 0.5, 36.0), 17.0, 1)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, size.y - 11.0), BoardText.plant_name(plant),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Palette.INK)
	var badge := Vector2(size.x - 11.0, 12.0)
	draw_circle(badge, 9.0, Palette.INK)
	draw_string(font, badge + Vector2(-9, 4.5), str(count), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 12, Palette.PAPER)
