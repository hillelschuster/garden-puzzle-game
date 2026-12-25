class_name TestCase
extends Node
## Base of every test. Put tests in tests/<your block>/test_*.gd; each method named test_*
## runs (it may await). CI runs them all.

var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s: got %s, expected %s" % [message, actual, expected])
