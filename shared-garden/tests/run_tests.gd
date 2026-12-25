extends Node
## Runs every tests/**/test_*.gd with the autoloads loaded. Exit code 1 on any failure.


func _ready() -> void:
	var total := 0
	var failed := 0
	for path in _find("res://tests"):
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: the script does not load" % path)
			failed += 1
			continue
		var case: TestCase = script.new()
		add_child(case)
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			case.failures.clear()
			await case.call(method_name)
			if case.failures.is_empty():
				print("ok   %s %s" % [path, method_name])
			else:
				failed += 1
				for message in case.failures.slice(0, 5):
					printerr("FAIL %s %s: %s" % [path, method_name, message])
		case.queue_free()
	print("%d tests, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)


func _find(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_find(folder.path_join(sub)))
	return found
