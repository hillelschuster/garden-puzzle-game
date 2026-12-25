extends SceneTree
## Draws the iPhone icon and launch image from the app's own art into res://ios_gen/.
## The icon has no alpha channel: App Store Connect refuses one that does.

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://ios_gen")
	var icon := _draw("res://icon.svg", 1024)
	icon.convert(Image.FORMAT_RGB8)
	var failed := icon.save_png("res://ios_gen/icon.png") != OK
	# The flower of the icon, centred on the launch screen's paper colour.
	for scale in [2, 3]:
		var flower := _draw("res://art/icon_foreground.svg", 200 * scale)
		failed = flower.save_png("res://ios_gen/launch@%dx.png" % scale) != OK or failed
	quit(1 if failed else 0)


func _draw(path: String, side: int) -> Image:
	var svg := FileAccess.get_file_as_string(path)
	var image := Image.new()
	image.load_svg_from_string(svg, 1.0)
	var scale := float(side) / image.get_width()
	image.load_svg_from_string(svg, scale)
	if image.get_width() != side:
		image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return image
