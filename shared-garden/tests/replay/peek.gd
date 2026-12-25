extends Node
## Temporary: screen pictures written to the run's log. Removed before the pull request.


static func start(record: MatchRecord) -> void:
	if OS.get_environment("SHOTS_DIR").is_empty():
		return
	var peek: Node = load("res://tests/replay/peek.gd").new()
	peek.set_meta("record", record)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(peek)


func _ready() -> void:
	Engine.time_scale = 0.01
	var record: MatchRecord = get_meta("record")
	var sheet := Image.create_empty(390 * 4, 844, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.RED)
	for i in 4:
		var height: int = [844, 693, 693, 844][i]
		var viewport := SubViewport.new()
		viewport.size = Vector2i(390, height)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var page := Control.new()
		page.size = Vector2(390, height)
		page.theme = UiTheme.build()
		viewport.add_child(page)
		var paper := ColorRect.new()
		paper.color = Palette.PAPER
		paper.size = page.size
		page.add_child(paper)
		var screen: Control = load("res://replay/replay_screen.tscn").instantiate()
		page.add_child(screen)
		screen.open({"record": record, "step": [28, 17, 27, 27][i]})
		for f in 3:
			await get_tree().process_frame
		if i >= 2:
			# a moment inside the last season turn
			var animator := SeasonAnimator.new()
			animator.show_tally = screen.view.cell_rect(0).position.y < 26.0
			screen.add_child(animator)
			animator.seek(screen.view, screen.steps[28]["report"], 1.9)
		if i == 1:
			screen._say("replay.making", {"percent": 40})
		for f in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := viewport.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(picture, Rect2i(0, 0, 390, height), Vector2i(390 * i, 0))
		viewport.queue_free()
	var text := Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.9))
	for i in ceili(text.length() / 4000.0):
		print("PEEK sheet %s" % text.substr(i * 4000, 4000))
	Engine.time_scale = 1.0
	queue_free()
