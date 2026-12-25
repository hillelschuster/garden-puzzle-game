extends PanelContainer
## The entry under the bed, as in a field guide: the plant in question drawn large, its name and
## its Latin name, and what there is to say about it. Screens write the words into `body` and
## `note`, and choose the plant with show_plant().

var body := Label.new()
var note := Label.new()
var _plant := Garden.EMPTY
var _picture := Control.new()
var _head := HBoxContainer.new()
var _name := Label.new()
var _latin := Label.new()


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
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	_head.add_theme_constant_override("separation", 8)
	words.add_child(_head)
	_name.theme_type_variation = &"Heading"
	_name.add_theme_font_size_override("font_size", 19)
	_head.add_child(_name)
	_latin.theme_type_variation = &"Note"
	_latin.add_theme_font_size_override("font_size", 14)
	_latin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_latin.size_flags_vertical = Control.SIZE_SHRINK_END
	_latin.clip_text = true
	_head.add_child(_latin)
	for label in [body, note]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(label)
	body.add_theme_font_size_override("font_size", 14)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Palette.MUTED)
	show_plant(Garden.EMPTY)


## A plant of Garden.PLANTS, or anything else for words alone.
func show_plant(plant: int) -> void:
	_plant = plant
	var known := plant in Garden.PLANTS
	_picture.visible = known
	_head.visible = known
	if known:
		_name.text = BoardText.plant_name(plant)
		_latin.text = Strings.t("art.latin_" + Garden.NAMES[plant])
	_picture.queue_redraw()
