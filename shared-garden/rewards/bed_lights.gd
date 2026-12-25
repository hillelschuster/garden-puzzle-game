extends Control
## The moving light of the garden look in use, laid over a BoardView. With the classic look it
## draws nothing and sleeps.

const Rewards := preload("res://rewards/rewards.gd")
const Looks := preload("res://rewards/looks.gd")
const Shine := preload("res://rewards/shine.gd")

var bed := Rect2()   ## the squares, in this control's coordinates
var mat := 7.0
var look := "field"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Called by the bed as it draws itself.
func set_bed(rect: Rect2, frame: float, id: String) -> void:
	bed = rect
	mat = frame
	look = id
	set_process(Looks.is_lit(id) and not Shine.still())
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Looks.is_lit(look) and bed.size.x > 0.0:
		Looks.draw_lights(self, look, bed, mat, Shine.clock())
