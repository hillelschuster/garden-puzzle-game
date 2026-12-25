class_name PlantArt
## Draws the pieces of the bed. Every screen that shows a plant goes through these, so call them
## from a CanvasItem's _draw(). Placeholder shapes: the Art block replaces the bodies and keeps
## the signatures.


static func draw_soil(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_rect(rect, Palette.SOIL)


static func draw_compost(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_rect(rect, Palette.COMPOST)
	for offset in [Vector2(0.3, 0.35), Vector2(0.65, 0.3), Vector2(0.45, 0.65), Vector2(0.75, 0.7)]:
		ci.draw_circle(rect.position + rect.size * offset, rect.size.x * 0.05, Color8(128, 96, 62))


static func draw_pond(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_rect(rect, Palette.WATER)


static func draw_shade(ci: CanvasItem, rect: Rect2) -> void:
	for i in range(1, 6):
		var d := rect.size.x * i / 3.0
		var a := rect.position + Vector2(minf(d, rect.size.x), maxf(0.0, d - rect.size.x))
		var b := rect.position + Vector2(maxf(0.0, d - rect.size.y), minf(d, rect.size.y))
		ci.draw_line(a, b, Color(Palette.SHADE, 0.5), 2.0)


static func draw_pot(ci: CanvasItem, center: Vector2, radius: float, player: int) -> void:
	if player == 0:
		ci.draw_circle(center, radius, Palette.NIGHT)
	else:
		ci.draw_circle(center, radius, Palette.DAY)
		ci.draw_arc(center, radius * 0.94, 0.0, TAU, 32, Palette.TERRA, radius * 0.11)


## The plant alone, without its pot. `player` only picks colours that read on that pot.
static func draw_plant(ci: CanvasItem, plant: int, center: Vector2, radius: float, _player: int = 0) -> void:
	var colors := {
		Garden.SUNFLOWER: Palette.SUN, Garden.MINT: Palette.GREEN, Garden.HIVE: Palette.HONEY,
		Garden.ROSE: Palette.ROSE, Garden.FERN: Color8(90, 140, 96), Garden.LETTUCE: Palette.LEAF,
	}
	ci.draw_circle(center, radius, colors[plant])
	var font := ThemeDB.fallback_font
	var font_size := int(radius * 1.3)
	ci.draw_string(font, center + Vector2(-radius, font_size * 0.36), Garden.LETTERS[plant],
		HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Palette.INK)


## "This plant would wither if the season ended now."
static func draw_warning(ci: CanvasItem, center: Vector2, radius: float) -> void:
	ci.draw_circle(center, radius, Palette.WARNING)
	ci.draw_line(center + Vector2(0, -radius * 0.55), center + Vector2(0, radius * 0.15), Palette.INK, radius * 0.25)
	ci.draw_circle(center + Vector2(0, radius * 0.5), radius * 0.14, Palette.INK)
