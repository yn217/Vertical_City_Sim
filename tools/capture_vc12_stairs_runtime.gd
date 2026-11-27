extends SceneTree
## Capture an actual stair trip in the main game's normal renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const OUTPUT_PATH := "res://mockups/screenshots/vc12_stairs_runtime_both_directions.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_stairs_runtime_manifest.json"
const CAPTURE_SIZE := Vector2i(1280, 720)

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
	main_ui._new_game_seed.text = "431827"
	main_ui._launch_new_game()
	await process_frame
	await process_frame
	if game.sim == null or main_ui._world_view == null:
		_fail("Could not start a new game through the title flow")
		return
	game.set_speed(0)
	var sim = game.sim
	var floor_result: Dictionary = sim.submit("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 40})
	if not bool(floor_result.get("success", false)):
		_fail("Could not build second floor: %s" % str(floor_result.get("reasonCode", "unknown")))
		return
	var stair_result: Dictionary = sim.submit("BuildStairs", {"x": 30, "lowerFloor": 1})
	if not bool(stair_result.get("success", false)):
		_fail("Could not build stairs: %s" % str(stair_result.get("reasonCode", "unknown")))
		return
	var stair_id := int(stair_result.affectedIds[0])
	var built := false
	for _second in 200_000:
		sim.step_second()
		if str(sim.stairs[stair_id].get("lifecycle", "")) == "Operating":
			built = true
			break
	if not built:
		_fail("Stair construction did not complete")
		return
	var visitor: Dictionary = sim.agents.spawn("visitor")
	visitor["state"] = "Walking"
	visitor["floor"] = 1
	visitor["x"] = 30.0
	sim.agents.go(visitor, 2, 30.0, "hold")
	var stair: Dictionary = sim.stairs[stair_id]
	var travel_ms := int(sim.transport.stair_travel_sec() * 1000.0)
	var samples: Array[Dictionary] = []
	var sample_images: Array[Image] = []
	for direction in ["up", "down"]:
		if direction == "down":
			var arrived := false
			for _second in 60:
				sim.step_second()
				if str(visitor.get("state", "")) == "Arrived":
					arrived = true
					break
			if not arrived:
				_fail("Visitor did not complete the upward stair leg")
				return
			sim.agents.go(visitor, 1, 30.0, "hold")
		var entered_stairs := false
		for _second in 60:
			sim.step_second()
			if str(visitor.get("state", "")) == "Stairs":
				entered_stairs = true
				break
		if not entered_stairs:
			_fail("Visitor did not enter %s stair leg: state=%s" % [direction, str(visitor.get("state", ""))])
			return
		var leg: Dictionary = visitor.legs[int(visitor.legIndex)]
		var expected_stair_x := float(stair.x) + 0.5
		if absf(float(visitor.x) - expected_stair_x) > 0.001 or absf(float(leg.x) - expected_stair_x) > 0.001:
			_fail("Traveler and stair entrance are not aligned: person=%s leg=%s expected=%s" % [str(visitor.x), str(leg.x), str(expected_stair_x)])
			return
		sim.step_second()
		if str(visitor.get("state", "")) != "Stairs":
			_fail("Visitor completed the %s stair leg before the progress sample" % direction)
			return
		var from_line: float = main_ui._floor_base_line(int(leg.from))
		var to_line: float = main_ui._floor_base_line(int(leg.to))
		var traveler_line: float = main_ui._render_person_floor_line(visitor)
		var expected_progress := clampf(1.0 - float(visitor.legTimerMs) / float(travel_ms), 0.0, 1.0)
		if expected_progress <= 0.0 or expected_progress >= 1.0 or not is_equal_approx(traveler_line, lerpf(from_line, to_line, expected_progress)):
			_fail("Traveler foot line did not interpolate within the %s stair leg" % direction)
			return
		var rendered_traveler_x: float = main_ui._render_person_world_x(visitor)
		var expected_traveler_x := _expected_traveler_x(float(visitor.x), int(leg.from), int(leg.to), expected_progress, sim)
		if not is_equal_approx(rendered_traveler_x, expected_traveler_x):
			_fail("Traveler x did not follow the stair profile during %s travel" % direction)
			return
		for zoom_value in [0.25, 0.5, 1.0]:
			var frame := await _capture_world_sample(stair, float(zoom_value))
			if frame.is_empty():
				return
			sample_images.append(frame)
			var zoom_percent := roundi(float(zoom_value) * 100.0)
			samples.append({
				"name": "%s_%d" % [direction, zoom_percent],
				"cameraZoom": main_ui._camera_zoom,
				"personX": float(visitor.x),
				"legX": float(leg.x),
				"state": str(visitor.state),
				"fromFloor": int(leg.from),
				"toFloor": int(leg.to),
				"travelMs": travel_ms,
				"remainingMs": int(visitor.legTimerMs),
				"fromFloorLineY": from_line,
				"toFloorLineY": to_line,
				"interpolatedFloorLineY": traveler_line,
				"expectedProgress": expected_progress,
				"renderedTravelerX": rendered_traveler_x,
				"expectedTravelerX": expected_traveler_x,
				"legXMatchesStairEntry": is_equal_approx(float(visitor.x), expected_stair_x),
			})
	var tile_size := sample_images[0].get_size()
	var column_count := 3
	var sheet := Image.create(tile_size.x * column_count, tile_size.y * ceili(float(sample_images.size()) / float(column_count)), false, Image.FORMAT_RGBA8)
	for image_index in sample_images.size():
		var tile_origin := Vector2i((image_index % column_count) * tile_size.x, (image_index / column_count) * tile_size.y)
		sheet.blit_rect(sample_images[image_index], Rect2i(Vector2i.ZERO, tile_size), tile_origin)
	var absolute_path := ProjectSettings.globalize_path(OUTPUT_PATH)
	DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	if sheet.save_png(absolute_path) != OK:
		_fail("Could not save stair direction contact sheet")
		return
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	var record := {
		"schemaVersion": 1,
		"status": "runtime_renderer_stair_direction_review",
		"captureTool": "tools/capture_vc12_stairs_runtime.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"output": OUTPUT_PATH,
		"outputSha256": FileAccess.get_sha256(absolute_path),
		"captureSizePx": [sheet.get_width(), sheet.get_height()],
		"tileSizePx": [tile_size.x, tile_size.y],
		"tileOrder": ["up_25", "up_50", "up_100", "down_25", "down_50", "down_100"],
		"simulation": {"seed": 431827, "stairId": stair_id, "stairCellX": int(stair.x), "personId": int(visitor.id)},
		"samples": samples,
		"limitations": ["One live Sim traveler completes an upward trip and starts a downward trip; each direction is captured at 25%, 50%, and 100% zoom.", "No candidate art was loaded. Character foot-pixel alignment, occlusion, formal asset approval, and full ART-06/VC-12 acceptance remain unverified. At 25% zoom, the actor marker is only a few screen pixels."],
	}
	var manifest_file := FileAccess.open(ProjectSettings.globalize_path(MANIFEST_PATH), FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write stair capture manifest")
		return
	manifest_file.store_string(JSON.stringify(record, "\t") + "\n")
	manifest_file.close()
	print("Captured runtime stair directions: %s" % OUTPUT_PATH)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _capture_world_sample(stair: Dictionary, zoom_override: float = 0.0) -> Image:
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._refresh()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var stair_x := center_x + (float(stair.x) + 0.5 - 32.0) * 24.0 + 12.0
	var upper_line: float = main_ui._floor_base_line(int(stair.upper))
	var lower_line: float = main_ui._floor_base_line(int(stair.lower))
	if zoom_override > 0.0:
		main_ui._camera_zoom = zoom_override
		var focus := Vector2(stair_x, (upper_line + lower_line) * 0.5)
		main_ui._camera_offset = main_ui._world_view.size * 0.5 - focus * zoom_override
	else:
		main_ui._fit_camera_to_rect(Rect2(Vector2(stair_x - 72.0, upper_line - main_ui._world_floor_step()), Vector2(144.0, lower_line - upper_line + main_ui._world_floor_step())))
	main_ui._world_view.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var full_image := root.get_texture().get_image()
	if full_image.get_size() != CAPTURE_SIZE:
		_fail("Unexpected capture size: %s" % str(full_image.get_size()))
		return Image.new()
	var world_rect: Rect2 = main_ui._world_view.get_global_rect()
	var crop_rect := Rect2i(Vector2i(roundi(world_rect.position.x), roundi(world_rect.position.y)), Vector2i(roundi(world_rect.size.x), roundi(world_rect.size.y)))
	var world_size := Vector2i(roundi(main_ui._world_view.size.x), roundi(main_ui._world_view.size.y))
	if crop_rect.size != world_size or not Rect2i(Vector2i.ZERO, CAPTURE_SIZE).encloses(crop_rect):
		_fail("Unexpected world viewport crop: %s" % str(crop_rect))
		return Image.new()
	var image := Image.create(crop_rect.size.x, crop_rect.size.y, false, Image.FORMAT_RGBA8)
	image.blit_rect(full_image, crop_rect, Vector2i.ZERO)
	return image


func _expected_traveler_x(person_x: float, from_floor: int, to_floor: int, progress: float, sim) -> float:
	var from_index: int = sim.floor_index(from_floor)
	var to_index: int = sim.floor_index(to_floor)
	var flight_progress := progress if from_index < to_index else 1.0 - progress
	var lateral_offset_cells: float
	if flight_progress < 0.08:
		lateral_offset_cells = lerpf(0.0, -0.375, flight_progress / 0.08)
	elif flight_progress > 0.92:
		lateral_offset_cells = lerpf(0.375, 0.0, (flight_progress - 0.92) / 0.08)
	else:
		lateral_offset_cells = lerpf(-0.375, 0.375, (flight_progress - 0.08) / 0.84)
	return person_x + lateral_offset_cells


func _fail(message: String) -> void:
	push_error("VC12_STAIRS_CAPTURE: " + message)
	quit(1)
