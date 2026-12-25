extends Control
## The harvest ledger: both scores large, and under them, on a card, the points each kind of
## plant brought in over the year, so a player can see where the match was won. The winner's
## total sits in a laurel with slow warm rays behind it. Figures come from the season reports;
## no rule is worked out here.

const ROW := 21.0
const HEAD := 78.0       ## the totals and the names, on the paper above the card
const CARD_PAD := 6.0

var rows: Array[Dictionary] = []   ## {label, values: [dark, light], plant (or -1)}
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
		_rays = Shine.rays(self, _total_centre(winner), 62.0)
	_rays.centre = _total_centre(winner)
	_rays.queue_redraw()


## Where a gardener's total is written.
func _total_centre(p: int) -> Vector2:
	return Vector2(_centres()[p], 31.0)


func _centres() -> Array[float]:
	var half := size.x * 0.5
	var column := minf(half - 44.0, 112.0)
	return [half - column, half + column]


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
		rows.append({"label": BoardText.plant_name(plant), "plant": plant,
			"values": [int(by_plant[0].get(plant, 0)), int(by_plant[1].get(plant, 0))]})
	if bonus[0] != 0 or bonus[1] != 0:
		rows.append({"label": Strings.t("board.head_start_row"), "plant": -1, "values": bonus})
	for p in 2:
		totals[p] = state.score[p]
		names[p] = BoardText.seat_name(seats, p)
	custom_minimum_size = Vector2(300, HEAD + rows.size() * ROW + CARD_PAD * 2.0 + 10.0)
	queue_redraw()


func _draw() -> void:
	var serif := Type.serif(600)
	var plain := Type.serif(500)
	var small := Type.label()
	var half := size.x * 0.5
	var centres := _centres()
	for p in 2:
		var x := centres[p]
		var won := p == winner
		if won:
			Icons.draw(self, "laurel", Vector2(x, 31.0), 34.0)
		draw_string(serif, Vector2(x - 50.0, 44.0), str(totals[p]), HORIZONTAL_ALIGNMENT_CENTER, 100.0,
			38 if won else 34, Palette.TERRA if won else Palette.INK)
		var words := names[p].to_upper()
		var width := minf(130.0, small.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)
		PlantArt.draw_pot(self, Vector2(x - width * 0.5 - 7.0, 68.0), 6.0, p)
		draw_string(small, Vector2(x - width * 0.5 + 3.0, 72.0), words, HORIZONTAL_ALIGNMENT_LEFT,
			width + 2.0, 10, Palette.INK if won else Palette.MUTED)

	# The card the year's figures are written on.
	var reach := centres[1] - centres[0] + 96.0
	var card := Rect2(half - reach * 0.5, HEAD, reach, rows.size() * ROW + CARD_PAD * 2.0)
	draw_style_box(BoardUi.card(), card)
	BoardUi.draw_light(self, card, 0.7)
	var y := HEAD + CARD_PAD
	for i in rows.size():
		var row: Dictionary = rows[i]
		var band := Rect2(card.position.x + 6.0, y, card.size.x - 12.0, ROW)
		if i % 2 == 1:
			var stripe := StyleBoxFlat.new()
			stripe.bg_color = Color(Palette.SOIL, 0.45)
			stripe.set_corner_radius_all(6)
			draw_style_box(stripe, band)
		var label: String = row["label"]
		var text_width := plain.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var plant: int = row.get("plant", -1)
		var shift := 9.0 if plant >= 0 else 0.0
		if plant >= 0:
			PlantArt.draw_plant(self, plant, Vector2(half - text_width * 0.5 - 4.0, y + ROW * 0.5), 7.5, 1)
		draw_string(plain, Vector2(half - 80.0 + shift, y + 15.5), label,
			HORIZONTAL_ALIGNMENT_CENTER, 160.0, 15, Palette.MUTED)
		for p in 2:
			var value: int = row["values"][p]
			var best: bool = value > int(row["values"][1 - p])
			draw_string(serif, Vector2(centres[p] - 40.0, y + 15.5), str(value),
				HORIZONTAL_ALIGNMENT_CENTER, 80.0, 17,
				Palette.RULE if value == 0 else (Palette.INK if best else Palette.MUTED))
		y += ROW
