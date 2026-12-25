class_name SeedCard
extends Button
## One kind of seed in the tray, like a seed packet: the plant, its name and how many are left.

var plant := Garden.SUNFLOWER
var count := 0
var selected := false


func _init(p_plant: int = Garden.SUNFLOWER) -> void:
	plant = p_plant
	custom_minimum_size = Vector2(54, 82)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_seed(p_count: int, p_selected: bool) -> void:
	count = p_count
	selected = p_selected
	disabled = count == 0
	modulate.a = 0.4 if count == 0 else 1.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color.TRANSPARENT if count == 0 else Palette.CARD
	box.set_corner_radius_all(UiTheme.CORNER)
	box.set_border_width_all(2 if selected else 1)
	box.border_color = Palette.NIGHT if selected else (Palette.LINE if count == 0 else Palette.RULE)
	if selected:
		box.border_width_bottom = 5
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, box)
	queue_redraw()


func _draw() -> void:
	PlantArt.draw_plant(self, plant, Vector2(size.x * 0.5, 38.0), 18.0, 1)
	draw_string(Type.serif(600), Vector2(0, size.y - 12.0), BoardText.plant_name(plant),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Palette.INK)
	draw_string(Type.serif(600), Vector2(0, 16.0), "×%d" % count,
		HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6.0, 15, Palette.INK if selected else Palette.MUTED)
