extends Control
## The result of a solved day, drawn: one withered plot for each miss, then a rose. It says how
## you did and nothing about where the seeds went. text() is the same thing for sharing.

const MOST_TILES := 6
const TILE := 40.0

var number := 1
var tries := 1
var streak := 1


func _init() -> void:
	custom_minimum_size = Vector2(0, 126)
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
	draw_style_box(BoardUi.card(), Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	var serif := Type.serif(600)
	draw_string(serif, Vector2(0, 28), Strings.t("daily.title", {"number": number}),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Palette.INK)
	var count := tiles()
	var x := (size.x - count * TILE - (count - 1) * 6.0) * 0.5
	for i in count:
		var rect := Rect2(x + i * (TILE + 6.0), 40, TILE, TILE)
		if i < count - 1:
			PlantArt.draw_compost(self, rect)
		else:
			Shine.glow(self, rect.get_center(), TILE * 1.05, Color(Shine.GOLD, 0.9))
			PlantArt.draw_soil(self, rect)
			PlantArt.draw_pot(self, rect.get_center(), TILE * 0.43, 0)
			PlantArt.draw_plant(self, Garden.ROSE, rect.get_center(), TILE * 0.28, 0)
			Shine.spark(self, rect.position + Vector2(TILE, 2.0), 15.0, Shine.GOLD)
			Shine.spark(self, rect.position + Vector2(0.0, TILE - 4.0), 10.0, Shine.GOLD)
	draw_string(font, Vector2(0, 100), Strings.t("daily.on_try", {"tries": tries}),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Palette.INK)
	draw_string(font, Vector2(0, 118), streak_line(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Palette.MUTED)
