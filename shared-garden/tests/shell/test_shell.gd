extends TestCase
## The menus: every part is reachable from home, the almanac counts right and survives a
## restart, the settings are kept, and one translation file is enough for a language.

const Stats := preload("res://shell/almanac_stats.gd")
const Ui := preload("res://shell/ui.gd")
const Rewards := preload("res://rewards/rewards.gd")
const Neighbours := preload("res://neighbours/neighbours.gd")

var _host: Control


func test_every_part_is_reachable_from_home() -> void:
	var kept: Variant = Save.get_value("match", "current", {})
	Save.set_value("match", "current", {})
	_open_app()
	var parts := {"play_neighbour": "new_match", "play_same_phone": "match", "friends": "friends",
		"daily": "daily", "lessons": "lessons", "almanac": "almanac", "settings": "settings"}
	for key in parts:
		App.goto("home")
		await _frames(3)
		check(not App.current_screen.buttons.has("continue_match"), "nothing to continue")
		App.current_screen.buttons[key].pressed.emit()
		await _frames(3)
		check_eq(App.current, parts[key], key)
	_close_app()
	Save.set_value("match", "current", kept)


func test_a_new_player_is_offered_the_lessons_first() -> void:
	var kept: Variant = Save.get_value("match", "current", {})
	var history: Array = Save.finished_matches()
	var done: Variant = Save.get_value("lessons", "finished", false)
	Save.set_value("match", "current", {})
	Save.set_value("history", "matches", [])
	Save.set_value("lessons", "finished", false)
	_open_app()
	App.goto("home")
	await _frames(3)
	var first: Button = App.current_screen.buttons["lessons"]
	check_eq(first.theme_type_variation, &"PrimaryButton", "lessons lead")
	check(first.get_global_rect().position.y < App.current_screen.buttons["play_neighbour"].get_global_rect().position.y,
		"and come first")
	Save.set_value("lessons", "finished", true)
	App.goto("new_match")
	await _frames(3)
	App.goto("home")
	await _frames(3)
	check_eq(App.current_screen.buttons["play_neighbour"].theme_type_variation, &"PrimaryButton",
		"then playing leads")
	_close_app()
	Save.set_value("lessons", "finished", done)
	Save.set_value("history", "matches", history)
	Save.set_value("match", "current", kept)


func test_the_ladder_seats_whoever_plants_first() -> void:
	var before: Variant = Save.get_value("shell", "you_first", true)
	Save.set_value("shell", "you_first", true)
	var kept: Variant = Save.get_value("match", "current", {})
	Save.set_value("match", "current", {})  # else a new match asks before it starts
	_open_app()
	App.goto("new_match")
	await _frames(3)
	var screen: Node = App.current_screen
	check_eq(screen.cards.size(), 5, "five neighbours")
	check_eq(screen.seats_against("old_hand")[1], {"type": "bot", "id": "old_hand"}, "you first")
	screen.they_first.button_pressed = true
	check_eq(screen.seats_against("old_hand")[0], {"type": "bot", "id": "old_hand"}, "they first")
	check_eq(Save.get_value("shell", "you_first", true), false, "the choice is kept")
	screen.cards["rose_grower"].pressed.emit()
	await _frames(3)
	check_eq(App.current, "match", "a match starts")
	check_eq(App.current_screen.controller.record.seats[0].get("id"), "rose_grower", "against them")
	_close_app()
	Save.set_value("shell", "you_first", before)
	Save.set_value("match", "current", kept)


## The next neighbour to beat (the first without all three stars) has the gilded edge.
func test_the_next_neighbour_is_gilded() -> void:
	_open_app()
	App.goto("new_match")
	await _frames(3)
	var have: Array = Rewards.stars()
	var next := ""
	for id in Neighbours.LADDER:
		for goal in Rewards.GOALS:
			if next.is_empty() and not "%s.%s" % [id, goal] in have:
				next = id
	for id in App.current_screen.cards:
		var style: Ui.Card = App.current_screen.cards[id].get_theme_stylebox("normal")
		check_eq(style.edge == Ui.GOLD_EDGE, id == next, "gilded: " + id)
	_close_app()


func test_the_almanac_counts_matches() -> void:
	var bot := {"type": "bot", "id": "beginner"}
	var me := {"type": "human"}
	var friend := {"type": "remote", "code": "ABC234", "game": 0}
	var friend_game := _entry([me, friend], 0, {"code": "ABC234", "game": 0})
	var puzzle := _entry([me, bot], 0)
	puzzle["record"]["start"] = {"cells": ""}
	var stats := Stats.from_history([
		_entry([me, bot], 0), _entry([bot, me], 0), _entry([bot, me], 1),
		friend_game, friend_game, _entry([me, me], 1), puzzle])
	check_eq(stats["neighbours"]["beginner"], {"won": 2, "lost": 1}, "against the beginner")
	check_eq(stats["beaten"], ["beginner"], "beaten once, listed once")
	check_eq(stats["friends"], {"won": 1, "lost": 0}, "a friend game counts once")
	check_eq(stats["same_phone"], 1, "same phone")
	check_eq(stats["total"], 5, "puzzles are not matches")
	check_eq(stats["recent"][0]["kind"], "same_phone", "newest first")


func test_the_streak_ends_after_a_missed_day() -> void:
	check_eq(Stats.streak("2027-01-01", "2027-01-01", 4), 4, "solved today")
	check_eq(Stats.streak("2027-01-01", "2026-12-31", 4), 4, "solved yesterday")
	check_eq(Stats.streak("2027-01-01", "2026-12-30", 4), 0, "a day missed")
	check_eq(Stats.streak("2027-01-01", "", 0), 0, "never solved")


func test_the_almanac_survives_a_restart() -> void:
	var before: Array = Save.finished_matches()
	Save.set_value("history", "matches", [])
	var record := MatchRecord.new()
	record.seats = [{"type": "human"}, {"type": "bot", "id": "shade_maker"}]
	for i in 24:
		record.moves.append(record.state_at().legal_moves()[0])
	Save.add_finished_match(record, 0)
	# What a freshly started app reads from the phone.
	var restarted: Node = load("res://core/save.gd").new()
	add_child(restarted)
	var stats := Stats.from_history(restarted.finished_matches())
	check_eq(stats["beaten"], ["shade_maker"], "still beaten")
	check_eq(stats["recent"].size(), 1, "still listed")
	restarted.queue_free()
	_open_app()
	App.goto("almanac")
	await _frames(3)
	check_eq(App.current_screen.recent_buttons.size(), 1, "one recent match")
	App.current_screen.recent_buttons[0].pressed.emit()
	await _frames(3)
	check_eq(App.current, "result", "a recent match opens")
	_close_app()
	Save.set_value("history", "matches", before)


func test_settings_are_saved() -> void:
	var before := {}
	for key in ["sound", "vibration", "reduced_motion"]:
		before[key] = Save.get_value("settings", key, key != "reduced_motion")
		Save.set_value("settings", key, key != "reduced_motion")
	_open_app()
	App.goto("settings")
	await _frames(3)
	var toggles: Dictionary = App.current_screen.toggles
	for key in before:
		var was: bool = toggles[key].button_pressed
		check_eq(was, key != "reduced_motion", key + " shows what is saved")
		toggles[key].button_pressed = not was
		check_eq(Save.get_value("settings", key), not was, key + " is saved")
		Save.set_value("settings", key, before[key])
	_close_app()


func test_one_file_translates_the_app() -> void:
	DirAccess.make_dir_recursive_absolute("res://text/xx")
	var file := FileAccess.open("res://text/xx/all.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"shell.settings": "Sdrawkcab"}))
	file.close()
	Strings.load_language("xx")
	check_eq(Strings.t("shell.settings"), "Sdrawkcab", "translated")
	check_eq(Strings.t("shell.sound"), "Sound", "the rest stays in English")
	DirAccess.remove_absolute("res://text/xx/all.json")
	DirAccess.remove_absolute("res://text/xx")
	Strings.load_language("en")
	check_eq(Strings.t("shell.settings"), "Settings", "back")


func test_every_menu_word_exists() -> void:
	var pattern := RegEx.create_from_string('"shell\\.([a-z_]*[a-z])"')
	for file in DirAccess.get_files_at("res://shell"):
		if not file.ends_with(".gd"):
			continue
		for found in pattern.search_all(FileAccess.get_file_as_string("res://shell/" + file)):
			check(Strings.has("shell." + found.get_string(1)), "missing shell." + found.get_string(1))
	# Keys put together in code, which the search above cannot see.
	for key in ["almanac", "settings", "sound", "vibration", "reduced_motion", "sound_note",
			"vibration_note", "reduced_motion_note", "continue_match", "play_neighbour",
			"play_same_phone", "friends", "daily", "lessons", "new_here", "won_neighbour", "lost_neighbour",
			"won_friend", "lost_friend"]:
		check(Strings.has("shell." + key), "missing shell." + key)
	for id in load("res://neighbours/neighbours.gd").LADDER:
		check(Strings.has("neighbours.%s_about" % id), "no line about " + id)


func _entry(seats: Array, winner: int, meta: Dictionary = {}) -> Dictionary:
	var record := MatchRecord.new()
	record.seats = seats
	record.meta = meta
	return {"record": record.to_dict(), "winner": winner, "time": 0}


func _open_app() -> void:
	_host = Control.new()
	_host.size = Vector2(390, 844)
	add_child(_host)
	App.host = _host
	App.current = ""
	App.current_screen = null


func _close_app() -> void:
	App.host = null
	App.current = ""
	App.current_screen = null
	_host.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
