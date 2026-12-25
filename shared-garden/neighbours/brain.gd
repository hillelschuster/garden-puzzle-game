class_name NeighbourBrain
extends RefCounted
## Picks a computer neighbour's move. No screen code, safe to run on a thread.
##
## A position is valued as: points so far, plus what every plant that would survive a check
## now could still earn, mine minus the rival's, plus a few likes that give each neighbour
## its style. depth 1 takes the best position, 2 also reads the reply, 3 one planting more.
## The rules come from engine/ only.

## A search that runs longer than this stops and keeps the best move found (phone limit: 2 s).
var time_limit_ms := 1500
var cancelled := false
var rng := RandomNumberGenerator.new()
## Positions valued in the last search.
var positions := 0

var _depth := 1
var _wide := 0      ## depth 2: how many of my best plantings get a reply read
var _deep := 0      ## depth 3: how many of those are read one planting further
var _replies := 0   ## depth 3: how many replies are followed for each
var _own := 1.0     ## weight of my points
var _rival := 1.0   ## weight of the rival's points
var _noise := 0.0   ## random points added to each choice
var _blunder := 0.0 ## chance of planting anywhere it would not wither at once
var _rose := 0.0    ## liking for my living roses
var _hive := 0.0    ## liking for my hives
var _mint := 0.0    ## liking for my mint
var _shade := 0.0   ## liking for my sunflowers beside rival roses and sunflowers
var _safety := 0.0  ## how much less a plant counts while the rival can still reach it

var _me := 0
var _deadline := 0


func _init(profile: Dictionary = {}) -> void:
	_depth = profile.get("depth", 1)
	_wide = profile.get("wide", 0)
	_deep = profile.get("deep", 0)
	_replies = profile.get("replies", 0)
	_own = profile.get("own", 1.0)
	_rival = profile.get("rival", 1.0)
	_noise = profile.get("noise", 0.0)
	_blunder = profile.get("blunder", 0.0)
	_rose = profile.get("rose", 0.0)
	_hive = profile.get("hive", 0.0)
	_mint = profile.get("mint", 0.0)
	_shade = profile.get("shade", 0.0)
	_safety = profile.get("safety", 0.0)
	rng.randomize()


## A legal move for the gardener to move in `state`. The state is not changed.
func choose(state: GardenState) -> int:
	_me = state.to_move()
	_deadline = Time.get_ticks_msec() + time_limit_ms
	positions = 0
	var moves := _candidates(state)
	if moves.size() == 1:
		return moves[0]
	if _blunder > 0.0 and rng.randf() < _blunder:
		return _any_surviving(state, moves)

	# Every planting on its own.
	var values := PackedFloat64Array()
	for m in moves:
		values.append(_value(_after(state, m)) + _noise * rng.randf() + 0.000001 * rng.randf())
	var order := _best_first(values)
	if _depth <= 1:
		return moves[order[0]]

	# The best of them again, each with the other side's best answer.
	var picks: Array[int] = []
	var picked_values := PackedFloat64Array()
	var replies: Array[PackedInt32Array] = []
	for i in mini(_wide, moves.size()):
		if i > 0 and _out_of_time():
			break
		var m := moves[order[i]]
		var child := _after(state, m)
		var best_replies := PackedInt32Array()
		var value := values[order[i]]
		if not child.is_over():
			var answers := _candidates(child)
			var mine := child.to_move() == _me
			var direction := 1.0 if mine else -1.0
			var answer_values := PackedFloat64Array()
			for a in answers:
				answer_values.append(direction * _value(_after(child, a)))
			var answer_order := _best_first(answer_values)
			value = direction * answer_values[answer_order[0]] \
				+ _noise * rng.randf() + 0.001 * values[order[i]]
			for r in mini(_replies, answers.size()):
				best_replies.append(answers[answer_order[r]])
		picks.append(m)
		picked_values.append(value)
		replies.append(best_replies)
	var picked_order := _best_first(picked_values)
	if _depth == 2:
		return picks[picked_order[0]]

	# The best of those, one planting further. Branches that cannot win are cut.
	var best := -INF
	var best_move := picks[picked_order[0]]
	for i in mini(_deep, picks.size()):
		if _out_of_time():
			break
		var p := picked_order[i]
		var child := _after(state, picks[p])
		var value := picked_values[p]
		if not child.is_over():
			var rival_answers := child.to_move() != _me
			var tie := 0.001 * picked_values[p]
			value = INF if rival_answers else -INF
			for reply in replies[p]:
				var leaf := _follow_up(_after(child, reply), rival_answers, value)
				value = minf(value, leaf) if rival_answers else maxf(value, leaf)
				if rival_answers and value + tie <= best:
					break
			value += tie
		if value > best and not _out_of_time():
			best = value
			best_move = picks[p]
	return best_move


## Best value the gardener to move in `state` can reach with one planting. `bound` is what the
## level above already has, used to stop early.
func _follow_up(state: GardenState, above_is_rival: bool, bound: float) -> float:
	if state.is_over():
		return _value(state)
	var mine := state.to_move() == _me
	var best := -INF if mine else INF
	for m in _candidates(state):
		var v := _value(_after(state, m))
		best = maxf(best, v) if mine else minf(best, v)
		if mine and above_is_rival and best >= bound:
			break
		if not mine and not above_is_rival and best <= bound:
			break
		if _out_of_time():
			break
	return best


func _out_of_time() -> bool:
	return cancelled or Time.get_ticks_msec() > _deadline


func _after(state: GardenState, move: int) -> GardenState:
	var next := state.clone()
	next.apply(move)
	return next


## Indexes of `values`, highest first.
func _best_first(values: PackedFloat64Array) -> Array[int]:
	var order: Array[int] = []
	order.assign(range(values.size()))
	order.sort_custom(func(a, b): return values[a] > values[b])
	return order


## Legal moves, with one saving: free plots far from every plant are alike, so only one of
## each sort (corner, edge, inside) is kept.
func _candidates(state: GardenState) -> PackedInt32Array:
	var size := state.config.size
	var cells := state.config.cell_count()
	var planted := PackedInt32Array()
	for c in cells:
		if state.kind[c] != Garden.EMPTY and state.kind[c] != Garden.POND:
			planted.append(c)
	var keep := PackedInt32Array()
	var lonely: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for c in cells:
		if state.kind[c] != Garden.EMPTY:
			continue
		@warning_ignore("integer_division")
		var row := c / size
		var column := c % size
		var near := state.compost[c] == 1
		if not near:
			for other in planted:
				@warning_ignore("integer_division")
				var distance := absi(other / size - row) + absi(other % size - column)
				if distance <= 2:
					near = true
					break
		if near:
			keep.append(c)
		else:
			var edges := int(row == 0 or row == size - 1) + int(column == 0 or column == size - 1)
			lonely[edges].append(c)
	for group in lonely:
		if not group.is_empty():
			keep.append(group[rng.randi() % group.size()])

	var moves := PackedInt32Array()
	var player := state.to_move()
	for plant in Garden.PLANTS:
		if state.seeds_left(player, plant) == 0:
			continue
		for c in keep:
			moves.append(Garden.move(plant, c, cells))
	if moves.is_empty():
		moves.append(Garden.SKIP)
	return moves


func _any_surviving(state: GardenState, moves: PackedInt32Array) -> int:
	var safe := PackedInt32Array()
	for m in moves:
		if m == Garden.SKIP:
			continue
		var cell := Garden.move_cell(m, state.config.cell_count())
		if not _withers_at_once(state, m, cell):
			safe.append(m)
	var pool := safe if not safe.is_empty() else moves
	return pool[rng.randi() % pool.size()]


## True if the plant in `cell` would be gone at the end of this season.
func _withers_at_once(state: GardenState, move: int, cell: int) -> bool:
	var next := _after(state, move)
	if next.season != state.season:
		return next.kind[cell] == Garden.EMPTY  # that was the last planting: it has turned
	for dead in next.forecast().all_withered():
		if dead["cell"] == cell:
			return true
	return false


## How good the position is for the gardener this search is for.
func _value(state: GardenState) -> float:
	positions += 1
	if state.is_over():
		var lead := float(state.score[_me] - state.score[1 - _me]) + (0.5 if _me == 0 else -0.5)
		return lead * 10.0 + (100.0 if lead > 0.0 else -100.0)
	# The engine's own end of season, without building a report: this runs thousands of times.
	var next := state.resolved()
	var config := state.config
	var remaining := config.seasons - state.season
	var mine := float(state.score[_me])
	var theirs := float(state.score[1 - _me])
	var liking := 0.0
	for c in config.cell_count():
		var kind := next.kind[c]
		if kind == Garden.EMPTY or kind == Garden.POND:
			continue
		var owner := next.owner[c]
		var worth := float(config.points[kind - 1] * remaining)
		if _safety > 0.0 and worth > 0.0 and _within_reach(next, c, kind, 1 - owner):
			worth *= 1.0 - _safety
		if owner == _me:
			mine += worth
			if kind == Garden.ROSE:
				liking += _rose * remaining
			elif kind == Garden.HIVE:
				liking += _hive * remaining
			elif kind == Garden.MINT:
				liking += _mint
		else:
			theirs += worth
	if _shade > 0.0:
		for c in config.cell_count():
			if state.kind[c] == Garden.SUNFLOWER and state.owner[c] == _me:
				for t in config.neighbours(c):
					var kind := state.kind[t]
					if state.owner[t] == 1 - _me and (kind == Garden.ROSE or kind == Garden.SUNFLOWER):
						liking += _shade * remaining
	return _own * mine - _rival * theirs + liking


## True if `foe` still has the seed that harms this plant and a free plot beside it.
func _within_reach(state: GardenState, cell: int, kind: int, foe: int) -> bool:
	var harm := 0
	if kind == Garden.LETTUCE:
		harm = Garden.MINT
	elif kind == Garden.ROSE or kind == Garden.SUNFLOWER:
		harm = Garden.SUNFLOWER
	if harm == 0 or state.seeds_left(foe, harm) == 0:
		return false
	for t in state.config.neighbours(cell):
		if state.kind[t] == Garden.EMPTY:
			return true
	return false
