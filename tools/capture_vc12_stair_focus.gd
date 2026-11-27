extends SceneTree
## Verify click selection and camera focus for a stair in the production main UI.

const SCENE_PATH := "res://scenes/main.tscn"
const CAPTURE_SIZE := Vector2i(1280, 720)
const OUTPUT_PATH := "res://mockups/screenshots/vc12_stair_focus_1280x720.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_stair_focus_1280x720_manifest.json"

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
		_fail("Could not start game through the title flow")
		return
	game.set_speed(0)
	var sim = game.sim
	var floor_result: Dictionary = sim.submit("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	if not bool(floor_result.get("success", false)):
		_fail("Could not build the upper-floor fixture")
		return
	var stair_result: Dictionary = sim.submit("BuildStairs", {"x": 30, "lowerFloor": 1})
	if not bool(stair_result.get("success", false)):
		_fail("Could not build the stair fixture")
		return
	var stair_id := int(stair_result.get("affectedIds", [0])[0])
	var stair: Dictionary = sim.stairs[stair_id]
	var construction_steps := 0
	while str(stair.get("lifecycle", "")) != "Operating" and construction_steps < 2_500:
		sim.step_second()
		construction_steps += 1
	if str(stair.get("lifecycle", "")) != "Operating":
		_fail("Stair construction did not complete within 2,500 simulated seconds")
		return
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._refresh()
	var floor_step: float = main_ui._world_floor_step()
	var floor_band: float = main_ui._world_floor_thickness()
	var floor_line_delta: float = main_ui._floor_base_line(1) - main_ui._floor_base_line(2)
	if not is_equal_approx(floor_step, 30.0) or not is_equal_approx(floor_band, 3.0) or not is_equal_approx(floor_line_delta, 30.0):
		_fail("Owner-selected 30/3px world scale is not active: step=%s band=%s delta=%s" % [floor_step, floor_band, floor_line_delta])
		return
	var center_x: float = main_ui._world_view.size.x / 2.0
	var stair_center_x: float = main_ui._stair_center_world_x(stair, center_x)
	var lower_line: float = main_ui._floor_base_line(int(stair.lower)) - floor_band
	var upper_line: float = main_ui._floor_base_line(int(stair.upper)) - floor_band
	var click_world := Vector2(stair_center_x, (lower_line + upper_line) * 0.5)
	var click_event := InputEventMouseButton.new()
	click_event.button_index = MOUSE_BUTTON_LEFT
	click_event.pressed = true
	click_event.position = click_world * main_ui._camera_zoom + main_ui._camera_offset
	main_ui._on_world_input(click_event)
	if int(main_ui._selected_transport_instance_id) != stair_id or str(main_ui._selected_transport_instance_kind) != "stairs":
		_fail("Click at the rendered stair center did not select its transport")
		return
	main_ui._fit_selection()
	var focused_screen_x: float = main_ui._camera_offset.x + stair_center_x * main_ui._camera_zoom
	var focus_error_px := absf(focused_screen_x - center_x)
	if focus_error_px > 0.01:
		_fail("Selected stair did not center in the viewport: error=%0.4fpx" % focus_error_px)
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != CAPTURE_SIZE:
		_fail("Unexpected game capture size: %s" % str(image.get_size()))
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_PATH)
	DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if image.save_png(output_absolute) != OK:
		_fail("Could not save stair-focus capture")
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "runtime_selection_focus_review",
		"captureTool": "tools/capture_vc12_stair_focus.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"captureSizePx": [CAPTURE_SIZE.x, CAPTURE_SIZE.y],
		"worldScale": {"floorStepPx": floor_step, "floorBandPx": floor_band, "measuredAdjacentFloorDeltaPx": floor_line_delta},
		"fixture": {"seed": 314159, "stairId": stair_id, "stairX": int(stair.x), "lowerFloor": int(stair.lower), "upperFloor": int(stair.upper), "constructionSeconds": construction_steps},
		"selection": {"clickAtRenderedStairCenter": true, "selectedTransportId": int(main_ui._selected_transport_instance_id), "focusCenterErrorPx": focus_error_px},
		"output": OUTPUT_PATH,
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"limitations": [
			"Uses the production main UI and code-drawn stair fixture; no candidate art is loaded.",
			"Checks one selected stair at the owner-selected floor scale; it does not accept stair art, full camera navigation, or all-resolution behavior.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write stair-focus manifest")
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("PASS VC12_STAIR_CLICK_SELECTION stair=%d" % stair_id)
	print("PASS VC12_STAIR_CAMERA_FOCUS center_error_px=%0.4f floor_step=%0.1f band=%0.1f" % [focus_error_px, floor_step, floor_band])
	print("Captured %s" % OUTPUT_PATH)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _fail(message: String) -> void:
	push_error("VC12_STAIR_FOCUS: " + message)
	quit(1)
