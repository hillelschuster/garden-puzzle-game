extends Node
## Autoload "Save": everything kept on the phone, in user://save.cfg.
## Each block uses its own section: "settings", "almanac", "daily", "lessons", "online".

const PATH := "user://save.cfg"
const HISTORY_LIMIT := 500

var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(PATH)  # a missing file just leaves it empty


func get_value(section: String, key: String, default: Variant = null) -> Variant:
	return _cfg.get_value(section, key, default)


func set_value(section: String, key: String, value: Variant) -> void:
	_cfg.set_value(section, key, value)
	_cfg.save(PATH)


## The match screen calls this once per finished match; the almanac reads the history.
func add_finished_match(record: MatchRecord, winner: int) -> void:
	var history: Array = finished_matches()
	history.append({"record": record.to_dict(), "winner": winner, "time": int(Time.get_unix_time_from_system())})
	if history.size() > HISTORY_LIMIT:
		history = history.slice(history.size() - HISTORY_LIMIT)
	set_value("history", "matches", history)


func finished_matches() -> Array:
	return _cfg.get_value("history", "matches", []).duplicate()
