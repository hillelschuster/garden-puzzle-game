extends Node
## Temporary: this workspace cannot download CI artifacts, so the clip and a sheet of screens
## are written to the run's annotations to be looked at. Removed before the pull request.

const Clip := preload("res://replay/season_clip.gd")
const CHUNK := 60000

var record: MatchRecord


static func start(p_record: MatchRecord) -> void:
	if OS.get_environment("SHOTS_DIR").is_empty():
		return
	var peek: Node = load("res://tests/replay/peek.gd").new()
	peek.record = p_record
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(peek)


func _ready() -> void:
	Engine.time_scale = 0.01  # holds the screenshot tool back until this is done
	var clip := Clip.new()
	add_child(clip)
	var started := Time.get_ticks_msec()
	var shots := Clip.plan(record)
	var pictures: Array[Image] = await clip.draw_pictures(record, shots)
	var drawn := Time.get_ticks_msec()
	var bytes: PackedByteArray = clip.write(pictures, shots)
	print("::notice title=clip::%d moments, %d bytes, drawn in %d ms, written in %d ms"
		% [shots.size(), bytes.size(), drawn - started, Time.get_ticks_msec() - drawn])
	_send("gif", bytes, "warning")
	_send("sheet", (await _sheet()).save_jpg_to_buffer(0.82), "error")
	Engine.time_scale = 1.0
	queue_free()


func _sheet() -> Image:
	var sheet := Image.create_empty(390 * 3, 844, false, Image.FORMAT_RGBA8)
	var steps := [17, 28, 7]
	for i in steps.size():
		var viewport := SubViewport.new()
		viewport.size = Vector2i(390, 844)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var page := Control.new()
		page.size = Vector2(390, 844)
		page.theme = UiTheme.build()
		viewport.add_child(page)
		var paper := ColorRect.new()
		paper.color = Palette.PAPER
		paper.size = page.size
		page.add_child(paper)
		var screen: Control = load("res://replay/replay_screen.tscn").instantiate()
		page.add_child(screen)
		screen.open({"record": record, "step": steps[i]})
		if i == 2:
			screen.status.text = Strings.t("replay.making", {"percent": 40})
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := viewport.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(picture, Rect2i(0, 0, 390, 844), Vector2i(390 * i, 0))
		viewport.queue_free()
	return sheet


func _send(title: String, bytes: PackedByteArray, level: String) -> void:
	var text := Marshalls.raw_to_base64(bytes)
	var count := ceili(text.length() / float(CHUNK))
	for i in mini(count, 10):
		print("::%s title=%s %d of %d::%s" % [level, title, i + 1, count, text.substr(i * CHUNK, CHUNK)])
