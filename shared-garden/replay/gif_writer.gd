extends RefCounted
## Writes a looping GIF from RGBA8 pictures. Godot has no video or GIF writer.
## One palette for the whole clip (the art is a few flat inks), and each frame stores only the
## rectangle that changed, with unchanged pixels see-through.

const CLEAR_INDEX := 255   ## the see-through palette entry
const MAX_COLOURS := 255
const MIN_CODE := 8        ## LZW minimum code size for 256 colours
const FAR_ENOUGH := 90     ## squared RGB distance under which two common colours count as one

var width := 0
var height := 0
var _palette := PackedInt32Array()  ## colours as r | g << 8 | b << 16
var _lookup := PackedInt32Array()   ## 15-bit colour -> palette index, -1 until asked
var _previous := PackedInt32Array() ## the last frame's pixels
var _bytes := PackedByteArray()


## `samples` are pictures that between them hold the colours of the clip.
func start(p_width: int, p_height: int, samples: Array[Image]) -> void:
	width = p_width
	height = p_height
	_previous = PackedInt32Array()
	_choose_palette(samples)
	_lookup.resize(32768)
	_lookup.fill(-1)
	_bytes = "GIF89a".to_ascii_buffer()
	_word(width)
	_word(height)
	_bytes.append_array([0xF7, 0, 0])  # a global table of 256 colours
	for i in 256:
		var colour := _palette[i] if i < _palette.size() else 0
		_bytes.append_array([colour & 0xFF, (colour >> 8) & 0xFF, (colour >> 16) & 0xFF])
	# Loop for ever.
	_bytes.append_array([0x21, 0xFF, 11])
	_bytes.append_array("NETSCAPE2.0".to_ascii_buffer())
	_bytes.append_array([3, 1, 0, 0, 0])


## `centiseconds` is how long the picture stays.
func add_frame(image: Image, centiseconds: int) -> void:
	assert(image.get_width() == width and image.get_height() == height)
	assert(image.get_format() == Image.FORMAT_RGBA8)
	var pixels := image.get_data().to_int32_array()
	var first := _previous.is_empty()
	var area := Rect2i(0, 0, width, height) if first else _changed(pixels)
	var indices := PackedByteArray()
	indices.resize(area.size.x * area.size.y)
	var at := 0
	for y in range(area.position.y, area.end.y):
		var i := y * width + area.position.x
		for x in area.size.x:
			var pixel := pixels[i]
			if not first and pixel == _previous[i]:
				indices[at] = CLEAR_INDEX
			else:
				var rgb := pixel & 0xFFFFFF  # without alpha: a negative number cannot be shifted
				var key := ((rgb >> 3) & 0x1F) | ((rgb >> 6) & 0x3E0) | ((rgb >> 9) & 0x7C00)
				var index := _lookup[key]
				if index < 0:
					index = _closest(rgb)
					_lookup[key] = index
				indices[at] = index
			at += 1
			i += 1
	_previous = pixels
	# Control block: leave the picture in place, and see through CLEAR_INDEX.
	_bytes.append_array([0x21, 0xF9, 4, 0x04 if first else 0x05])
	_word(centiseconds)
	_bytes.append_array([CLEAR_INDEX, 0])
	_bytes.append(0x2C)
	_word(area.position.x)
	_word(area.position.y)
	_word(area.size.x)
	_word(area.size.y)
	_bytes.append(0)
	_compress(indices)


func finish() -> PackedByteArray:
	_bytes.append(0x3B)
	return _bytes


## The smallest rectangle that holds every pixel that differs from the last frame.
func _changed(pixels: PackedInt32Array) -> Rect2i:
	var left := width
	var right := -1
	var top := -1
	var bottom := -1
	for y in height:
		var from := y * width
		if pixels.slice(from, from + width) == _previous.slice(from, from + width):
			continue
		if top < 0:
			top = y
		bottom = y
		for x in left:
			if pixels[from + x] != _previous[from + x]:
				left = x
				break
		for x in range(width - 1, right, -1):
			if pixels[from + x] != _previous[from + x]:
				right = x
				break
	if top < 0:
		return Rect2i(0, 0, 1, 1)  # nothing changed: one see-through pixel keeps the time
	return Rect2i(left, top, right - left + 1, bottom - top + 1)


## The most used colours, keeping near-twins out until there is room for them.
func _choose_palette(samples: Array[Image]) -> void:
	var count := {}
	var exact := {}
	for image in samples:
		var pixels := image.get_data().to_int32_array()
		for i in range(0, pixels.size(), 2):
			var pixel := pixels[i] & 0xFFFFFF
			var key := pixel & 0xF8F8F8
			if count.has(key):
				count[key] += 1
			else:
				count[key] = 1
				exact[key] = pixel
	var keys := count.keys()
	keys.sort_custom(func(a, b): return count[a] > count[b])
	_palette = PackedInt32Array()
	var near := []
	for key in keys:
		if _palette.size() >= MAX_COLOURS:
			break
		var colour: int = exact[key]
		if _palette.is_empty() or _distance(colour, _palette[_closest(colour)]) > FAR_ENOUGH:
			_palette.append(colour)
		else:
			near.append(colour)
	for colour in near:
		if _palette.size() >= MAX_COLOURS:
			break
		_palette.append(colour)


func _closest(colour: int) -> int:
	var best := 0
	var best_distance := 1 << 30
	for i in _palette.size():
		var d := _distance(colour, _palette[i])
		if d < best_distance:
			best = i
			best_distance = d
	return best


static func _distance(a: int, b: int) -> int:
	var r := (a & 0xFF) - (b & 0xFF)
	var g := ((a >> 8) & 0xFF) - ((b >> 8) & 0xFF)
	var bl := ((a >> 16) & 0xFF) - ((b >> 16) & 0xFF)
	return r * r + g * g + bl * bl


## GIF's LZW, written as sub-blocks of at most 255 bytes.
func _compress(data: PackedByteArray) -> void:
	var clear := 1 << MIN_CODE
	var out := PackedByteArray()
	var buffer := 0
	var bits := 0
	var size := MIN_CODE + 1
	var next := clear + 2
	var table := {}
	# The clear code.
	buffer = clear
	bits = size
	var prefix := int(data[0])
	for i in range(1, data.size()):
		var symbol := int(data[i])
		var key := (prefix << 8) | symbol
		var code: int = table.get(key, -1)
		if code >= 0:
			prefix = code
			continue
		buffer |= prefix << bits
		bits += size
		while bits >= 8:
			out.append(buffer & 0xFF)
			buffer >>= 8
			bits -= 8
		if next < 4096:
			table[key] = next
			if next == (1 << size) and size < 12:
				size += 1
			next += 1
		else:
			buffer |= clear << bits
			bits += size
			table.clear()
			next = clear + 2
			size = MIN_CODE + 1
		prefix = symbol
	buffer |= prefix << bits
	bits += size
	# The reader adds one more entry for that last code, which may widen the codes.
	if next == (1 << size) and size < 12:
		size += 1
	buffer |= (clear + 1) << bits
	bits += size
	while bits > 0:
		out.append(buffer & 0xFF)
		buffer >>= 8
		bits -= 8
	_bytes.append(MIN_CODE)
	var from := 0
	while from < out.size():
		var block := out.slice(from, from + 255)
		_bytes.append(block.size())
		_bytes.append_array(block)
		from += 255
	_bytes.append(0)


func _word(value: int) -> void:
	_bytes.append(value & 0xFF)
	_bytes.append((value >> 8) & 0xFF)
