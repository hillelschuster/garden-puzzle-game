extends Node
## Autoload "Strings": all words on screen. text/<language>/<file>.json holds {"key": "text"};
## look one up as Strings.t("<file>.<key>"). Placeholders are written {name}.

var language := "en"
var _table: Dictionary = {}


func _ready() -> void:
	load_language(language)


func load_language(lang: String) -> void:
	language = lang
	_table.clear()
	var folder := "res://text/%s" % lang
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if not data is Dictionary:
			push_error("bad text file " + file)
			continue
		for key in data:
			_table[file.get_basename() + "." + key] = data[key]


func has(key: String) -> bool:
	return _table.has(key)


func t(key: String, args: Dictionary = {}) -> String:
	return str(_table.get(key, key)).format(args)
