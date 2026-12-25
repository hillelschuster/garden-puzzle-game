class_name MatchRecord
extends RefCounted
## A whole match as data: where it started, who sits where, and the moves.
## Replay, online play, the daily puzzle and saves all pass this around.

const VERSION := 1

var config := GardenConfig.new()
var start: Dictionary = {}     ## GardenState.to_dict() for a puzzle or lesson; empty = a new game
var seats: Array = [{"type": "human"}, {"type": "human"}]  ## index = player, see Gardeners.create
var moves := PackedInt32Array()
var meta: Dictionary = {}      ## free for the block that made the match (mode, date, match code...)


func start_state() -> GardenState:
	return GardenState.from_dict(start) if not start.is_empty() else GardenState.new_game(config)


## The position after the first `count` moves (-1 = all of them).
func state_at(count: int = -1) -> GardenState:
	var s := start_state()
	var n := moves.size() if count < 0 else mini(count, moves.size())
	for i in n:
		s.apply(moves[i])
	return s


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "config": config.to_dict(), "start": start,
		"seats": seats, "moves": Array(moves), "meta": meta,
	}


static func from_dict(d: Dictionary) -> MatchRecord:
	var r := MatchRecord.new()
	r.config = GardenConfig.from_dict(d.get("config", {}))
	r.start = d.get("start", {})
	r.seats = d.get("seats", r.seats)
	for m in d.get("moves", []):
		r.moves.append(int(m))
	r.meta = d.get("meta", {})
	return r


func to_json() -> String:
	return JSON.stringify(to_dict())


static func from_json(text: String) -> MatchRecord:
	var data: Variant = JSON.parse_string(text)
	return from_dict(data) if data is Dictionary else null
