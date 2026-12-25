class_name Type
## The two families and the few sizes of the whole app. EB Garamond carries names, titles and
## numbers, as a printed field guide would; Inter carries controls and small labels.

const DISPLAY := 40  ## the title page only
const TITLE := 28    ## a page's name
const HEADING := 21  ## a section or an entry
const BODY := 15
const CAPTION := 13
const LABEL := 11    ## small capitals over a figure or a section

const SANS_PATH := "res://art/fonts/Inter-Regular.otf"
const SANS_BOLD_PATH := "res://art/fonts/Inter-SemiBold.otf"
const SERIF_PATH := "res://art/fonts/EBGaramond.ttf"
const ITALIC_PATH := "res://art/fonts/EBGaramond-Italic.ttf"

static var _fonts: Dictionary = {}


static func sans() -> Font:
	return load(SANS_PATH)


static func sans_bold() -> Font:
	return load(SANS_BOLD_PATH)


## The serif at a weight from 400 to 800, with figures that stand on the line.
static func serif(weight: int = 500) -> Font:
	return _cut(SERIF_PATH, weight)


static func italic(weight: int = 400) -> Font:
	return _cut(ITALIC_PATH, weight)


## Letter-spaced Inter for small capitals (write the words with to_upper()).
static func label() -> Font:
	if not _fonts.has("label"):
		var font := FontVariation.new()
		font.base_font = sans_bold()
		font.spacing_glyph = 1
		_fonts["label"] = font
	return _fonts["label"]


static func _cut(path: String, weight: int) -> Font:
	var key := "%s:%d" % [path, weight]
	if not _fonts.has(key):
		var server := TextServerManager.get_primary_interface()
		var font := FontVariation.new()
		font.base_font = load(path)
		font.variation_opentype = {server.name_to_tag("wght"): weight}
		font.opentype_features = {server.name_to_tag("lnum"): 1}
		_fonts[key] = font
	return _fonts[key]
