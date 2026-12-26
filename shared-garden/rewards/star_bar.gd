extends Button
## How many stars the player has, a gold bar toward the next look and its name. The home screen
## uses it as the way into the collection.

const Rewards := preload("res://rewards/rewards.gd")
const Stars := preload("res://rewards/stars.gd")

var count := 0
var total := 1
var link := true   ## it leads to the collection


func _init(p_link := true) -> void:
	link = p_link
	custom_minimum_size = Vector2(280, 58)
	mouse_filter = Control.MOUSE_FILTER_PASS
	if not link:
		for state in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, BoardUi.card())
	count = Rewards.count()
	total = Rewards.all_ids().size()
	set_process(not Shine.calm())


## Words for the line under the count.
static func next_line(at: int) -> String:
	var next := Rewards.next_look(at)
	if next.is_empty():
		return Strings.t("rewards.all_looks")
	return Strings.t("rewards.next_look",
		{"name": Strings.t("rewards.look_" + next["id"]), "stars": stars_word(next["stars"])})


static func stars_word(stars: int) -> String:
	return Strings.t("rewards.at_one" if stars == 1 else "rewards.at_stars", {"stars": stars})


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Stars.clock()
	var at := Vector2(30, size.y * 0.5)
	Shine.glow(self, at, 27.0, Color(Shine.GOLD, 0.34 + 0.08 * sin(time * 1.4)))
	Stars.star(self, at, 15.0, true)
	var flash := Stars.twinkle(time, 0.2, 4.0)
	Shine.spark(self, at + Vector2(10, -11), 14.0 * flash, Color(1, 1, 1, flash))
	var serif := Type.serif(600)
	var small := get_theme_default_font()
	var left := 58.0
	var width := size.x - left - 14.0
	draw_string(serif, Vector2(left, 22), Strings.t("rewards.stars", {"count": count, "total": total}),
		HORIZONTAL_ALIGNMENT_LEFT, width, 18, Palette.INK)
	if link:
		draw_string(small, Vector2(left, 22), Strings.t("rewards.collection") + "  ›",
		HORIZONTAL_ALIGNMENT_RIGHT, width, 12, Palette.MUTED)
	_draw_bar(Rect2(left, 29, width, 7), _share(), time)
	draw_string(small, Vector2(left, 51), next_line(count), HORIZONTAL_ALIGNMENT_LEFT, width, 12, Palette.MUTED)


## How far from the last look opened to the next one, 0..1.
func _share() -> float:
	var next := Rewards.next_look(count)
	if next.is_empty():
		return 1.0
	var from := 0
	for look in Rewards.LOOKS:
		if look["stars"] <= count:
			from = maxi(from, look["stars"])
	return float(count - from) / float(next["stars"] - from)


## A groove pressed into the card, filled with gold that catches the light along its top; now
## and then a soft gleam runs along the gold.
func _draw_bar(bar: Rect2, share: float, time: float) -> void:
	var groove := StyleBoxFlat.new()
	groove.bg_color = Palette.SOIL.darkened(0.04)
	groove.set_corner_radius_all(4)
	groove.border_color = Palette.LINE.darkened(0.1)
	groove.set_border_width_all(1)
	groove.border_width_bottom = 0
	groove.anti_aliasing = true
	draw_style_box(groove, bar)
	if share <= 0.0:
		return
	var filled := Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * share), bar.size.y))
	var gold := StyleBoxFlat.new()
	gold.bg_color = Shine.GOLD
	gold.set_corner_radius_all(4)
	gold.border_color = Stars.GOLD_DEEP
	gold.set_border_width_all(1)
	gold.border_width_top = 0
	gold.anti_aliasing = true
	draw_style_box(gold, filled)
	draw_line(filled.position + Vector2(3, 1.6), Vector2(filled.end.x - 3, filled.position.y + 1.6),
		Color(Stars.GOLD_LIGHT, 0.95), 1.4, true)
	if not Shine.calm():
		var run := fmod(time / 5.0, 1.0)
		if run < 0.3:
			var x := lerpf(filled.position.x - 10.0, filled.end.x + 10.0, run / 0.3)
			Shine.glow(self, Vector2(clampf(x, filled.position.x, filled.end.x), filled.get_center().y), 9.0,
				Color(1, 0.98, 0.88, 0.7 * sin(run / 0.3 * PI)))
	Shine.glow(self, Vector2(filled.end.x - 2.0, filled.get_center().y), 7.0, Color(1, 0.95, 0.75, 0.55))
