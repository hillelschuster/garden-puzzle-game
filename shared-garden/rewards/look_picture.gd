extends Control
## A picture of one look: a dark and a light pot wearing the trim on a plot of worked soil, or a
## corner of the wooden bed, in its look, with four plots and its lights. A look not yet earned
## lies under a soft veil with a small painted lock.

const Looks := preload("res://rewards/looks.gd")
const Stars := preload("res://rewards/stars.gd")

var id := "plain"
var kind := "pot"
var dim := false   ## still locked


func _init(p_id := "plain", p_kind := "pot", p_dim := false) -> void:
	id = p_id
	kind = p_kind
	dim = p_dim
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(56, 56)
	set_process(not dim and not Shine.calm() and kind == "bed" and Looks.is_lit(id))
	if dim:
		var veil := Control.new()
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		veil.draw.connect(func(): _draw_veil(veil))
		add_child(veil)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var was: Array[bool] = Looks.trimmed.duplicate()
	Looks.trimmed.assign([false, false])
	if kind == "pot":
		_draw_pots(side)
	else:
		_draw_bed(side)
	Looks.trimmed.assign(was)


## Two pots on one plot of soil: the dark one behind, the light one in front.
func _draw_pots(side: float) -> void:
	var across := minf(size.x, side * 1.25)
	var plot := Rect2((size - Vector2(across, side * 0.84)) * 0.5, Vector2(across, side * 0.84))
	BedArt.draw_glow(self, plot.get_center() + Vector2(1.5, 3.0), plot.size.x * 0.62, Color(0.13, 0.08, 0.03, 0.16))
	PlantArt.draw_soil(self, plot, 1)
	var radius := side * 0.27
	var shown := [[size * 0.5 + Vector2(-radius * 0.66, -radius * 0.22), 0],
		[size * 0.5 + Vector2(radius * 0.66, radius * 0.22), 1]]
	for pot in shown:
		var at: Vector2 = pot[0]
		var player: int = pot[1]
		BedArt.draw_contact_shadow(self, at, radius)
		PlantArt.draw_pot(self, at, radius, player)
		Looks.draw_trim(self, id, at, radius)
		PlantArt.draw_plant(self, Garden.ROSE, at, radius * 0.66, player)


## A small wooden bed of four plots, in the look.
func _draw_bed(side: float) -> void:
	var inside := 1.0 - 2.0 * (BedArt.BED_MARGIN + BedArt.BED_RAIL)
	var soil := side * inside * 0.98
	var inner := Rect2((size - Vector2(soil, soil)) * 0.5, Vector2(soil, soil))
	BedArt.draw_bed(self, inner)
	var pad := soil * 0.045
	var gap := soil * 0.05
	var plot := (soil - pad * 2.0 - gap) * 0.5
	var plots: Array[Rect2] = []
	for i in 4:
		@warning_ignore("integer_division")
		var at := Vector2(i % 2, i / 2)
		plots.append(Rect2(inner.position + Vector2(pad, pad) + at * (plot + gap), Vector2(plot, plot)))
	var bed := plots[0].merge(plots[3])
	var mat := pad + BedArt.rail_width(soil)
	if id != "field":
		Looks.draw_frame(self, id, bed, mat)
	for r in plots:
		BedArt.draw_plot_shadow(self, r)
	for i in 4:
		PlantArt.draw_soil(self, plots[i], i * 3 + 1)
	for player in 2:
		var centre: Vector2 = plots[player * 3].get_center()
		BedArt.draw_contact_shadow(self, centre, plot * 0.41)
		PlantArt.draw_pot(self, centre, plot * 0.41, player)
		PlantArt.draw_plant(self, Garden.ROSE if player == 0 else Garden.SUNFLOWER, centre, plot * 0.275, player)
	if not dim and id != "field":
		Looks.draw_lights(self, id, bed, mat, Stars.clock() + 1.3, 1.0, 2)


## The soft veil over a look not yet earned, and the lock on a small cream medallion.
func _draw_veil(on: Control) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.CARD, 0.6)
	box.set_corner_radius_all(8)
	on.draw_style_box(box, Rect2(Vector2.ZERO, on.size))
	var at := on.size * 0.5
	var r := minf(on.size.x, on.size.y) * 0.2
	BedArt.draw_glow(on, at + Vector2(r * 0.12, r * 0.3), r * 1.7, Color(0.13, 0.08, 0.03, 0.3))
	on.draw_circle(at, r, Palette.CARD, true, -1.0, true)
	on.draw_arc(at, r, 0.0, TAU, 40, Palette.LINE.darkened(0.12), 1.0, true)
	on.draw_arc(at, r - 1.5, Looks.LIGHT_FROM - 0.9, Looks.LIGHT_FROM + 0.9, 16, Color(1, 1, 1, 0.9), 1.0, true)
	Icons.draw(on, "lock", at, r * 0.68)
