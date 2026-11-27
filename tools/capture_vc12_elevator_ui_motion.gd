extends SceneTree
## Capture elevator motion and landing-door states through the real game renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const OUTPUT_PATH := "res://mockups/screenshots/vc12_elevator_ui_motion_6state.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_elevator_ui_motion_6state_manifest.json"
const CANDIDATE_OUTPUT_PATH := "res://mockups/screenshots/vc12_elevator_candidate_motion_6state.png"
const CANDIDATE_MANIFEST_PATH := "res://mockups/screenshots/vc12_elevator_candidate_motion_6state_manifest.json"
const CAPTURE_SIZE := Vector2i(1280, 720)
const SAMPLE_NAMES := ["depart", "mid_travel", "opening_mid", "boarding_open", "closing_mid", "closed"]

var game
var main_ui
var candidate_component_mode := false


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	candidate_component_mode = OS.get_cmdline_user_args().has("--vc12-art-preview-components")
	var output_path: String = CANDIDATE_OUTPUT_PATH if candidate_component_mode else OUTPUT_PATH
	var manifest_path: String = CANDIDATE_MANIFEST_PATH if candidate_component_mode else MANIFEST_PATH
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
	if candidate_component_mode and (main_ui._vc12_candidate_component_textures.size() != 6 or main_ui._vc12_candidate_character_frames.size() != 8):
		_fail("Candidate preview did not load all six structure textures and eight character frames")
		return
	game.set_speed(0)
	var sim = game.sim
	for floor_number in range(2, 11):
		var floor_result: Dictionary = sim.submit("BuildFloor", {"floor": floor_number, "xStart": 24, "xEnd": 39})
		if not bool(floor_result.get("success", false)):
			_fail("Could not build floor %d: %s" % [floor_number, str(floor_result.get("reasonCode", "unknown"))])
			return
	var stops: Array[int] = []
	for floor_number in range(1, 11):
		stops.append(floor_number)
	var elevator_result: Dictionary = sim.submit("BuildElevator", {"x": 30, "minFloor": 1, "maxFloor": 10, "stops": stops})
	if not bool(elevator_result.get("success", false)):
		_fail("Could not build elevator: %s" % str(elevator_result.get("reasonCode", "unknown")))
		return
	var elevator_id := int(elevator_result.affectedIds[0])
	var built := false
	for _second in 200_000:
		sim.step_second()
		if str(sim.shafts[elevator_id].lifecycle) == "Operating":
			built = true
			break
	if not built:
		_fail("Elevator construction did not complete")
		return
	var visitor: Dictionary = sim.agents.spawn("visitor")
	visitor["state"] = "Walking"
	visitor["floor"] = 1
	visitor["x"] = 31.0
	sim.agents.go(visitor, 10, 36.0, "hold")
	var shaft: Dictionary = sim.shafts[elevator_id]
	var moving := false
	for _second in 120:
		sim.step_second()
		if str(shaft.state) == "Moving":
			moving = true
			break
	if not moving:
		_fail("Elevator did not start the 1F to 10F trip")
		return
	var elevator_depart_ms := int(shaft.departMs)
	var elevator_arrive_ms := int(shaft.arriveMs)
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._refresh()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var shaft_x := center_x + (float(shaft.x) - 32.0) * 24.0
	var top_line: float = main_ui._floor_base_line(int(shaft.top))
	var bottom_line: float = main_ui._floor_base_line(int(shaft.bottom))
	main_ui._fit_camera_to_rect(Rect2(Vector2(shaft_x - 72.0, top_line - main_ui._world_floor_step()), Vector2(144.0, bottom_line - top_line + main_ui._world_floor_step())))
	var depart_image := await _capture_world_sample(sim, shaft, "depart", int(sim.time_ms))
	if depart_image.is_empty():
		return
	var depart_record := _sample_record(sim, shaft, "depart", int(sim.time_ms))
	for _second in 9:
		sim.step_second()
	var stage_samples: Array[Dictionary] = []
	var movement_image := await _capture_world_sample(sim, shaft, "mid_travel", int(sim.time_ms))
	if movement_image.is_empty():
		return
	var movement_record := _sample_record(sim, shaft, "mid_travel", int(sim.time_ms))
	var car_pixel_rect := _car_pixel_rect(sim, shaft, int(sim.time_ms))
	var visitor_marker_pixels := _count_visitor_marker_pixels(movement_image, car_pixel_rect)
	movement_record["visibleVisitorMarkerPixels"] = visitor_marker_pixels
	movement_record["carRectPx"] = [car_pixel_rect.position.x, car_pixel_rect.position.y, car_pixel_rect.size.x, car_pixel_rect.size.y]
	movement_record["riderMarkerVisibility"] = "visible_inside_car" if visitor_marker_pixels > 0 else "occluded_by_candidate_landing_door"
	if movement_record.passengerIds.is_empty() or str(movement_record.personStates.get(str(visitor.id), "")) != "Riding" or (visitor_marker_pixels <= 0 and not candidate_component_mode):
		_fail("Riding passenger is not visible inside the moving car rect %s (passengers=%s pink pixels=%d)" % [str(car_pixel_rect), str(movement_record.passengerIds), visitor_marker_pixels])
		return
	stage_samples.append(movement_record)
	while str(shaft.state) != "Opening":
		sim.step_second()
		if int(sim.time_ms) > int(shaft.arriveMs) + 1_000:
			_fail("Elevator did not enter Opening at arrival")
			return
	var opening_mid_ms := int(shaft.arriveMs) + 1_000
	var opening_image := await _capture_world_sample(sim, shaft, "opening_mid", opening_mid_ms)
	if opening_image.is_empty():
		return
	var opening_record := _sample_record(sim, shaft, "opening_mid", opening_mid_ms)
	var opening_car_rect := _car_pixel_rect(sim, shaft, opening_mid_ms)
	var opening_marker_pixels := _count_visitor_marker_pixels(opening_image, opening_car_rect)
	opening_record["carRectPx"] = [opening_car_rect.position.x, opening_car_rect.position.y, opening_car_rect.size.x, opening_car_rect.size.y]
	opening_record["visibleRidingVisitorMarkerPixels"] = opening_marker_pixels
	if opening_record.passengerIds.has(int(visitor.id)) and (str(opening_record.personStates.get(str(visitor.id), "")) != "Riding" or opening_marker_pixels <= 0):
		_fail("Riding visitor is not visible inside the half-open car rect %s (passengers=%s pink pixels=%d)" % [str(opening_car_rect), str(opening_record.passengerIds), opening_marker_pixels])
		return
	stage_samples.append(opening_record)
	var entered_boarding := false
	for _second in 10:
		if str(shaft.state) == "Boarding":
			entered_boarding = true
			break
		sim.step_second()
	if not entered_boarding:
		_fail("Elevator did not enter Boarding after Opening")
		return
	var boarding_image := await _capture_world_sample(sim, shaft, "boarding_open", int(sim.time_ms))
	if boarding_image.is_empty():
		return
	var boarding_record := _sample_record(sim, shaft, "boarding_open", int(sim.time_ms))
	var boarding_car_rect := _car_pixel_rect(sim, shaft, int(sim.time_ms))
	var alighting_marker_pixels := _count_visitor_marker_pixels(boarding_image, boarding_car_rect)
	boarding_record["carRectPx"] = [boarding_car_rect.position.x, boarding_car_rect.position.y, boarding_car_rect.size.x, boarding_car_rect.size.y]
	boarding_record["visibleAlightingVisitorMarkerPixels"] = alighting_marker_pixels
	if boarding_record.alightingIds.has(int(visitor.id)) and (str(boarding_record.personStates.get(str(visitor.id), "")) != "Riding" or alighting_marker_pixels <= 0):
		_fail("Alighting visitor is not visible inside the fully open car rect %s (alighting=%s pink pixels=%d)" % [str(boarding_car_rect), str(boarding_record.alightingIds), alighting_marker_pixels])
		return
	stage_samples.append(boarding_record)
	while str(shaft.state) != "Closing":
		sim.step_second()
		if int(sim.time_ms) > int(shaft.arriveMs) + 20_000:
			_fail("Elevator did not enter Closing after boarding")
			return
	var closing_mid_ms := int(shaft.departMs) + 1_000
	var closing_image := await _capture_world_sample(sim, shaft, "closing_mid", closing_mid_ms)
	if closing_image.is_empty():
		return
	stage_samples.append(_sample_record(sim, shaft, "closing_mid", closing_mid_ms))
	var closed := false
	for _second in 10:
		sim.step_second()
		if str(shaft.state) != "Closing":
			closed = true
			break
	if not closed:
		_fail("Elevator doors did not finish closing")
		return
	var closed_image := await _capture_world_sample(sim, shaft, "closed", int(sim.time_ms))
	if closed_image.is_empty():
		return
	stage_samples.append(_sample_record(sim, shaft, "closed", int(sim.time_ms)))
	var full_samples: Array[Dictionary] = [depart_record]
	full_samples.append(stage_samples[0])
	full_samples.append(stage_samples[1])
	full_samples.append(stage_samples[2])
	full_samples.append(stage_samples[3])
	full_samples.append(stage_samples[4])
	var tile_size := Vector2i(roundi(main_ui._world_view.size.x), roundi(main_ui._world_view.size.y))
	var sheet := Image.create(tile_size.x * 3, tile_size.y * 2, false, Image.FORMAT_RGBA8)
	for index in range(SAMPLE_NAMES.size()):
		var tile_path := "user://vc12_elevator_%s.png" % SAMPLE_NAMES[index]
		var tile_file := FileAccess.open(tile_path, FileAccess.READ)
		if tile_file == null:
			_fail("Could not load temporary tile %s" % tile_path)
			return
		var tile := Image.new()
		var load_error := tile.load_png_from_buffer(tile_file.get_buffer(tile_file.get_length()))
		tile_file.close()
		if load_error != OK or tile.get_size() != tile_size:
			_fail("Invalid captured viewport tile %s" % tile_path)
			return
		sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, tile_size), Vector2i((index % 3) * tile_size.x, (index / 3) * tile_size.y))
	var output_absolute := ProjectSettings.globalize_path(output_path)
	DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	var save_error := sheet.save_png(output_absolute)
	if save_error != OK:
		_fail("Could not save contact sheet: %s" % str(save_error))
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_component_renderer_motion_review" if candidate_component_mode else "runtime_renderer_motion_review",
		"captureTool": "tools/capture_vc12_elevator_ui_motion.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"captureSizePx": [tile_size.x * 3, tile_size.y * 2],
		"tileSizePx": [tile_size.x, tile_size.y],
		"tileOrder": SAMPLE_NAMES,
		"output": output_path,
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"simulation": {"seed": 314159, "elevatorId": elevator_id, "fromFloor": 1, "toFloor": 10, "travelMs": elevator_arrive_ms - elevator_depart_ms},
		"previewLayerOrder": "candidate mode draws shaft background, car, and rider before opaque landing-door textures; default mode uses code-drawn doors.",
		"samples": full_samples,
		"limitations": [
			"Uses one synthetic passenger. Candidate mode previews local unapproved component/character art only; it does not register assets for runtime use.",
			"This captures car interpolation, opening/boarding/closing door animation, and the final closed state in the game renderer. Candidate closed-door artwork occludes the car and rider at the sampled mid-travel frame; door/window design and layer treatment need review. Stair animation and formal art approval remain unverified.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(manifest_path)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write motion manifest")
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	for name in SAMPLE_NAMES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://vc12_elevator_%s.png" % name))
	print("Captured %s elevator motion and landing-door states: %s" % ["candidate" if candidate_component_mode else "runtime", output_path])
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _capture_world_sample(sim, shaft: Dictionary, sample_name: String, render_time_ms: int) -> Image:
	var previous_sim_time := int(sim.time_ms)
	sim.time_ms = render_time_ms
	main_ui._refresh()
	main_ui._world_view.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var full_image := root.get_texture().get_image()
	if full_image.get_size() != CAPTURE_SIZE:
		_fail("Unexpected full capture size: %s" % full_image.get_size())
		return Image.new()
	var world_rect: Rect2 = main_ui._world_view.get_global_rect()
	var crop_rect := Rect2i(Vector2i(roundi(world_rect.position.x), roundi(world_rect.position.y)), Vector2i(roundi(world_rect.size.x), roundi(world_rect.size.y)))
	var expected_world_size := Vector2i(roundi(main_ui._world_view.size.x), roundi(main_ui._world_view.size.y))
	if crop_rect.size != expected_world_size or not Rect2i(Vector2i.ZERO, CAPTURE_SIZE).encloses(crop_rect):
		_fail("Unexpected world viewport crop: %s" % str(crop_rect))
		return Image.new()
	var crop := Image.create(crop_rect.size.x, crop_rect.size.y, false, Image.FORMAT_RGBA8)
	crop.blit_rect(full_image, crop_rect, Vector2i.ZERO)
	sim.time_ms = previous_sim_time
	main_ui._refresh()
	var temporary_path := ProjectSettings.globalize_path("user://vc12_elevator_%s.png" % sample_name)
	var save_error := crop.save_png(temporary_path)
	if save_error != OK:
		_fail("Could not save temporary sample: %s" % str(save_error))
		return Image.new()
	return crop


func _sample_record(sim, shaft: Dictionary, sample_name: String, render_time_ms: int) -> Dictionary:
	var door_open_fraction: float = sim.transport.door_open_fraction(shaft, int(shaft.floor), float(render_time_ms))
	var passenger_ids: Array[int] = []
	for raw_id in shaft.get("passengers", []):
		passenger_ids.append(int(raw_id))
	var alighting_ids: Array[int] = []
	for raw_id in shaft.get("alighting", []):
		alighting_ids.append(int(raw_id))
	var person_states: Dictionary = {}
	for field in ["passengers", "boarding", "alighting"]:
		for raw_id in shaft.get(field, []):
			var person_id := int(raw_id)
			if sim.persons.has(person_id):
				person_states[str(person_id)] = str(sim.persons[person_id].get("state", ""))
	return {
		"name": sample_name,
		"renderTimeMs": render_time_ms,
		"carFloorIndex": sim.transport.car_position(shaft, float(render_time_ms)),
		"shaftState": str(shaft.state),
		"doorOpenFraction": door_open_fraction,
		"doorsOpen": door_open_fraction > 0.0,
		"passengerIds": passenger_ids,
		"alightingIds": alighting_ids,
		"personStates": person_states,
	}


func _car_pixel_rect(sim, shaft: Dictionary, render_time_ms: int) -> Rect2i:
	var area: Vector2 = main_ui._world_view.size
	var center_x := area.x / 2.0
	var world_x := center_x + (float(shaft.x) - 32.0) * 24.0
	var car_index: float = sim.transport.car_position(shaft, float(render_time_ms))
	var car_floor_line: float = area.y - main_ui._world_ground_height() - car_index * main_ui._world_floor_step()
	var world_rect: Rect2
	if candidate_component_mode:
		var source_scale := 24.0 / 128.0
		world_rect = Rect2(
			Vector2(world_x + 128.0 * source_scale - 32.0 * source_scale, car_floor_line - 104.0 * source_scale),
			Vector2(64.0 * source_scale, 104.0 * source_scale)
		)
	else:
		var car_height := 30.0
		var car_y: float = car_floor_line - (car_height + main_ui._world_floor_thickness())
		world_rect = Rect2(Vector2(world_x + 4.0, car_y), Vector2(40.0, car_height))
	var screen_position: Vector2 = world_rect.position * main_ui._camera_zoom + main_ui._camera_offset
	var screen_size: Vector2 = world_rect.size * main_ui._camera_zoom
	var rect := Rect2i(Vector2i(floori(screen_position.x), floori(screen_position.y)), Vector2i(ceili(screen_size.x), ceili(screen_size.y)))
	return rect.intersection(Rect2i(Vector2i.ZERO, image_size()))


func image_size() -> Vector2i:
	return Vector2i(roundi(main_ui._world_view.size.x), roundi(main_ui._world_view.size.y))


func _count_visitor_marker_pixels(image: Image, region: Rect2i) -> int:
	var matches := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.r > 0.48 and pixel.r < 0.86 and pixel.g > 0.16 and pixel.g < 0.46 and pixel.b > 0.22 and pixel.b < 0.56 and pixel.r > pixel.g * 1.35:
				matches += 1
	return matches


func _fail(message: String) -> void:
	push_error("VC12_ELEVATOR_CAPTURE: " + message)
	quit(1)
