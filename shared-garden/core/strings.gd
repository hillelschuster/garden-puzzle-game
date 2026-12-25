extends Node
## Autoload "Strings": all words on screen. text/<language>/<file>.json holds {"key": "text"};
## look one up as Strings.t("<file>.<key>"). Placeholders are written {name}.
## A translation can be one file instead: text/<language>/all.json with keys "<file>.<key>"
## (shell/make_translation.py writes it). Words it lacks stay in English. A phone set to a
## language that has a text folder gets it.

const FALLBACK := "en"

var language := FALLBACK
var _table: Dictionary = {}


func _ready() -> void:
	var phone := OS.get_locale_language()
	load_language(phone if DirAccess.dir_exists_absolute("res://text/" + phone) else FALLBACK)


func load_language(lang: String) -> void:
	language = lang
	_table.clear()
	_load_folder(FALLBACK)
	if lang != FALLBACK:
		_load_folder(lang)


func _load_folder(lang: String) -> void:
	var folder := "res://text/%s" % lang
	var files := Array(DirAccess.get_files_at(folder))
	# all.json goes last, so it wins over per-block files.
	files.sort_custom(func(a, b): return b == "all.json" and a != b)
	for file in files:
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if not data is Dictionary:
			push_error("bad text file " + file)
			continue
		var prefix: String = "" if file == "all.json" else file.get_basename() + "."
		for key in data:
			_table[prefix + key] = data[key]


func has(key: String) -> bool:
	return _table.has(key)


func t(key: String, args: Dictionary = {}) -> String:
	return str(_table.get(key, key)).format(args)
