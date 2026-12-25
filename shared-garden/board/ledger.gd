extends Control
## The harvest ledger: both scores large, and under them the points each kind of plant brought
## in over the year, so a player can see where the match was won. Figures come from the season
## reports; no rule is worked out here.

const ROW := 19.0
const HEAD := 62.0

var rows: Array[Dictionary] = []   ## {label, values: [dark, light]}
var totals: Array[int] = [0, 0]
var names: Array[String] = ["", ""]
var winner := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func fill(record: MatchRecord, seats: Array, p_winner: int) -> void:
	winner = p_winner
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
		PlantArt.draw_pot(self, Vector2(x - 34.0 if p == 0 else x + 34.0, 26.0), 11.0, p)
		draw_string(serif, Vector2(x - 40.0, 40.0), str(totals[p]), HORIZONTAL_ALIGNMENT_CENTER, 80.0, 38,
			Palette.TERRA if p == winner else Palette.INK)
		draw_string(sans, Vector2(x - 60.0, 56.0), names[p], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, Palette.MUTED)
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
