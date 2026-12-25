extends Control
## The harvest ledger: both scores large, and under them the points each kind of plant brought
## in over the year, so a player can see where the match was won. Figures come from the season
## reports; no rule is worked out here.

const ROW := 19.0
const HEAD := 70.0

var rows: Array[Dictionary] = []   ## {label, values: [dark, light]}
var totals: Array[int] = [0, 0]
var names: Array[String] = ["", ""]
var winner := 0
var person_won := false

var _rays: Shine


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _on_resized() -> void:
	queue_redraw()
	if not person_won:
		return
	if _rays == null:
		_rays = Shine.rays(self, _total_centre(winner), 54.0)
	_rays.centre = _total_centre(winner)
	_rays.queue_redraw()


## Where a gardener's total is written.
func _total_centre(p: int) -> Vector2:
	var column := minf(size.x * 0.5 - 8.0, 120.0)
	return Vector2(size.x * 0.5 + (-column if p == 0 else column), 29.0)


func fill(record: MatchRecord, seats: Array, p_winner: int) -> void:
	winner = p_winner
	person_won = seats[winner].get("type", "human") == "human"
	var state := record.state_at(0)
	var bonus: Array[int] = [state.score[0], state.score[1]]  # the head start, if any
	var by_plant := [{}, {}]
	for move in record.moves:
		var report := state.apply(move, true)
		if report == null:
			continue
		for scored in report.scored:
			var mine: Dictionary = by_plant[scored["player"]]
			mine[scored["plant"]] = int(mine.get(scored["plant"], 0)) + int(scored["points"])
	rows.clear()
	for plant in [Garden.ROSE, Garden.LETTUCE, Garden.FERN, Garden.SUNFLOWER]:
		rows.append({"label": BoardText.plant_name(plant),
			"values": [int(by_plant[0].get(plant, 0)), int(by_plant[1].get(plant, 0))]})
	if bonus[0] != 0 or bonus[1] != 0:
		rows.append({"label": Strings.t("board.head_start_row"), "values": bonus})
	for p in 2:
		totals[p] = state.score[p]
		names[p] = BoardText.seat_name(seats, p)
	custom_minimum_size = Vector2(300, HEAD + rows.size() * ROW + 6.0)
	queue_redraw()


func _draw() -> void:
	var serif := Type.serif(600)
	var plain := Type.serif(400)
	var sans := get_theme_default_font()
	var half := size.x * 0.5
	var column := minf(half - 8.0, 120.0)
	var centres: Array[float] = [half - column, half + column]
	draw_rect(Rect2(0, 0, size.x, 1), Palette.RULE)
	for p in 2:
		var x := centres[p]
		if p == winner:
			Icons.draw(self, "laurel", Vector2(x, 29.0), 31.0)
		draw_string(serif, Vector2(x - 40.0, 40.0), str(totals[p]), HORIZONTAL_ALIGNMENT_CENTER, 80.0, 34,
			Palette.TERRA if p == winner else Palette.INK)
		var width := minf(120.0, sans.get_string_size(names[p], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		PlantArt.draw_pot(self, Vector2(x - width * 0.5 - 6.0, 61.0), 6.0, p)
		draw_string(sans, Vector2(x - width * 0.5 + 4.0, 65.0), names[p], HORIZONTAL_ALIGNMENT_LEFT,
			width + 2.0, 12, Palette.MUTED)
	var y := HEAD
	for row in rows:
		draw_rect(Rect2(half - column - 24.0, y, column * 2.0 + 48.0, 1), Palette.LINE)
		draw_string(plain, Vector2(half - 70.0, y + 15.0), row["label"],
			HORIZONTAL_ALIGNMENT_CENTER, 140.0, 15, Palette.MUTED)
		for p in 2:
			var value: int = row["values"][p]
			draw_string(serif, Vector2(centres[p] - 40.0, y + 15.0), str(value),
				HORIZONTAL_ALIGNMENT_CENTER, 80.0, 16, Palette.INK if value != 0 else Palette.RULE)
		y += ROW
