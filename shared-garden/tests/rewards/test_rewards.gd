extends TestCase
## Stars, looks and the moment that shows them.

const Rewards := preload("res://rewards/rewards.gd")
const Looks := preload("res://rewards/looks.gd")
const Moment := preload("res://rewards/moment.gd")

const ME := {"type": "human"}
const BOT := {"type": "bot", "id": "beginner"}
## Whole matches found with the reference rules: scores and roses are in the test that uses them.
const CLOSE_ROSES := [208, 100, 125, 166, 157, 29, 267, 121, 137, 286, 178, 15, 47, 46, 224, 234, 13, 163,
	87, 257, 74, 1, 54, 58]
const WIDE_BARE := [70, 34, 139, 64, 282, 261, 144, 202, 123, 69, 32, 170, 10, 213, 238, 275, 0, 272, 185,
	88, 129, 97, 26, 158]
const SECOND_WIDE := [201, 225, 22, 144, 290, 282, 235, 272, 238, 93, 152, 114, 89, 68, 164, 23, 49, 50,
	287, 20, 174, 130, 25, 168]

var _save: PackedByteArray
var _host: Control


func test_a_clean_phone_has_no_stars_and_plain_looks() -> void:
	_fresh()
	Rewards.sync()
	check_eq(Rewards.count(), 0, "no stars")
	check_eq(Rewards.all_ids().size(), 20, "twenty to earn")
	check_eq(Rewards.worn("pot"), "plain", "plain pots")
	check_eq(Rewards.worn("bed"), "field", "classic garden")
	check(not Rewards.wear("gold"), "a locked look cannot be worn")
	check_eq(Rewards.worn("pot"), "plain", "still plain")
	_restore()


func test_every_look_can_be_reached() -> void:
	for item in Rewards.LOOKS:
		check(item["stars"] <= Rewards.all_ids().size(), "%s needs too many stars" % item["id"])


func test_each_goal_is_read_from_the_finished_match() -> void:
	check_eq(Rewards.match_stars(_entry([ME, BOT], CLOSE_ROSES)), ["beginner.win", "beginner.roses"],
		"32 to 30 with both roses alive")
	check_eq(Rewards.match_stars(_entry([ME, BOT], WIDE_BARE)), ["beginner.win", "beginner.margin"],
		"20 to 15 with one rose")
	check_eq(Rewards.match_stars(_entry([BOT, ME], WIDE_BARE)), [], "a lost match earns nothing")
	check_eq(Rewards.match_stars(_entry([BOT, ME], SECOND_WIDE)), ["beginner.win", "beginner.margin"],
		"going second")
	check_eq(Rewards.match_stars(_entry([ME, ME], WIDE_BARE)), [], "two people earn nothing")
	var puzzle := _entry([ME, BOT], WIDE_BARE)
	puzzle["record"]["start"] = {"cells": ""}
	check_eq(Rewards.match_stars(puzzle), [], "nor does a puzzle")


func test_stars_are_kept_for_good() -> void:
	_fresh()
	Save.set_value("history", "matches", [_entry([ME, BOT], WIDE_BARE)])
	Save.set_value("lessons", "finished", true)
	Save.set_value("daily", "best", 7)
	Rewards.sync()
	Rewards.sync()
	check_eq(Rewards.count(), 5, "two for the match, one for the lessons, two for the streak")
	Save.set_value("history", "matches", [])
	Save.set_value("lessons", "finished", false)
	Rewards.sync()
	check_eq(Rewards.count(), 5, "nothing is taken away")
	check(Rewards.wear("blossom"), "five stars open the blossom rim")
	# As after closing and opening the app.
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)
	check_eq(Rewards.count(), 5, "stars survive a restart")
	check_eq(Rewards.worn("pot"), "blossom", "so does the look in use")
	_restore()


func test_new_stars_are_celebrated_once() -> void:
	_fresh()
	Save.set_value("lessons", "finished", true)
	_open_app()
	await _frames(3)
	var moment: Node = App.current_screen.get_node_or_null("Moment")
	check(moment != null, "the home screen shows the new star")
	if moment != null:
		check_eq(moment.ids, ["lessons"], "for the lessons")
		check_eq(moment.look.get("id"), "gold", "and the look it opens")
		moment.use_button.pressed.emit()
		check_eq(Rewards.worn("pot"), "gold", "put on from there")
		moment.continue_button.pressed.emit()
	await _frames(3)
	App.goto("collection")
	await _frames(3)
	App.goto("home")
	await _frames(3)
	check(App.current_screen.get_node_or_null("Moment") == null, "not a second time")
	_close_app()
	_restore()


func test_the_trim_is_for_people_only() -> void:
	Looks.dress([BOT, ME])
	check_eq(Looks.trimmed, [false, true] as Array[bool], "only your pots")
	Looks.dress([ME, ME])
	check_eq(Looks.trimmed, [false, false] as Array[bool], "two at one phone: dark and light only")
	Looks.dress([ME, BOT])
	check_eq(Looks.trimmed, [true, false] as Array[bool], "you, going first")
	Looks.dress([])
	check_eq(Looks.trimmed, [false, false] as Array[bool], "none")


func test_the_collection_fits_and_wears_what_is_open() -> void:
	_fresh()
	Save.set_value("rewards", "stars", Rewards.all_ids())
	Save.set_value("rewards", "shown", Rewards.all_ids())
	_open_app()
	App.goto("collection")
	await _frames(3)
	var screen: Node = App.current_screen
	check_eq(screen.tiles.size(), Rewards.LOOKS.size(), "every look is listed")
	for item in Rewards.LOOKS:
		screen.tiles[item["id"]].pressed.emit()
		await _frames(1)
		check_eq(Rewards.worn(item["kind"]), item["id"], "worn")
	var width: float = screen.size.x
	for id in screen.tiles:
		check(screen.tiles[id].get_global_rect().end.x <= width + 1.0, "%s fits across" % id)
	# A match with a lit garden and trimmed pots draws without error.
	App.goto("match", {"seats": [ME, ME]})
	await _frames(5)
	_close_app()
	_restore()


## The whole celebration, at its fullest, inside a small phone.
func test_the_moment_fits_a_small_phone() -> void:
	_fresh()
	_open_app(Vector2(390, 750))
	await _frames(3)
	var moment := Moment.show_for(App.current_screen, Rewards.all_ids().slice(0, 6), 0)
	await _frames(4)
	var frame := _host.get_global_rect().grow(1.0)
	for node in moment.find_children("*", "Control", true, false):
		check(frame.encloses(node.get_global_rect()), "%s %s is at %s" % [node.get_class(), node.name, node.get_global_rect()])
	_close_app()
	_restore()


## A finished match as the history keeps it.
func _entry(seats: Array, moves: Array) -> Dictionary:
	var record := MatchRecord.new()
	record.seats = seats.duplicate(true)
	record.moves = PackedInt32Array(moves)
	var state := record.state_at()
	check(state.is_over(), "the sample match is a whole one")
	return {"record": record.to_dict(), "winner": state.winner()}


func _fresh() -> void:
	_save = FileAccess.get_file_as_bytes(Save.PATH)
	for section in ["rewards", "history", "lessons", "daily", "match"]:
		if Save._cfg.has_section(section):
			Save._cfg.erase_section(section)
	Save.set_value("history", "matches", [])


func _restore() -> void:
	var file := FileAccess.open(Save.PATH, FileAccess.WRITE)
	file.store_buffer(_save)
	file.close()
	Save._cfg.clear()
	Save._cfg.load(Save.PATH)


func _open_app(size := Vector2(390, 844)) -> void:
	_host = Control.new()
	_host.size = size
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null
	App.goto("home")


func _close_app() -> void:
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
