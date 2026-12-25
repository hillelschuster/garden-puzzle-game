extends Control
## The result of a solved day, drawn as a small keepsake: one withered plot for each miss, then a
## rose in warm light, the try it took and the streak with its flame. It says how you did and
## nothing about where the seeds went. text() is the same thing for sharing.

const Art := preload("res://daily/daily_art.gd")
const MOST_TILES := 6
const TILE := 42.0

var number := 1
var tries := 1
var streak := 1


func _init() -> void:
	custom_minimum_size = Vector2(0, 144)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func show_result(p_number: int, p_tries: int, p_streak: int) -> void:
	number = p_number
	tries = p_tries
	streak = p_streak
	queue_redraw()


func text() -> String:
	var row := Strings.t("daily.share_miss").repeat(tiles() - 1) + Strings.t("daily.share_win")
	return Strings.t("daily.share_text", {"number": number, "tries": tries, "row": row, "streak": streak_line()})


func tiles() -> int:
	return clampi(tries, 1, MOST_TILES)


func streak_line() -> String:
	return Strings.t("daily.streak_one" if streak == 1 else "daily.streak", {"days": streak})


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_style_box(_paper(), area)
	# Warm light from the upper left, and a fine gilt frame inside the edge, as on a keepsake.
	BedArt.draw_glow(self, Vector2(size.x * 0.22, 18.0), minf(size.x * 0.45, 150.0), Color(1.0, 0.86, 0.52, 0.28))
	draw_style_box(_frame(), area.grow(-5.0))

	var font := get_theme_default_font()
	var serif := Type.serif(600)
	var title := Strings.t("daily.title", {"number": number})
	draw_string(serif, Vector2(0, 30), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Palette.INK)
	var half := serif.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5 + 12.0
	for side in [-1.0, 1.0]:
		var from := Vector2(size.x * 0.5 + side * half, 23.0)
		draw_line(from, from + Vector2(side * 34.0, 0), Color(Art.GILT, 0.7), 1.0, true)
		draw_circle(from + Vector2(side * 38.0, 0), 1.6, Color(Art.GILT, 0.8), true, -1.0, true)

	var count := tiles()
	var gap := 8.0
	var x := (size.x - count * TILE - (count - 1) * gap) * 0.5
	for i in count:
		var rect := Rect2(x + i * (TILE + gap), 42, TILE, TILE)
		if i == count - 1:
			BedArt.draw_glow(self, rect.get_center(), TILE * 1.25, Color(1.0, 0.80, 0.36, 0.75))
		BedArt.draw_plot_shadow(self, rect)
		if i < count - 1:
			PlantArt.draw_compost(self, rect, i * 3)
		else:
			PlantArt.draw_soil(self, rect, 9)
			BedArt.draw_contact_shadow(self, rect.get_center(), TILE * 0.40, 0.8)
			PlantArt.draw_pot(self, rect.get_center(), TILE * 0.41, 0)
			PlantArt.draw_plant(self, Garden.ROSE, rect.get_center(), TILE * 0.275, 0)
			Shine.spark(self, rect.position + Vector2(TILE - 2.0, 3.0), 13.0, Shine.GOLD)

	draw_string(font, Vector2(0, 108), Strings.t("daily.on_try", {"tries": tries}),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Palette.INK)
	# The streak, beside its badge: a flame in a gilt-edged medallion.
	var line := streak_line()
	var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var left := (size.x - wide - 26.0) * 0.5
	Art.draw_badge(self, Vector2(left + 9.0, 124.0), 9.5)
	draw_string(font, Vector2(left + 26.0, 129), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK)


func _paper() -> StyleBoxFlat:
	var box := BoardUi.card()
	box.bg_color = Color8(252, 247, 233)
	box.shadow_color = UiTheme.SHADOW
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 2)
	box.anti_aliasing = true
	return box


func _frame() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Color(Art.GILT, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTheme.CORNER - 4)
	box.anti_aliasing = true
	return box
