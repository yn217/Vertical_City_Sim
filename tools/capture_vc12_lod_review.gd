extends SceneTree
## Capture the actual game renderer before/after presentation-only actor LOD.

const SCENE_PATH := "res://scenes/main.tscn"
const AgentLodRenderer = preload("res://src/ui/agent_lod_renderer.gd")
const CAPTURE_SIZE := Vector2i(1280, 720)
const OUTPUTS := {
	"individual": "res://mockups/screenshots/vc12_lod_individual_1280x720.png",
	"aggregated": "res://mockups/screenshots/vc12_lod_aggregated_1280x720.png",
	"aggregatedHalfStep": "res://mockups/screenshots/vc12_lod_aggregated_half_step_1280x720.png",
	"interpolationDetail": "res://mockups/screenshots/vc12_lod_walk_interpolation_detail_640x200.png",
}
const MANIFEST_PATH := "res://mockups/screenshots/vc12_lod_review_manifest.json"

var game
var main_ui


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	game = root.get_node_or_null("Game")
	var packed := load(SCENE_PATH) as PackedScene
	if game == null or packed == null:
		_fail("Game autoload or main scene is unavailable")
		return
	main_ui = packed.instantiate()
	root.add_child(main_ui)
	await process_frame
	await process_frame
	if game.sim != null:
		_fail("Expected title screen before starting the capture game")
		return
	main_ui._start_new_game()
	main_ui._new_game_seed.text = "314159"
	main_ui._launch_new_game()
	await process_frame
	await process_frame
	if game.sim == null or main_ui._world_view == null:
		_fail("Could not start a new game through the title flow")
		return
	game.set_speed(0)
	var simulation = game.sim
	for index in range(48):
		var person: Dictionary = simulation.agents.spawn("visitor" if index % 2 == 0 else "office_worker", {
			"state": ["Walking", "Waiting", "Using", "AtWork"][index % 4],
			"floor": 1,
			"x": 24.0 + float(index % 12) * 0.2,
		})
		if index == 0:
			person["x"] = 33.0
			person["legs"] = [{"type": "walk", "x": 35.0}]
			person["legIndex"] = 0
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._refresh()
	await process_frame
	var actor_snapshot: Dictionary = simulation.persons.duplicate(true)
	var camera_focus: Vector2 = (main_ui._world_view.size / 2.0 - main_ui._camera_offset) / main_ui._camera_zoom
	var batches := {}
	var hashes := {}
	var visitor_walk_batch_x := {}
	var captured_images := {}
	for entry in [
		{"name": "individual", "zoom": 1.0, "interpolationMs": 0.0},
		{"name": "aggregated", "zoom": 0.25, "interpolationMs": 0.0},
		{"name": "aggregatedHalfStep", "zoom": 0.25, "interpolationMs": 500.0},
	]:
		if float(entry.interpolationMs) > 0.0:
			game.set_speed(1)
			game.set_process(false)
			game.accumulator = float(entry.interpolationMs) / 1000.0
		else:
			game.set_process(true)
			game.set_speed(0)
			game.accumulator = 0.0
		main_ui._camera_zoom = float(entry.zoom)
		main_ui._camera_offset = main_ui._world_view.size / 2.0 - camera_focus * main_ui._camera_zoom
		var rendered_batches: Array[Dictionary] = AgentLodRenderer.build_batches(
			simulation.persons,
			main_ui._camera_zoom,
			true,
			game.interpolation_ms(),
			float(simulation.transport.WALK_CELLS_PER_SEC))
		batches[entry.name] = rendered_batches.size()
		for batch in rendered_batches:
			if int(batch.floor) == 1 and bool(batch.visitor):
				visitor_walk_batch_x[entry.name] = float(batch.x)
				break
		main_ui._world_view.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.get_size() != CAPTURE_SIZE:
			_fail("Unexpected game capture size: %s" % image.get_size())
			return
		var output_path: String = str(OUTPUTS[entry.name])
		var absolute_output := ProjectSettings.globalize_path(output_path)
		DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
		var save_error := image.save_png(absolute_output)
		if save_error != OK:
			_fail("Could not save %s: %s" % [output_path, save_error])
			return
		hashes[entry.name] = FileAccess.get_sha256(absolute_output)
		captured_images[entry.name] = image.duplicate()
	if simulation.persons != actor_snapshot:
		_fail("Actor dictionary changed during LOD capture")
		return
	if int(batches.individual) != 48 or int(batches.aggregated) >= int(batches.individual):
		_fail("Unexpected individual/aggregated draw batch counts: %s" % str(batches))
		return
	if int(batches.aggregatedHalfStep) != int(batches.aggregated) or not is_equal_approx(float(visitor_walk_batch_x.aggregatedHalfStep) - float(visitor_walk_batch_x.aggregated), 0.175):
		_fail("Low-zoom walk interpolation did not move its aggregate: %s" % str(visitor_walk_batch_x))
		return
	var detail_source_rect := Rect2i(640, 410, 64, 40)
	var base_detail: Image = captured_images.aggregated.get_region(detail_source_rect)
	var half_detail: Image = captured_images.aggregatedHalfStep.get_region(detail_source_rect)
	base_detail.resize(320, 200, Image.INTERPOLATE_NEAREST)
	half_detail.resize(320, 200, Image.INTERPOLATE_NEAREST)
	var detail_comparison := Image.create(640, 200, false, Image.FORMAT_RGBA8)
	detail_comparison.blit_rect(base_detail, Rect2i(Vector2i.ZERO, base_detail.get_size()), Vector2i.ZERO)
	detail_comparison.blit_rect(half_detail, Rect2i(Vector2i.ZERO, half_detail.get_size()), Vector2i(320, 0))
	var changed_pixel_count := 0
	var changed_bounds := Rect2i()
	for y in range(detail_source_rect.position.y, detail_source_rect.end.y):
		for x in range(detail_source_rect.position.x, detail_source_rect.end.x):
			if captured_images.aggregated.get_pixel(x, y) == captured_images.aggregatedHalfStep.get_pixel(x, y):
				continue
			var local_position := Vector2i(x, y) - detail_source_rect.position
			if changed_pixel_count == 0:
				changed_bounds = Rect2i(local_position, Vector2i.ONE)
			else:
				var left := mini(changed_bounds.position.x, local_position.x)
				var top := mini(changed_bounds.position.y, local_position.y)
				var right := maxi(changed_bounds.end.x - 1, local_position.x)
				var bottom := maxi(changed_bounds.end.y - 1, local_position.y)
				changed_bounds = Rect2i(Vector2i(left, top), Vector2i(right - left + 1, bottom - top + 1))
			changed_pixel_count += 1
	if changed_pixel_count == 0:
		_fail("No visible pixel changed in the low-zoom actor detail crop")
		return
	var detail_absolute := ProjectSettings.globalize_path(OUTPUTS.interpolationDetail)
	var detail_save_error := detail_comparison.save_png(detail_absolute)
	if detail_save_error != OK:
		_fail("Could not save LOD interpolation detail: %s" % OUTPUTS.interpolationDetail)
		return
	hashes.interpolationDetail = FileAccess.get_sha256(detail_absolute)
	var manifest := {
		"schemaVersion": 1,
		"status": "renderer_lod_review_candidate",
		"captureSizePx": [CAPTURE_SIZE.x, CAPTURE_SIZE.y],
		"captureTool": "tools/capture_vc12_lod_review.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"simulationSeed": 314159,
		"actorCount": 48,
		"actorStateAndLocationUnchanged": true,
		"lod": {
			"individualAboveZoom": AgentLodRenderer.INDIVIDUAL_ZOOM_THRESHOLD,
			"aggregationBinWidthCells": AgentLodRenderer.FAR_BIN_WIDTH_CELLS,
		},
		"views": {
			"individual": {"zoom": 1.0, "interpolationMs": 0, "drawBatches": int(batches.individual), "image": OUTPUTS.individual, "sha256": hashes.individual},
			"aggregated": {"zoom": 0.25, "interpolationMs": 0, "drawBatches": int(batches.aggregated), "visitorWalkBatchX": visitor_walk_batch_x.aggregated, "image": OUTPUTS.aggregated, "sha256": hashes.aggregated},
			"aggregatedHalfStep": {"zoom": 0.25, "interpolationMs": 500, "drawBatches": int(batches.aggregatedHalfStep), "visitorWalkBatchX": visitor_walk_batch_x.aggregatedHalfStep, "image": OUTPUTS.aggregatedHalfStep, "sha256": hashes.aggregatedHalfStep},
		},
		"halfStepVisualCheck": {
			"sourceRectPx": [detail_source_rect.position.x, detail_source_rect.position.y, detail_source_rect.size.x, detail_source_rect.size.y],
			"nearestScale": 5,
			"comparisonImage": OUTPUTS.interpolationDetail,
			"comparisonSha256": hashes.interpolationDetail,
			"changedPixelCountInSourceRect": changed_pixel_count,
			"changedBoundsInSourceRectPx": [changed_bounds.position.x, changed_bounds.position.y, changed_bounds.size.x, changed_bounds.size.y],
		},
		"limitations": [
			"Uses deterministic synthetic actors with a render-only walk leg; no unapproved character art is loaded.",
			"The captures verify presentation LOD and step interpolation only, not accepted character assets or 30,000-person rendering performance.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write manifest")
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured individual and aggregated actor LOD views including half-step movement: %s" % MANIFEST_PATH)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _fail(message: String) -> void:
	push_error("VC12_LOD_CAPTURE: " + message)
	quit(1)
