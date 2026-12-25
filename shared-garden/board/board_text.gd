class_name BoardText
## The words of the match screen: who sits where, what a plot holds and what a seed would do.
## Every rule answer comes from a SeasonReport; nothing is worked out again here.


## True when one person plays against a computer or a friend, so they are called "You".
static func is_you(seats: Array, player: int) -> bool:
	return seats[player].get("type", "human") == "human" and seats[1 - player].get("type", "human") != "human"


static func seat_name(seats: Array, player: int) -> String:
	var seat: Dictionary = seats[player]
	if seat.has("name"):
		return str(seat["name"])
	match seat.get("type", "human"):
		"bot":
			return Strings.t("neighbours." + str(seat.get("id", "beginner")))
		"remote":
			var friend := OnlineClient.friend_of(str(seat.get("code", "")))
			return friend if friend != "" else Strings.t("board.friend")
	if is_you(seats, player):
		return Strings.t("board.you")
	return Strings.t("board.dark_pots" if player == 0 else "board.light_pots")


static func win_line(seats: Array, winner: int) -> String:
	var key := "board.win_other"
	if is_you(seats, winner):
		key = "board.win_you"
	elif not seats[winner].has("name") and seats[winner].get("type", "human") == "human":
		key = "board.win_pots"
	return Strings.t(key, {"name": seat_name(seats, winner)})


static func plant_name(plant: int) -> String:
	return Strings.t("board.plant_" + Garden.NAMES[plant])


## "a rose", "mint": the plant as it reads inside a sentence.
static func a_plant(plant: int) -> String:
	return Strings.t("board.a_" + Garden.NAMES[plant])


## "1 point", "3 points".
static func points_line(points: int) -> String:
	return Strings.t("board.points_one" if points == 1 else "board.points_many", {"points": points})


## "Your", "Beginner's": whose plant it is.
static func owner_word(seats: Array, player: int) -> String:
	var name := seat_name(seats, player)
	if name == Strings.t("board.you"):
		return Strings.t("board.your")
	return Strings.t("board.whose", {"name": name})


## Plant kind -> what the seed does, for the entry under the bed (its heading has the name).
static func about_line(plant: int, config: GardenConfig) -> String:
	return Strings.t("board.about_" + Garden.NAMES[plant],
		{"points": config.points[plant - 1], "range": config.rose_range})


static func reason_line(dead: Dictionary, config: GardenConfig) -> String:
	var keys := {
		Garden.Reason.SHADED: "board.why_shaded",
		Garden.Reason.NO_SHADE: "board.why_no_shade",
		Garden.Reason.MINT: "board.why_mint",
		Garden.Reason.NO_HIVE: "board.why_no_hive",
	}
	return Strings.t(keys[dead["reason"]], {"range": config.rose_range})


## cell -> entry of report.all_withered()
static func doomed(report: SeasonReport) -> Dictionary:
	var out := {}
	for dead in report.all_withered():
		out[dead["cell"]] = dead
	return out


## A tapped plot.
static func cell_line(state: GardenState, cell: int, report: SeasonReport, seats: Array) -> String:
	var kind := int(state.kind[cell])
	if kind == Garden.POND:
		return Strings.t("board.cell_pond")
	if kind == Garden.EMPTY:
		return Strings.t("board.cell_compost" if state.compost[cell] == 1 else "board.cell_empty")
	var args := {"plant": plant_name(kind).to_lower(), "owner": owner_word(seats, state.owner[cell])}
	var dead := doomed(report) if report != null else {}
	if dead.has(cell):
		args["why"] = reason_line(dead[cell], state.config)
		return Strings.t("board.cell_withers", args)
	if state.exempt[cell] == 1:
		return Strings.t("board.cell_protected", args)
	if kind == Garden.MINT or kind == Garden.HIVE:
		return Strings.t("board.cell_never", args)
	return Strings.t("board.cell_safe", args)


## The seed placed but not confirmed: its own fate, then what it changes for the others.
## `before` and `after` are the forecasts without and with it.
static func preview_line(preview: GardenState, cell: int, before: SeasonReport, after: SeasonReport) -> String:
	var plant := int(preview.kind[cell])
	var mover := preview.owner[cell]
	var now := doomed(after)
	var was := doomed(before)
	var args := {"plant": plant_name(plant).to_lower()}
	var first := Strings.t("board.here_safe", args)
	if now.has(cell):
		args["why"] = reason_line(now[cell], preview.config)
		first = Strings.t("board.here_withers", args)
	elif preview.exempt[cell] == 1:
		first = Strings.t("board.here_protected", args)

	var rivals := 0
	var own := 0
	var saved := 0
	for c in now:
		if c != cell and not was.has(c):
			if now[c]["player"] == mover:
				own += 1
			else:
				rivals += 1
	for c in was:
		if not now.has(c) and was[c]["player"] == mover:
			saved += 1
	var parts := PackedStringArray([first])
	if rivals > 0:
		parts.append(Strings.t("board.dooms_rivals", {"count": rivals}))
	if own > 0:
		parts.append(Strings.t("board.dooms_own", {"count": own}))
	if saved > 0:
		parts.append(Strings.t("board.saves_own", {"count": saved}))
	return " ".join(parts)


## "Season 2 of 4, against Rose Grower": the unfinished match, for home and the question
## before a new one.
static func kept_line(record: MatchRecord) -> String:
	var state := record.state_at()
	var args := {"season": mini(state.season + 1, record.config.seasons), "total": record.config.seasons}
	for seat in record.seats:
		if seat.get("type", "human") == "bot":
			args["name"] = Strings.t("neighbours." + str(seat.get("id", "beginner")))
			return Strings.t("shell.kept_neighbour", args)
	return Strings.t("shell.kept_same_phone", args)
