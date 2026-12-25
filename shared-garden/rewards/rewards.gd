extends RefCounted
## Stars, and the looks they unlock. No screen code.
##
## Stars come from three places: three goals against each computer neighbour, finishing First
## Spring, and solving the Daily Garden several days in a row. A star once earned is never
## taken away. Looks change how things appear and nothing else: no rule reads this file.
##
## Kept in Save, section "rewards":
##   "stars"  ids earned, e.g. "beginner.win", "lessons", "streak.3"
##   "shown"  ids the player has already been shown
##   "pot", "bed"  the looks in use

const Neighbours := preload("res://neighbours/neighbours.gd")

const GOALS: Array[String] = ["win", "margin", "roses"]
const MARGIN := 5                            ## the second goal: win by this many points
const STREAKS: Array[int] = [3, 7, 14, 30]   ## days in a row, one star each
const LESSONS := "lessons"

## In the order they unlock. "stars" is how many stars in all a look needs.
const LOOKS: Array[Dictionary] = [
	{"id": "plain", "kind": "pot", "stars": 0},
	{"id": "field", "kind": "bed", "stars": 0},
	{"id": "gold", "kind": "pot", "stars": 1},
	{"id": "fireflies", "kind": "bed", "stars": 3},
	{"id": "blossom", "kind": "pot", "stars": 5},
	{"id": "petals", "kind": "bed", "stars": 7},
	{"id": "starlight", "kind": "pot", "stars": 10},
	{"id": "lanterns", "kind": "bed", "stars": 13},
	{"id": "gilded", "kind": "bed", "stars": 17},
]
const DEFAULTS := {"pot": "plain", "bed": "field"}


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for neighbour in Neighbours.LADDER:
		for goal in GOALS:
			out.append("%s.%s" % [neighbour, goal])
	out.append(LESSONS)
	for days in STREAKS:
		out.append("streak.%d" % days)
	return out


## The goals one finished match against a neighbour met, as star ids. `entry` is one item of
## Save.finished_matches().
static func match_stars(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var data: Dictionary = entry.get("record", {})
	if not (data.get("start", {}) as Dictionary).is_empty():
		return out  # a puzzle or a lesson
	var seats: Array = data.get("seats", [])
	var bot := _bot_seat(seats)
	if bot < 0 or int(entry.get("winner", -1)) != 1 - bot:
		return out
	var neighbour := str(seats[bot].get("id", ""))
	if not neighbour in Neighbours.LADDER:
		return out
	var me := 1 - bot
	var state := MatchRecord.from_dict(data.duplicate(true)).state_at()
	out.append(neighbour + ".win")
	if state.score[me] - state.score[bot] >= MARGIN:
		out.append(neighbour + ".margin")
	var roses := 0
	for cell in state.config.cell_count():
		if state.kind[cell] == Garden.ROSE and state.owner[cell] == me:
			roses += 1
	if roses >= state.config.stock[Garden.ROSE - 1]:
		out.append(neighbour + ".roses")
	return out


## Adds whatever the saved matches, lessons and streak have earned. Safe to call often.
static func sync() -> void:
	var have := stars()
	var before := have.size()
	for entry in Save.finished_matches():
		var seats: Array = entry.get("record", {}).get("seats", [])
		var bot := _bot_seat(seats)
		if bot < 0 or _all_goals(have, str(seats[bot].get("id", ""))):
			continue  # nothing left to earn there, so no need to replay it
		for id in match_stars(entry):
			if not id in have:
				have.append(id)
	if Save.get_value("lessons", "finished", false) and not LESSONS in have:
		have.append(LESSONS)
	var best := int(Save.get_value("daily", "best", 0))
	for days in STREAKS:
		var id := "streak.%d" % days
		if best >= days and not id in have:
			have.append(id)
	if have.size() != before:
		Save.set_value("rewards", "stars", have)


static func stars() -> Array:
	return (Save.get_value("rewards", "stars", []) as Array).duplicate()


static func count() -> int:
	return stars().size()


static func has_star(id: String) -> bool:
	return id in stars()


## Stars earned and not yet celebrated.
static func unseen() -> Array:
	var shown: Array = Save.get_value("rewards", "shown", [])
	return stars().filter(func(id): return not id in shown)


static func mark_shown(ids: Array) -> void:
	var shown: Array = (Save.get_value("rewards", "shown", []) as Array).duplicate()
	for id in ids:
		if not id in shown:
			shown.append(id)
	Save.set_value("rewards", "shown", shown)


## The first goal against this neighbour still open ("" = all three stars).
static func next_goal(neighbour: String) -> String:
	var have := stars()
	for goal in GOALS:
		if not "%s.%s" % [neighbour, goal] in have:
			return goal
	return ""


static func look(id: String) -> Dictionary:
	for item in LOOKS:
		if item["id"] == id:
			return item
	return {}


## The next look still locked at this many stars, or an empty dictionary.
static func next_look(at: int) -> Dictionary:
	for item in LOOKS:
		if item["stars"] > at:
			return item
	return {}


## The looks that opened when the count rose from `before` to `after`.
static func unlocked_between(before: int, after: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in LOOKS:
		if item["stars"] > before and item["stars"] <= after:
			out.append(item)
	return out


static func worn(kind: String) -> String:
	var id := str(Save.get_value("rewards", kind, DEFAULTS[kind]))
	return id if look(id).get("kind", "") == kind else str(DEFAULTS[kind])


## Puts a look on, if it has been unlocked.
static func wear(id: String) -> bool:
	var item := look(id)
	if item.is_empty() or count() < item["stars"]:
		return false
	Save.set_value("rewards", item["kind"], id)
	return true


static func _bot_seat(seats: Array) -> int:
	if seats.size() != 2:
		return -1
	for i in 2:
		if str(seats[i].get("type", "human")) == "bot":
			return i
	return -1


static func _all_goals(have: Array, neighbour: String) -> bool:
	return GOALS.all(func(goal): return "%s.%s" % [neighbour, goal] in have)
