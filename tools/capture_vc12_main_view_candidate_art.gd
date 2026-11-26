extends SceneTree
## Capture unapproved facility candidates inside the actual game UI renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const OUTPUT_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720_manifest.json"
const EXPECTED_SIZE := Vector2i(1280, 720)
const FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
	{"id": "office", "floor": 1, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "apartment", "floor": 1, "x": 34, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
	{"id": "convenience", "floor": 2, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/convenience_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 2, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
]

var game
var main_ui


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	game = root.get_node_or_null("Game")
	if game == null:
		_fail("Game autoload is unavailable")
		return
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		_fail("Could not load main scene: %s" % SCENE_PATH)
		return
	main_ui = packed.instantiate()
	root.add_child(main_ui)
	await process_frame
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
		_fail("Could not start game through the title/new-game flow")
		return
	game.set_speed(0)
	var simulation = game.sim
	simulation.time_ms = 43_200_000
	var floor_result: Dictionary = simulation.submit("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	if not bool(floor_result.get("success", false)):
		_fail("Could not build capture floor: %s" % str(floor_result.get("reasonCode", "unknown")))
		return
	var placements: Array[Dictionary] = []
	for record in FACILITIES:
		var result: Dictionary = simulation.submit("PlaceFacility", {"definitionId": record.id, "floor": record.floor, "x": record.x})
		if not bool(result.get("success", false)):
			_fail("Could not place %s: %s" % [record.id, str(result.get("reasonCode", "unknown"))])
			return
		var definition: Dictionary = simulation.definitions[str(record.id)]
		var source_size := Vector2i(int(definition.widthCells) * 128, int(definition.heightFloors) * 160)
		var target_size := Vector2i(int(definition.widthCells) * 24, int(definition.heightFloors) * 64 - 12)
		placements.append({
			"facilityId": str(record.id),
			"floor": int(record.floor),
			"xCell": int(record.x),
			"sourceImage": str(record.path),
			"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(str(record.path))),
			"sourceSizePx": [source_size.x, source_size.y],
			"gameViewportTargetSizePx": [target_size.x, target_size.y],
			"xScale": float(target_size.x) / float(source_size.x),
			"yScale": float(target_size.y) / float(source_size.y),
		})
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var top_line: float = main_ui._floor_base_line(2)
	main_ui._fit_camera_to_rect(Rect2(Vector2(center_x - 8.0 * 24.0, top_line - 64.0), Vector2(15.0 * 24.0, 128.0)))
	main_ui._world_view.queue_redraw()
	var preview_requested := OS.get_cmdline_user_args().has("--vc12-art-preview")
	var expected_texture_count := FACILITIES.size() if preview_requested else 0
	if main_ui._vc12_candidate_textures.size() != expected_texture_count:
		_fail("Expected %d candidate textures, loaded %d" % [expected_texture_count, main_ui._vc12_candidate_textures.size()])
		return
	if not preview_requested:
		print("Confirmed default main view loads no VC12 candidate textures.")
		main_ui.queue_free()
		game._replace_simulation(null)
		await process_frame
		quit()
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != EXPECTED_SIZE:
		_fail("Unexpected screenshot size: %s" % image.get_size())
		return
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_PATH)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
	if mkdir_error != OK:
		_fail("Could not create screenshot directory: %s" % absolute_output.get_base_dir())
		return
	var save_error := image.save_png(absolute_output)
	if save_error != OK:
		_fail("Could not save screenshot: %s" % save_error)
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_preview_not_approved",
		"captureSizePx": [EXPECTED_SIZE.x, EXPECTED_SIZE.y],
		"captureTool": "tools/capture_vc12_main_view_candidate_art.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"runtimeAssetRegistryChanged": false,
		"captureOutput": OUTPUT_PATH,
		"captureSha256": FileAccess.get_sha256(absolute_output),
		"scene": SCENE_PATH,
		"simulation": {"seed": 314159, "timeMs": simulation.time_ms, "speed": 0},
		"placements": placements,
		"limitations": [
			"Uses the main game UI and world drawing callback, with candidate textures enabled only by --vc12-art-preview.",
			"The candidate image is stretched to the current facility rectangle; per-facility xScale and yScale are recorded for review.",
			"This is not final runtime art, style approval, rights approval, LOD acceptance, or gameplay acceptance.",
			"Candidate art comes from mockups/ and remains outside the runtime asset registry.",
		],
	}
	var manifest_path_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_path_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write manifest: %s" % MANIFEST_PATH)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured actual game UI with %d opt-in VC12 candidate textures: %s" % [FACILITIES.size(), OUTPUT_PATH])
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _fail(message: String) -> void:
	push_error(message)
	if main_ui != null:
		main_ui.queue_free()
	if game != null:
		game._replace_simulation(null)
	quit(1)
