extends PanelContainer
## The card that holds the one idea of a step: a painted medallion of the seed being taught at
## its left, the idea in serif with its key words in amber, and what to do now under it. A small
## tail under the card points down at the glowing plot, so the eye goes card, plot, seed.
## When the step is done the medallion takes a gold ring and a check, and light passes over it.

const TAIL := 10.0                 ## the tail's height below the card
const MEDAL := 25.0                ## the medallion's radius
const KEY_INK := Color8(160, 98, 12)   ## amber: the key words, in the colour of the glow
const DONE_EDGE := Color(0.94, 0.70, 0.22, 0.85)
const SHADOW := Color(0.20, 0.12, 0.05, 0.16)

var plant := Garden.SUNFLOWER      ## the seed shown in the medallion
var done := false                  ## the step is done: a gold ring and a check
var aim_cell := -1                 ## the plot the tail points at (-1 = no tail)
var view: BoardView                ## the bed the tail points into
var task: RichTextLabel            ## the idea of the step
var feedback: Label                ## what to do now
var medal: Control


func _init() -> void:
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 12
	room.content_margin_right = 14
	room.content_margin_top = 12
	room.content_margin_bottom = 12 + TAIL
	add_theme_stylebox_override("panel", room)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.connect(_draw_card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	medal = Control.new()
	medal.custom_minimum_size = Vector2(MEDAL * 2.0 + 6.0, MEDAL * 2.0 + 6.0)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.draw.connect(_draw_medal)
	row.add_child(medal)

	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 3)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)

	task = RichTextLabel.new()
	task.bbcode_enabled = true
	task.fit_content = true
	task.scroll_active = false
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task.add_theme_font_override("normal_font", Type.serif(600))
	task.add_theme_font_override("bold_font", Type.serif(700))
	task.add_theme_font_size_override("normal_font_size", 20)
	task.add_theme_font_size_override("bold_font_size", 20)
	task.add_theme_color_override("default_color", Palette.INK)
	task.add_theme_constant_override("line_separation", -3)
	lines.add_child(task)

	feedback = Label.new()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 15)
	feedback.add_theme_color_override("font_color", Palette.GREEN)
	lines.add_child(feedback)


## The idea, with `key` (a part of it) in amber. A key not found in the line is simply not marked.
func say(line: String, key: String, now: String) -> void:
	var at := line.find(key) if not key.is_empty() else -1
	if at < 0:
		task.text = line
	else:
		task.text = line.substr(0, at) + "[b][color=#%s]" % KEY_INK.to_html(false) \
			+ key + "[/color][/b]" + line.substr(at + key.length())
	feedback.text = now


## The idea as plain words, without the marks for the key words.
func task_text() -> String:
	return task.get_parsed_text()


func set_state(p_plant: int, p_done: bool) -> void:
	plant = p_plant
	done = p_done
	queue_redraw()
	medal.queue_redraw()


## The step is done: a small warm light over the medallion.
func shine() -> void:
	Shine.burst(medal, medal.size * 0.5, MEDAL * 1.5)


func _draw_card() -> void:
	var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - TAIL))
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.CARD
	box.set_corner_radius_all(UiTheme.CORNER + 2)
	box.corner_detail = 8
	box.anti_aliasing = true
	box.border_color = DONE_EDGE if done else Palette.LINE
	box.set_border_width_all(2 if done else 1)
	box.shadow_color = SHADOW
	box.shadow_size = 10
	box.shadow_offset = Vector2(0, 3)
	draw_style_box(box, body)
	# Light on the upper edge, where the sun falls.
	draw_line(Vector2(UiTheme.CORNER + 4.0, 1.5), Vector2(size.x * 0.55, 1.5), Color(1, 1, 1, 0.7), 1.0, true)
	if aim_cell < 0 or view == null:
		return
	var aim := view.global_position.x + view.cell_rect(aim_cell).get_center().x - global_position.x
	var x := clampf(aim, UiTheme.CORNER + 16.0, size.x - UiTheme.CORNER - 16.0)
	var base := body.end.y
	var half := 11.0
	var tip := Vector2(x, base + TAIL - 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x - half + 2.0, base + 3.0), tip + Vector2(1.5, 2.5),
		Vector2(x + half + 2.0, base + 3.0)]), Color(SHADOW, 0.10))
	draw_colored_polygon(PackedVector2Array([Vector2(x - half, base - 2.0), Vector2(x + half, base - 2.0), tip]),
		Palette.CARD)
	var edge := DONE_EDGE if done else Palette.LINE
	draw_polyline(PackedVector2Array([Vector2(x - half, base - 0.5), tip, Vector2(x + half, base - 0.5)]),
		edge, 2.0 if done else 1.0, true)


## A round seed medallion: a deeper cream disc lit from the upper left, the plant on it.
func _draw_medal() -> void:
	var c := medal.size * 0.5
	var r := MEDAL
	Shine.glow(medal, c + Vector2(1.5, 3.0), r + 5.0, Color(SHADOW, 0.9))
	if done:
		BedArt.draw_glow(medal, c, r * 1.55, Color(1.0, 0.82, 0.35, 0.40))
	medal.draw_circle(c, r, Color8(240, 230, 204), true, -1.0, true)
	BedArt.draw_glow(medal, c + Vector2(-r * 0.35, -r * 0.4), r * 0.95, Color(1.0, 0.99, 0.94, 0.75))
	medal.draw_arc(c, r - 0.5, 0.0, TAU, 48, Color(DONE_EDGE, 1.0) if done else Palette.LINE.darkened(0.08),
		2.0 if done else 1.0, true)
	PlantArt.draw_plant(medal, plant, c, r * 0.64, 1)
	if done:
		var at := c + Vector2(r * 0.72, r * 0.70)
		medal.draw_circle(at + Vector2(0.5, 1.0), 8.5, Color(SHADOW, 0.8), true, -1.0, true)
		medal.draw_circle(at, 8.0, Palette.GREEN, true, -1.0, true)
		medal.draw_arc(at, 8.0, 0.0, TAU, 24, Palette.CARD, 1.2, true)
		medal.draw_polyline(PackedVector2Array([at + Vector2(-3.6, 0.2), at + Vector2(-1.0, 2.8),
			at + Vector2(3.8, -2.6)]), Palette.CARD, 2.0, true)
