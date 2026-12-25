## What the almanac says, worked out from the saved history of finished matches (Save) and the
## Daily Garden's streak. No screen code.
##
## Contract with the Daily Garden, Save section "daily":
##   "streak"      int, days in a row up to and including "last_solved"
##   "best"        int, the longest streak so far
##   "last_solved" "YYYY-MM-DD", the phone's local date of the last solved puzzle

const Neighbours := preload("res://neighbours/neighbours.gd")
const RECENT := 8


## {"neighbours": {id: {"won", "lost"}}, "beaten": [id], "friends": {"won", "lost"},
##  "same_phone": int, "total": int, "recent": [match, newest first]}
## A match is {"kind": "neighbour"|"friend"|"same_phone", "id", "won", "you", "them", "record"};
## for "same_phone", "you" is the dark pots and "won" means they won.
static func from_history(history: Array) -> Dictionary:
	var out := {"neighbours": {}, "beaten": [], "friends": {"won": 0, "lost": 0},
		"same_phone": 0, "total": 0, "recent": []}
	for id in Neighbours.LADDER:
		out["neighbours"][id] = {"won": 0, "lost": 0}
	var seen := {}  # friend games, so one is never counted twice
	for i in range(history.size() - 1, -1, -1):
		var entry: Dictionary = history[i]
		var data: Dictionary = entry.get("record", {})
		if not (data.get("start", {}) as Dictionary).is_empty():
			continue  # puzzles and lessons are not matches
		var seats: Array = data.get("seats", [])
		if seats.size() != 2:
			continue
		var types: Array = seats.map(func(seat): return str(seat.get("type", "human")))
		var winner := int(entry.get("winner", 0))
		var kind := "same_phone"
		var me := 0
		var id := ""
		if types.has("bot"):
			kind = "neighbour"
			me = 1 - types.find("bot")
			id = str(seats[types.find("bot")].get("id", ""))
		elif types.has("remote"):
			kind = "friend"
			me = 1 - types.find("remote")
			var meta: Dictionary = data.get("meta", {})
			var key := "%s:%s" % [meta.get("code", i), meta.get("game", 0)]
			if seen.has(key):
				continue
			seen[key] = true
		var won := winner == me
		out["total"] += 1
		if kind == "neighbour":
			if not out["neighbours"].has(id):
				continue
			out["neighbours"][id]["won" if won else "lost"] += 1
			if won and not id in out["beaten"]:
				out["beaten"].append(id)
		elif kind == "friend":
			out["friends"]["won" if won else "lost"] += 1
		else:
			out["same_phone"] += 1
		if out["recent"].size() < RECENT:
			var record := MatchRecord.from_dict(data.duplicate(true))
			var state := record.state_at()
			out["recent"].append({"kind": kind, "id": id, "won": won,
				"you": state.score[me], "them": state.score[1 - me], "record": record})
	return out


## The streak that still stands on `today`: a missed day ends it.
static func streak(today: String, last_solved: String, count: int) -> int:
	if last_solved == today:
		return count
	var day := Time.get_unix_time_from_datetime_string(today)
	if last_solved == Time.get_date_string_from_unix_time(day - 86400):
		return count
	return 0
