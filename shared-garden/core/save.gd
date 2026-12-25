extends Node
## Autoload "Save": everything kept on the phone, in user://save.cfg.
## Each block uses its own section: "settings", "almanac", "daily", "lessons", "online".
## "match" holds the match on this phone that is not finished yet.

const PATH := "user://save.cfg"
const TEMP_PATH := PATH + ".new"
const HISTORY_LIMIT := 500

var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(PATH)  # a missing file just leaves it empty


func get_value(section: String, key: String, default: Variant = null) -> Variant:
	return _cfg.get_value(section, key, default)


func set_value(section: String, key: String, value: Variant) -> void:
	_cfg.set_value(section, key, value)
	# Written beside the old file and then swapped in, so a phone that stops the app half way
	# through a write leaves the old save whole.
	if _cfg.save(TEMP_PATH) == OK:
		DirAccess.rename_absolute(TEMP_PATH, PATH)


## The match screen calls this once per finished match; the almanac reads the history.
func add_finished_match(record: MatchRecord, winner: int) -> void:
	var history: Array = finished_matches()
	history.append({"record": record.to_dict(), "winner": winner, "time": int(Time.get_unix_time_from_system())})
	if history.size() > HISTORY_LIMIT:
		history = history.slice(history.size() - HISTORY_LIMIT)
	set_value("history", "matches", history)


func finished_matches() -> Array:
	return _cfg.get_value("history", "matches", []).duplicate()


## Keeps a match on this phone, so leaving it (the Back button, a closed app) loses nothing.
## Only new games between people and neighbours: puzzles, lessons and friend matches look
## after themselves. A match in which only the computer has planted is not worth keeping, and
## must not push out the one kept before it.
func keep_unfinished(record: MatchRecord) -> void:
	if not record.start.is_empty() or not _a_person_has_planted(record):
		return
	if record.seats.any(func(seat): return seat.get("type", "human") == "remote"):
		return
	set_value("match", "current", record.to_dict())


## The kept match, or null.
func unfinished_match() -> MatchRecord:
	var data: Variant = _cfg.get_value("match", "current", {})
	if not data is Dictionary or data.is_empty():
		return null
	return MatchRecord.from_dict(data.duplicate(true))


## Forgets the kept match if it is this one.
func forget_unfinished(record: MatchRecord) -> void:
	var kept := unfinished_match()
	if kept != null and kept.seats == record.seats and kept.moves == record.moves:
		set_value("match", "current", {})


static func _a_person_has_planted(record: MatchRecord) -> bool:
	var state := record.start_state()
	for move in record.moves:
		if move != Garden.SKIP and record.seats[state.to_move()].get("type", "human") == "human":
			return true
		state.apply(move)
	return false
