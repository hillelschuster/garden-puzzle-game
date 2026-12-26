extends Control
## The warm light that falls over the bed when the day's puzzle is solved: a low golden sun from
## the upper left, rising in over a second. With reduced motion it is simply there.

const LIGHT := Color(1.0, 0.82, 0.42)
const RISE := 1.4

var view: Control
var _shown := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD  # light adds to the colours under it
	material = light


func rise(instant := false) -> void:
	visible = true
	_shown = 1.0 if instant or Shine.calm() else 0.0
	set_process(_shown < 1.0)
	queue_redraw()


func clear() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_shown = minf(1.0, _shown + delta / RISE)
	if _shown >= 1.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if view != null and view.has_method("soil_rect"):
		area = view.soil_rect()
	var strength := ease(_shown, 0.6)
	# A broad, soft warmth over the whole bed, brightest where the sun comes in.
	BedArt.draw_glow(self, area.position + area.size * Vector2(0.15, 0.10), area.size.x * 1.05,
		Color(LIGHT, 0.20 * strength))
	BedArt.draw_glow(self, area.position + area.size * Vector2(0.55, 0.55), area.size.x * 0.75,
		Color(LIGHT, 0.08 * strength))
