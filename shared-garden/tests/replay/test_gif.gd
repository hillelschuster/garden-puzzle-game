extends TestCase
## The GIF writer, read back by a reader written here.

const Gif := preload("res://replay/gif_writer.gd")
const COLOURS := [Color8(242, 234, 215), Color8(38, 52, 104), Color8(196, 92, 52), Color8(44, 107, 73),
	Color8(240, 173, 34), Color8(250, 245, 232), Color8(31, 48, 41), Color8(198, 47, 70)]


func test_pictures_come_back_as_they_went_in() -> void:
	# Noise fills the code table several times over, which flat art would not.
	var first := _noise(160, 120, 7)
	var second: Image = first.duplicate()
	second.fill_rect(Rect2i(30, 40, 25, 10), COLOURS[2])
	second.set_pixel(100, 90, COLOURS[4])
	var third: Image = second.duplicate()  # nothing changes
	var fourth := _noise(160, 120, 11)
	var pictures: Array[Image] = [first, second, third, fourth]
	var writer := Gif.new()
	writer.start(160, 120, pictures)
	for i in pictures.size():
		writer.add_frame(pictures[i], 10 + i)
	var read := _read(writer.finish())
	check_eq(read["size"], Vector2i(160, 120), "size")
	check(read["loops"], "loops for ever")
	check_eq(read["delays"], [10, 11, 12, 13], "each picture's time")
	check_eq(read["frames"].size(), 4, "four pictures")
	for i in mini(4, read["frames"].size()):
		var wrong := 0
		var canvas: PackedInt32Array = read["frames"][i]
		for y in 120:
			for x in 160:
				if canvas[y * 160 + x] != pictures[i].get_pixel(x, y).to_abgr32() & 0xFFFFFF:
					wrong += 1
		check_eq(wrong, 0, "picture %d, wrong pixels" % i)


func _noise(w: int, h: int, seed_value: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			image.set_pixel(x, y, COLOURS[rng.randi() % COLOURS.size()])
	return image


## Reads what the writer writes (one global table, no local ones, no interlacing).
func _read(bytes: PackedByteArray) -> Dictionary:
	var out := {"size": Vector2i(bytes.decode_u16(6), bytes.decode_u16(8)), "loops": false, "delays": [], "frames": []}
	var width: int = out["size"].x
	var palette := PackedInt32Array()
	for i in 256:
		palette.append(bytes[13 + i * 3] | bytes[14 + i * 3] << 8 | bytes[15 + i * 3] << 16)
	var canvas := PackedInt32Array()
	canvas.resize(width * out["size"].y)
	var at := 13 + 768
	var clear_index := -1
	while at < bytes.size() and bytes[at] != 0x3B:
		if bytes[at] == 0x21 and bytes[at + 1] == 0xF9:
			out["delays"].append(bytes.decode_u16(at + 4))
			clear_index = bytes[at + 6] if bytes[at + 3] & 1 else -1
			at += 8
		elif bytes[at] == 0x21:
			out["loops"] = out["loops"] or bytes[at + 1] == 0xFF
			at += 2
			while bytes[at] != 0:
				at += bytes[at] + 1
			at += 1
		else:
			var area := Rect2i(bytes.decode_u16(at + 1), bytes.decode_u16(at + 3),
				bytes.decode_u16(at + 5), bytes.decode_u16(at + 7))
			at += 11  # descriptor and minimum code size
			var data := PackedByteArray()
			while bytes[at] != 0:
				data.append_array(bytes.slice(at + 1, at + 1 + bytes[at]))
				at += bytes[at] + 1
			at += 1
			var indices := _decompress(data)
			check_eq(indices.size(), area.size.x * area.size.y, "pixels in the rectangle")
			for i in mini(indices.size(), area.size.x * area.size.y):
				if indices[i] != clear_index:
					@warning_ignore("integer_division")
					var p := (area.position.y + i / area.size.x) * width + area.position.x + i % area.size.x
					canvas[p] = palette[indices[i]]
			out["frames"].append(canvas.duplicate())
	return out


func _decompress(data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	var table: Array[PackedByteArray] = []
	var size := 9
	var buffer := 0
	var bits := 0
	var at := 0
	var last := PackedByteArray()
	while true:
		while bits < size and at < data.size():
			buffer |= data[at] << bits
			bits += 8
			at += 1
		if bits < size:
			check(false, "the data ends early")
			break
		var code := buffer & ((1 << size) - 1)
		buffer >>= size
		bits -= size
		if code == 256:
			table.clear()
			for i in 258:
				table.append(PackedByteArray([i & 0xFF]))
			size = 9
			last = PackedByteArray()
			continue
		if code == 257:
			break
		if code > table.size():
			check(false, "a code from nowhere")
			break
		var entry: PackedByteArray
		if code < table.size():
			entry = table[code]
		else:
			entry = last.duplicate()
			entry.append(last[0])
		out.append_array(entry)
		if not last.is_empty() and table.size() < 4096:
			var added := last.duplicate()
			added.append(entry[0])
			table.append(added)
			if table.size() == (1 << size) and size < 12:
				size += 1
		last = entry
	return out
