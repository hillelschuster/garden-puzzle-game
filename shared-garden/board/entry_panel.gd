extends PanelContainer
## The entry under the bed, as in a field guide: the plant in question drawn large, its name and
## what it scores, and what there is to say about it. Screens write the words into `body` and
## `note`, and choose the plant with show_plant().

var body := Label.new()
var note := Label.new()
var _plant := Garden.EMPTY
var _picture := Control.new()
var _head := HBoxContainer.new()
var _words := VBoxContainer.new()
var _name := Label.new()
var _points := Label.new()


func _init(height: float = 100.0) -> void:
	add_theme_stylebox_override("panel", BoardUi.card())
	custom_minimum_size.y = height
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_picture.custom_minimum_size = Vector2(56, 56)
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.draw.connect(func():
		PlantArt.draw_plant(_picture, _plant, _picture.size * 0.5, 26.0, 1))
	row.add_child(_picture)
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_theme_constant_override("separation", 1)
	row.add_child(_words)
	_head.add_theme_constant_override("separation", 8)
	_words.add_child(_head)
	_name.theme_type_variation = &"Heading"
	_name.add_theme_font_size_override("font_size", 19)
	_head.add_child(_name)
	_points.theme_type_variation = &"Note"
	_points.add_theme_font_size_override("font_size", 14)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.size_flags_vertical = Control.SIZE_SHRINK_END
	_points.clip_text = true
	_head.add_child(_points)
	for label in [body, note]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_words.add_child(label)
	body.add_theme_font_size_override("font_size", 14)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Palette.MUTED)
	show_plant(Garden.EMPTY)


## Puts something under the words, such as the key to the bed.
func add_under(control: Control) -> void:
	_words.add_child(control)


## A plant of Garden.PLANTS, or anything else for words alone.
func show_plant(plant: int) -> void:
	_plant = plant
	var known := plant in Garden.PLANTS
	_picture.visible = known
	_head.visible = known
	if known:
		_name.text = BoardText.plant_name(plant)
		_points.text = BoardText.points_line(GardenConfig.new().points[plant - 1])
	_picture.queue_redraw()
