extends RefCounted
## Which puzzle belongs to a day, and the position it starts from. No screen code.
##
## A puzzle is the last season of a match in which the neighbour has already planted: the three
## plantings left are all yours (you are player 0), and you win if you finish ahead. A tie is
## not a win. The 365 positions are in puzzles.gd and repeat after a year.

const Puzzles := preload("res://daily/puzzles.gd")
const PLANTINGS := 3
## The day puzzle number 1 belongs to.
const FIRST_DAY := {"year": 2026, "month": 12, "day": 25}


## Days since 1 January 1970 for a calendar date ({year, month, day}).
static func day_of(date: Dictionary) -> int:
	@warning_ignore("integer_division")
	return int(Time.get_unix_time_from_datetime_dict(
		{"year": date["year"], "month": date["month"], "day": date["day"]})) / 86400


## Today by the phone's own calendar, so a new puzzle arrives at local midnight.
static func today() -> int:
	return day_of(Time.get_date_dict_from_system())


## 1 on the first day; a phone with its clock set earlier also gets number 1.
static func number_of(day: int) -> int:
	return maxi(1, day - day_of(FIRST_DAY) + 1)


static func count() -> int:
	return Puzzles.LINES.size()


static func line(number: int) -> String:
	return Puzzles.LINES[posmod(number - 1, count())]


## The position before your first planting.
static func start(number: int) -> GardenState:
	var parts := line(number).split("|")
	var stock: Array = []
	for i in 12:
		stock.append(parts[2].substr(i, 1).to_int() if i < 6 else 0)
	var score := parts[3].split(",")
	return GardenState.from_dict({
		"config": {"turn_order": ["AAA"], "first_bonus": 0},
		"cells": parts[0],
		"protected": Array(parts[1].split(",", false)).map(func(c): return c.to_int()),
		"stock": stock,
		"score": [score[0].to_int(), score[1].to_int()],
		"season": 3,
	})


## One winning way, as moves. It exists to prove the puzzle can be solved.
static func solution(number: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for move in line(number).split("|")[4].split(","):
		out.append(move.to_int())
	return out


## How many sets of three plantings win.
static func winning_ways(number: int) -> int:
	return line(number).split("|")[5].to_int()


static func is_won(state: GardenState) -> bool:
	return state.is_over() and state.score[0] > state.score[1]
