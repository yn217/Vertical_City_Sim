extends SceneTree
## Capture unapproved facility candidates inside the actual game UI renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const OUTPUT_FIT_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720.png"
const MANIFEST_FIT_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720_manifest.json"
const OUTPUT_PRESERVE_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720.png"
const MANIFEST_PRESERVE_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720_manifest.json"
const OUTPUT_MATCH_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720.png"
const MANIFEST_MATCH_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720_manifest.json"
const OUTPUT_COMPONENTS_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_components_1280x720.png"
const MANIFEST_COMPONENTS_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_components_1280x720_manifest.json"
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
	var command_line_args := OS.get_cmdline_user_args()
	var components_preview := command_line_args.has("--vc12-art-preview-components")
	var match_floor_scale := command_line_args.has("--vc12-art-preview-match-floor-scale") or components_preview
	var preserve_aspect := command_line_args.has("--vc12-art-preview-preserve-aspect") or match_floor_scale
	var preview_requested := command_line_args.has("--vc12-art-preview") or preserve_aspect or components_preview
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
	if components_preview:
		for floor_number in [1, 2]:
			var span_result: Dictionary = simulation.submit("BuildFloor", {"floor": floor_number, "xStart": 20, "xEnd": 23})
			if not bool(span_result.get("success", false)):
				_fail("Could not build component preview floor span: %s" % str(span_result.get("reasonCode", "unknown")))
				return
		var elevator_result: Dictionary = simulation.submit("BuildElevator", {"x": 20, "minFloor": 1, "maxFloor": 2, "stops": [1, 2]})
		if not bool(elevator_result.get("success", false)):
			_fail("Could not build component preview elevator: %s" % str(elevator_result.get("reasonCode", "unknown")))
			return
		var stairs_result: Dictionary = simulation.submit("BuildStairs", {"x": 22, "lowerFloor": 1})
		if not bool(stairs_result.get("success", false)):
			_fail("Could not build component preview stairs: %s" % str(stairs_result.get("reasonCode", "unknown")))
			return
	var placements: Array[Dictionary] = []
	for record in FACILITIES:
		var result: Dictionary = simulation.submit("PlaceFacility", {"definitionId": record.id, "floor": record.floor, "x": record.x})
		if not bool(result.get("success", false)):
			_fail("Could not place %s: %s" % [record.id, str(result.get("reasonCode", "unknown"))])
			return
		var definition: Dictionary = simulation.definitions[str(record.id)]
		var source_size := Vector2i(int(definition.widthCells) * 128, int(definition.heightFloors) * 160)
		var slot_size := Vector2i(int(definition.widthCells) * 24, roundi(float(definition.heightFloors) * main_ui._world_floor_step() - main_ui._world_floor_thickness()))
		var drawn_size := slot_size
		if preserve_aspect:
			var uniform_scale := float(slot_size.x) / float(source_size.x)
			drawn_size.y = roundi(float(source_size.y) * uniform_scale)
		placements.append({
			"facilityId": str(record.id),
			"floor": int(record.floor),
			"xCell": int(record.x),
			"sourceImage": str(record.path),
			"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(str(record.path))),
			"sourceSizePx": [source_size.x, source_size.y],
			"gameViewportSlotSizePx": [slot_size.x, slot_size.y],
			"drawnSizePx": [drawn_size.x, drawn_size.y],
			"xScale": float(drawn_size.x) / float(source_size.x),
			"yScale": float(drawn_size.y) / float(source_size.y),
		})
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var top_line: float = main_ui._floor_base_line(2)
	var floor_step: float = main_ui._world_floor_step()
	var left_cell := 20.0 if components_preview else 24.0
	var span_cells := 20.0 if components_preview else 15.0
	var left_x: float = center_x + (left_cell - 32.0) * 24.0
	main_ui._fit_camera_to_rect(Rect2(Vector2(left_x, top_line - floor_step), Vector2(span_cells * 24.0, floor_step * 2.0)))
	main_ui._world_view.queue_redraw()
	var expected_texture_count := FACILITIES.size() if preview_requested else 0
	if main_ui._vc12_candidate_textures.size() != expected_texture_count:
		_fail("Expected %d candidate textures, loaded %d" % [expected_texture_count, main_ui._vc12_candidate_textures.size()])
		return
	if components_preview and (main_ui._vc12_candidate_component_textures.size() != 6 or main_ui._vc12_candidate_character_frames.size() != 8):
		_fail("Expected six structure textures and eight character frames; loaded %d and %d" % [main_ui._vc12_candidate_component_textures.size(), main_ui._vc12_candidate_character_frames.size()])
		return
	if not preview_requested:
		print("Confirmed default main view loads no VC12 candidate textures.")
		main_ui.queue_free()
		game._replace_simulation(null)
		await process_frame
		quit()
		return
	var output_path := OUTPUT_COMPONENTS_PATH if components_preview else (OUTPUT_MATCH_PATH if match_floor_scale else (OUTPUT_PRESERVE_PATH if preserve_aspect else OUTPUT_FIT_PATH))
	var manifest_path := MANIFEST_COMPONENTS_PATH if components_preview else (MANIFEST_MATCH_PATH if match_floor_scale else (MANIFEST_PRESERVE_PATH if preserve_aspect else MANIFEST_FIT_PATH))
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != EXPECTED_SIZE:
		_fail("Unexpected screenshot size: %s" % image.get_size())
		return
	var absolute_output := ProjectSettings.globalize_path(output_path)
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
		"scaleMode": "preserve_source_aspect_ratio_and_match_floor_step" if match_floor_scale else ("preserve_source_aspect_ratio" if preserve_aspect else "fit_current_floor_slot"),
		"componentsPreview": components_preview,
		"captureOutput": output_path,
		"captureSha256": FileAccess.get_sha256(absolute_output),
		"scene": SCENE_PATH,
		"simulation": {"seed": 314159, "timeMs": simulation.time_ms, "speed": 0},
		"placements": placements,
		"componentFixture": {
			"floorCells": ["20..39 on 1F and 2F"],
			"elevator": {"xCell": 20, "floors": [1, 2], "sourceLayers": ["elevator_shaft_bg_256x160.png", "elevator_doors_closed_256x160.png", "elevator_doors_open_256x160.png", "elevator_car_64x104.png"]},
			"stairs": {"xCell": 22, "lowerFloor": 1, "upperFloor": 2, "source": "stairs_two_floor_128x320.png"},
			"previewCharacter": {"xCell": 23.5, "floor": 1, "source": "character_walk_candidate_v7/walk_right_sheet_8f.png", "framesLoaded": 8, "drawnSizePx": [18, 18], "footAnchorPx": [48, 88]},
		} if components_preview else {},
		"limitations": [
			"Uses the main game UI and world drawing callback with unapproved candidate textures loaded only for this review mode.",
			"The match mode uses a 30 px floor step and a 3 px floor band, derived from 24 display px per 128 source px; it is preview-only and does not change default UI coordinates." if match_floor_scale else ("The preserve mode keeps source aspect ratio and anchors the image to the floor line; it leaves unused vertical space within each current floor slot." if preserve_aspect else "The fit mode stretches the candidate image to the current facility rectangle."),
			"The component mode places candidate floor, stair, elevator, and one render-only character preview in the actual game world; these do not represent accepted runtime assets or world entities." if components_preview else "This capture previews facility candidates only; structure and character candidate layers are not enabled.",
			"Per-facility slot and drawn dimensions plus xScale and yScale are recorded for review.",
			"This is not final runtime art, style approval, rights approval, LOD acceptance, or gameplay acceptance.",
			"Candidate art comes from mockups/ and remains outside the runtime asset registry.",
		],
	}
	var manifest_path_absolute := ProjectSettings.globalize_path(manifest_path)
	var manifest_file := FileAccess.open(manifest_path_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write manifest: %s" % manifest_path)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured actual game UI with %d opt-in VC12 candidate textures: %s" % [FACILITIES.size(), output_path])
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
