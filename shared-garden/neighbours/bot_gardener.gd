extends Gardener
## A computer neighbour's seat. It thinks on a thread, so the screen keeps moving.

## A move never arrives faster than this, so that the player can follow the game.
const MIN_THINK_MS := 500

var brain: NeighbourBrain
var _thread: Thread
var _asked_at := 0


func _ready() -> void:
	set_process(false)


func request_move(state: GardenState) -> void:
	cancel()
	brain.cancelled = false
	var own := state.clone()
	# The thread gets its own config, with its tables already built.
	own.config = GardenConfig.from_dict(state.config.to_dict())
	own.config.neighbours(0)
	_asked_at = Time.get_ticks_msec()
	_thread = Thread.new()
	_thread.start(brain.choose.bind(own))
	set_process(true)


func _process(_delta: float) -> void:
	if _thread == null or _thread.is_alive() or Time.get_ticks_msec() - _asked_at < MIN_THINK_MS:
		return
	var move: int = _thread.wait_to_finish()
	_thread = null
	set_process(false)
	move_chosen.emit(move)


func cancel() -> void:
	if _thread != null:
		brain.cancelled = true
		_thread.wait_to_finish()
		_thread = null
	set_process(false)


func _exit_tree() -> void:
	cancel()
