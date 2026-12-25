extends RefCounted
## What this phone remembers about the daily puzzle, and the streak that follows from it.
## Kept in Save, section "daily".
##
##   "results"     {"<day>": {"tries": n, "solved": bool, "moves": [the winning moves]}}
##   "streak"      days in a row up to and including "last_solved"  }  read by the almanac,
##   "best"        the longest streak so far                        }  see INTERFACES.md
##   "last_solved" "YYYY-MM-DD", local date of the last solved day  }


static func results() -> Dictionary:
	return Save.get_value("daily", "results", {}).duplicate(true)


static func of(day: int) -> Dictionary:
	return results().get(str(day), {"tries": 0, "solved": false, "moves": []})


## One finished try. A day that is already solved stays as it was.
static func record_try(day: int, won: bool, moves: Array) -> Dictionary:
	var all := results()
	var entry: Dictionary = of(day)
	if entry["solved"]:
		return entry
	entry["tries"] = int(entry["tries"]) + 1
	entry["solved"] = won
	entry["moves"] = moves.duplicate() if won else []
	all[str(day)] = entry
	Save.set_value("daily", "results", all)
	if won:
		_record_streak(all, day)
	return entry


## Days in a row solved, ending today, or yesterday while today is still open.
static func streak(all: Dictionary, day: int) -> int:
	var at := day if _solved(all, day) else day - 1
	var days := 0
	while _solved(all, at):
		days += 1
		at -= 1
	return days


## "YYYY-MM-DD" of a day number.
static func date_of(day: int) -> String:
	return Time.get_date_string_from_unix_time(day * 86400)


static func _record_streak(all: Dictionary, day: int) -> void:
	var days := streak(all, day)
	# A clock set back must not move the almanac's record to an earlier date.
	if date_of(day) >= str(Save.get_value("daily", "last_solved", "")):
		Save.set_value("daily", "streak", days)
		Save.set_value("daily", "last_solved", date_of(day))
	Save.set_value("daily", "best", maxi(days, int(Save.get_value("daily", "best", 0))))


static func _solved(all: Dictionary, day: int) -> bool:
	return bool(all.get(str(day), {}).get("solved", false))
