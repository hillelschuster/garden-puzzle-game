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
	Shine.glow(self, at, 30.0, Color(Shine.GOLD, 0.45 + 0.15 * sin(time * 2.0)))
	Stars.star(self, at, 15.0, true)
	var flash := Stars.twinkle(time, 0.2)
	Shine.spark(self, at + Vector2(10, -11), 16.0 * flash, Color(1, 1, 1, flash))
	var serif := Type.serif(600)
	var small := get_theme_default_font()
	var left := 58.0
	var width := size.x - left - 14.0
	draw_string(serif, Vector2(left, 22), Strings.t("rewards.stars", {"count": count, "total": total}),
		HORIZONTAL_ALIGNMENT_LEFT, width, 18, Palette.INK)
	if link:
		draw_string(small, Vector2(left, 22), Strings.t("rewards.collection") + "  ›",
		HORIZONTAL_ALIGNMENT_RIGHT, width, 12, Palette.MUTED)
	var bar := Rect2(left, 30, width, 6)
	draw_rect(bar, Palette.SOIL)
	var next := Rewards.next_look(count)
	var share := 1.0
	if not next.is_empty():
		var from := 0
		for look in Rewards.LOOKS:
			if look["stars"] <= count:
				from = maxi(from, look["stars"])
		share = float(count - from) / float(next["stars"] - from)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), Shine.GOLD)
	if share > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, 2)), Stars.GOLD_LIGHT)
	draw_string(small, Vector2(left, 51), next_line(count), HORIZONTAL_ALIGNMENT_LEFT, width, 12, Palette.MUTED)
