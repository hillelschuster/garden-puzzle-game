extends RefCounted
## When each part of a season turn happens, worked out from a SeasonReport. Only times here:
## no nodes and no rules. Phases with nothing to show take no time.

const ORDER: Array[StringName] = [&"intro", &"mint", &"shade", &"sunflowers", &"wither", &"score", &"hold"]
const FLIGHT := 0.55   ## seconds a score takes to rise from its plant and reach its tally
const STAGGER := 0.5   ## the last score leaves this long after the first
const SEASON_PITCH := [1.0, 1.125, 0.89, 0.75]  ## the chime sits lower as the year goes on

var total := 0.0
var landings: Array[Dictionary] = []  ## {depart, arrive, cell, player, plant, points}, in order
var cues: Array[Dictionary] = []      ## {at, event, pitch}, in order of time
var _begin := {}
var _length := {}


func _init(report: SeasonReport) -> void:
	_add(&"intro", 0.28)
	_add(&"mint", 0.0 if report.spreads.is_empty() else 0.6)
	_add(&"shade", 0.35 if report.shade_at_start.has(1) else 0.0)
	_add(&"sunflowers", 0.0 if report.withered_sunflowers.is_empty() else 0.4)
	var quiet := 0.35 if report.withered_sunflowers.is_empty() else 0.0
	_add(&"wither", quiet if report.withered.is_empty() else 0.65)
	_add(&"score", 0.0 if report.scored.is_empty() else 0.9)
	_add(&"hold", 0.2)
	_plan_landings(report)
	_plan_cues(report)


func begin(phase: StringName) -> float:
	return _begin[phase]


func length(phase: StringName) -> float:
	return _length[phase]


func end(phase: StringName) -> float:
	return begin(phase) + length(phase)


func during(phase: StringName, time: float) -> bool:
	return time >= begin(phase) and time < end(phase)


## 0 before the phase, 1 after it.
func progress(phase: StringName, time: float) -> float:
	if length(phase) <= 0.0:
		return 1.0 if time >= begin(phase) else 0.0
	return clampf((time - begin(phase)) / length(phase), 0.0, 1.0)


## Points that have reached each gardener's tally by this time.
func landed(time: float) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0])
	for landing in landings:
		if landing["arrive"] <= time:
			out[landing["player"]] += landing["points"]
	return out


func _add(phase: StringName, seconds: float) -> void:
	_begin[phase] = total
	_length[phase] = seconds
	total += seconds


func _plan_landings(report: SeasonReport) -> void:
	var count := report.scored.size()
	for i in count:
		var depart := begin(&"score") + STAGGER * i / maxf(1.0, count - 1.0)
		var entry := report.scored[i].duplicate()
		entry["depart"] = depart
		entry["arrive"] = depart + FLIGHT
		landings.append(entry)


func _plan_cues(report: SeasonReport) -> void:
	_cue(0.0, &"season", SEASON_PITCH[report.season % 4])
	if not report.spreads.is_empty():
		_cue(begin(&"mint"), &"mint")
	if length(&"shade") > 0.0:
		_cue(begin(&"shade"), &"shade")
	if not report.withered_sunflowers.is_empty():
		_cue(begin(&"sunflowers"), &"wither")
	if not report.withered.is_empty():
		_cue(begin(&"wither"), &"wither")
	if not report.scored.is_empty():
		_cue(begin(&"score"), &"bloom")
		# A rose only scores with a hive near it, so the bees come with it.
		if report.scored.any(func(s): return s["plant"] == Garden.ROSE):
			_cue(begin(&"score") + 0.12, &"bee")
		var last := -1.0
		var step := 0
		for landing in landings:
			var at: float = landing["arrive"]
			if at - last < 0.09:
				continue
			_cue(at, &"score", 1.0 + 0.06 * step)
			last = at
			step += 1
	cues.sort_custom(func(a, b): return a["at"] < b["at"])


func _cue(at: float, event: StringName, pitch: float = 1.0) -> void:
	cues.append({"at": at, "event": event, "pitch": pitch})
