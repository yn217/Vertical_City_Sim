extends SceneTree
## Capture the actual game renderer before/after presentation-only actor LOD.

const SCENE_PATH := "res://scenes/main.tscn"
const AgentLodRenderer = preload("res://src/ui/agent_lod_renderer.gd")
const CAPTURE_SIZE := Vector2i(1280, 720)
const OUTPUTS := {
	"individual": "res://mockups/screenshots/vc12_lod_individual_1280x720.png",
	"aggregated": "res://mockups/screenshots/vc12_lod_aggregated_1280x720.png",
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
		simulation.agents.spawn("visitor" if index % 2 == 0 else "office_worker", {
			"state": ["Walking", "Waiting", "Using", "AtWork"][index % 4],
			"floor": 1,
			"x": 24.0 + float(index % 12) * 0.2,
		})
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
	for entry in [{"name": "individual", "zoom": 1.0}, {"name": "aggregated", "zoom": 0.25}]:
		main_ui._camera_zoom = float(entry.zoom)
		main_ui._camera_offset = main_ui._world_view.size / 2.0 - camera_focus * main_ui._camera_zoom
		batches[entry.name] = AgentLodRenderer.build_batches(simulation.persons, main_ui._camera_zoom).size()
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
	if simulation.persons != actor_snapshot:
		_fail("Actor dictionary changed during LOD capture")
		return
	if int(batches.individual) != 48 or int(batches.aggregated) >= int(batches.individual):
		_fail("Unexpected individual/aggregated draw batch counts: %s" % str(batches))
		return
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
			"individual": {"zoom": 1.0, "drawBatches": int(batches.individual), "image": OUTPUTS.individual, "sha256": hashes.individual},
			"aggregated": {"zoom": 0.25, "drawBatches": int(batches.aggregated), "image": OUTPUTS.aggregated, "sha256": hashes.aggregated},
		},
		"limitations": [
			"Uses fallback dots and deterministic synthetic actors; no unapproved character art is loaded.",
			"The captures verify presentation LOD only, not animation quality, accepted character assets, or 30,000-person rendering performance.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write manifest")
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured individual and aggregated actor LOD views: %s" % MANIFEST_PATH)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _fail(message: String) -> void:
	push_error("VC12_LOD_CAPTURE: " + message)
	quit(1)
