extends RefCounted
## Still pictures of the season turn for the screens artifact: one per step, taken from the
## winter of the design document's sample match, plus one without movement.

const Timeline := preload("res://season_turn/season_timeline.gd")
const SAMPLE := [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
	218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]


static func sample_reports() -> Array[SeasonReport]:
	var state := GardenState.new_game()
	var out: Array[SeasonReport] = []
	for m in SAMPLE:
		var report := state.apply(m, true)
		if report != null:
			out.append(report)
	return out


## No screens to add: the pictures are taken on the side, in their own viewport, while the
## screenshot tool works through its list.
static func shots() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := Camera.new()
	camera.report = sample_reports()[3]  # winter, when both roses wither
	tree.root.add_child(camera)
	return []


class Camera extends Node:
	var report: SeasonReport

	func _ready() -> void:
		var folder := OS.get_environment("SHOTS_DIR")
		if folder.is_empty():
			queue_free()
			return
		var timeline := Timeline.new(report)
		var moments := [["season_1_mint", &"mint", 0.75, false], ["season_2_shade", &"shade", 0.6, false],
			["season_3_wither", &"wither", 0.45, false], ["season_4_score", &"score", 0.55, false],
			["season_5_wither_reduced_motion", &"wither", 0.45, true],
			["season_6_intro", &"intro", 0.5, false], ["season_7_mint_early", &"mint", 0.4, false],
			["season_8_wither_late", &"wither", 0.78, false], ["season_9_score_early", &"score", 0.2, false],
			["season_10_score_late", &"score", 0.9, false], ["season_11_score_reduced_motion", &"score", 0.4, true]]
		var saved := PackedStringArray()
		for moment in moments:
			var viewport := SubViewport.new()
			viewport.size = Vector2i(390, 450)
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(viewport)
			var page := Control.new()
			page.size = Vector2(390, 450)
			page.theme = UiTheme.build()
			viewport.add_child(page)
			var paper := ColorRect.new()
			paper.color = Palette.PAPER
			paper.size = page.size
			page.add_child(paper)
			var view := BoardView.new()
			view.position = Vector2(8, 60)
			view.size = Vector2(374, 374)
			page.add_child(view)
			var animator := SeasonAnimator.new()
			page.add_child(animator)
			animator.force_reduced_motion = moment[3]
			var phase: StringName = moment[1]
			var part: float = moment[2]
			animator.seek(view, report, timeline.begin(phase) + timeline.length(phase) * part)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := folder.path_join(str(moment[0]) + ".png")
			viewport.get_texture().get_image().save_png(path)
			saved.append("%s %d bytes" % [moment[0], FileAccess.get_file_as_bytes(path).size()])
			viewport.queue_free()
		print("::notice title=season pictures::" + ", ".join(saved))
		queue_free()
