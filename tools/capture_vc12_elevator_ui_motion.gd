extends SceneTree
## Capture elevator motion and landing-door states through the real game renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const CharacterStateRenderer = preload("res://src/ui/character_state_renderer.gd")
const OUTPUT_PATH := "res://mockups/screenshots/vc12_elevator_ui_motion_6state.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_elevator_ui_motion_6state_manifest.json"
const CANDIDATE_OUTPUT_PATH := "res://mockups/screenshots/vc12_elevator_candidate_motion_6state.png"
const CANDIDATE_MANIFEST_PATH := "res://mockups/screenshots/vc12_elevator_candidate_motion_6state_manifest.json"
const RIDER_INTEGRATION_OUTPUT_PATH := "res://mockups/screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344.png"
const RIDER_INTEGRATION_MANIFEST_PATH := "res://mockups/screenshots/vc12_character_riding_idle_actual_sim_sequence_344x344_manifest.json"
const WALK_INTEGRATION_OUTPUT_PATH := "res://mockups/screenshots/vc12_character_walk_actual_sim_sequence_344x344.png"
const WALK_INTEGRATION_MANIFEST_PATH := "res://mockups/screenshots/vc12_character_walk_actual_sim_sequence_344x344_manifest.json"
const CAPTURE_SIZE := Vector2i(1280, 720)
const SAMPLE_NAMES := ["depart", "mid_travel", "opening_mid", "boarding_open", "closing_mid", "closed"]

var game
var main_ui
var candidate_component_mode := false
var rider_integration_mode := false
var walk_integration_mode := false


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var command_line_args := OS.get_cmdline_user_args()
	rider_integration_mode = command_line_args.has("--vc12-art-preview-rider-integration")
	walk_integration_mode = command_line_args.has("--vc12-art-preview-walk-integration")
	candidate_component_mode = command_line_args.has("--vc12-art-preview-components") or rider_integration_mode or walk_integration_mode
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
	if candidate_component_mode and (main_ui._vc12_candidate_component_textures.size() != 6 or main_ui._vc12_candidate_character_frames.size() != 8 or (rider_integration_mode and main_ui._vc12_candidate_idle_frames.size() != 4)):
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
	visitor["x"] = 25.0 if walk_integration_mode else 31.0
	sim.agents.go(visitor, 10, 36.0, "hold")
	if walk_integration_mode and not await _capture_actual_walk_sequence(sim, int(visitor.id)):
		return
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
	if opening_record.passengerIds.has(int(visitor.id)) and (str(opening_record.personStates.get(str(visitor.id), "")) != "Riding" or (opening_marker_pixels <= 0 and not candidate_component_mode)):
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
	if boarding_record.alightingIds.has(int(visitor.id)) and (str(boarding_record.personStates.get(str(visitor.id), "")) != "Riding" or (alighting_marker_pixels <= 0 and not candidate_component_mode)):
		_fail("Alighting visitor is not visible inside the fully open car rect %s (alighting=%s pink pixels=%d)" % [str(boarding_car_rect), str(boarding_record.alightingIds), alighting_marker_pixels])
		return
	if rider_integration_mode and not await _capture_actual_rider_sequence(sim, shaft, int(visitor.id)):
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


func _capture_actual_rider_sequence(sim, shaft: Dictionary, person_id: int) -> bool:
	const FRAME_COUNT := 4
	const FRAME_INTERVAL_MS := 250
	const CROP_SIZE := 96
	const TILE_SIZE := 160
	const BOARD_GAP := 8
	var person: Dictionary = sim.persons.get(person_id, {})
	var actual_state := str(person.get("state", ""))
	var passenger_ids: Array[int] = []
	for raw_id in shaft.get("passengers", []):
		passenger_ids.append(int(raw_id))
	var alighting_ids: Array[int] = []
	for raw_id in shaft.get("alighting", []):
		alighting_ids.append(int(raw_id))
	if actual_state != "Riding" or (not passenger_ids.has(person_id) and not alighting_ids.has(person_id)):
		_fail("Actual Sim rider is not in the car during open-door dwell (state=%s passengers=%s alighting=%s)" % [actual_state, str(passenger_ids), str(alighting_ids)])
		return false
	var render_ms := int(sim.time_ms)
	var car_rect := _car_world_rect(sim, shaft, render_ms)
	main_ui._fit_camera_to_rect(car_rect.grow(48.0))
	var crops: Array[Image] = []
	var frame_records: Array[Dictionary] = []
	var first_render_time_ms := render_ms
	for frame_index in FRAME_COUNT:
		var sample_time_ms := render_ms + frame_index * FRAME_INTERVAL_MS
		var world_image: Image = await _capture_world_sample(sim, shaft, "rider_integration_%d" % frame_index, sample_time_ms)
		if world_image.is_empty():
			return false
		var camera_point: Vector2 = main_ui._camera_offset + car_rect.get_center() * main_ui._camera_zoom
		var crop_rect := Rect2i(Vector2i(roundi(camera_point.x) - CROP_SIZE / 2, roundi(camera_point.y) - CROP_SIZE / 2), Vector2i(CROP_SIZE, CROP_SIZE))
		if not Rect2i(Vector2i.ZERO, world_image.get_size()).encloses(crop_rect):
			_fail("Actual rider crop is outside the world viewport: %s" % str(crop_rect))
			return false
		var crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
		crop.blit_rect(world_image, crop_rect, Vector2i.ZERO)
		crops.append(crop)
		frame_records.append({
			"renderTimeMs": sample_time_ms,
			"idleSheetFrameIndex": frame_index,
			"shaftState": str(shaft.state),
			"personState": str(sim.persons.get(person_id, {}).get("state", "")),
			"doorOpenFraction": sim.transport.door_open_fraction(shaft, int(shaft.floor), float(sample_time_ms)),
			"carFloorIndex": sim.transport.car_position(shaft, float(sample_time_ms)),
			"cropPx": [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y],
			"cropSha256": _image_sha256(crop),
		})
		if frame_index == 0:
			first_render_time_ms = sample_time_ms
	var unique_hashes: Dictionary = {}
	for record in frame_records:
		unique_hashes[str(record.cropSha256)] = true
	if unique_hashes.size() != FRAME_COUNT:
		_fail("Actual Sim rider capture did not show four distinct rendered frames")
		return false
	var previous_state := str(sim.persons[person_id].get("state", ""))
	sim.persons[person_id]["state"] = "Outside"
	var without_rider_image: Image = await _capture_world_sample(sim, shaft, "rider_integration_without_actor", first_render_time_ms)
	sim.persons[person_id]["state"] = previous_state
	if without_rider_image.is_empty():
		return false
	var first_crop: Image = crops[0]
	var camera_point: Vector2 = main_ui._camera_offset + car_rect.get_center() * main_ui._camera_zoom
	var first_crop_rect := Rect2i(Vector2i(roundi(camera_point.x) - CROP_SIZE / 2, roundi(camera_point.y) - CROP_SIZE / 2), Vector2i(CROP_SIZE, CROP_SIZE))
	var without_rider_crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
	without_rider_crop.blit_rect(without_rider_image, first_crop_rect, Vector2i.ZERO)
	var changed_pixel_count := _count_changed_pixels(first_crop, without_rider_crop)
	if changed_pixel_count == 0:
		_fail("Candidate rider rendered crop is identical after hiding the Sim actor")
		return false
	var board_size := TILE_SIZE * 2 + BOARD_GAP * 3
	var board := Image.create(board_size, board_size, false, Image.FORMAT_RGBA8)
	board.fill(Color("#f4f1ea"))
	for frame_index in FRAME_COUNT:
		var tile := Image.new()
		tile.copy_from(crops[frame_index])
		tile.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)
		var tile_position := Vector2i(BOARD_GAP + (frame_index % 2) * (TILE_SIZE + BOARD_GAP), BOARD_GAP + floori(float(frame_index) / 2.0) * (TILE_SIZE + BOARD_GAP))
		board.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), tile_position)
	var output_absolute := ProjectSettings.globalize_path(RIDER_INTEGRATION_OUTPUT_PATH)
	if board.save_png(output_absolute) != OK:
		_fail("Could not save actual Sim rider sequence")
		return false
	var manifest := {
		"schemaVersion": 1,
		"status": "actual_sim_candidate_character_review_only",
		"runtimeAssetRegistryChanged": false,
		"captureTool": "tools/capture_vc12_elevator_ui_motion.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"output": RIDER_INTEGRATION_OUTPUT_PATH,
		"outputSizePx": [board_size, board_size],
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceCandidateSheet": "res://mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png",
		"sourceCandidateSheetSha256": FileAccess.get_sha256(ProjectSettings.globalize_path("res://mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png")),
		"cameraZoom": main_ui._camera_zoom,
		"floorMapping": {"stepPx": main_ui._world_floor_step(), "bandPx": main_ui._world_floor_thickness()},
		"simulation": {"seed": 314159, "elevatorId": int(shaft.id), "fromFloor": 1, "toFloor": 10, "riderId": person_id, "personState": actual_state, "passengerIds": passenger_ids, "alightingIds": alighting_ids, "openDoorState": str(shaft.state)},
		"fps": 1000.0 / float(FRAME_INTERVAL_MS),
		"loop": true,
		"frames": frame_records,
		"uniqueRenderedCropCount": unique_hashes.size(),
		"pixelsChangedWhenActorHidden": changed_pixel_count,
		"limitations": [
			"The rider and elevator trip are produced by the seeded game simulation; this capture covers the open-door alighting dwell only.",
			"The idle sheet remains an unapproved candidate. This does not establish character style/rights acceptance, final car foreground masking, or runtime asset registration.",
			"ART-03/ART-06/VC-12 acceptance remains open.",
		],
	}
	var manifest_file := FileAccess.open(ProjectSettings.globalize_path(RIDER_INTEGRATION_MANIFEST_PATH), FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write actual Sim rider manifest")
		return false
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	for frame_index in FRAME_COUNT:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://vc12_elevator_rider_integration_%d.png" % frame_index))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://vc12_elevator_rider_integration_without_actor.png"))
	print("Captured idle frames for actual Sim rider %d: %s" % [person_id, RIDER_INTEGRATION_OUTPUT_PATH])
	return true


func _capture_actual_walk_sequence(sim, person_id: int) -> bool:
	const FRAME_COUNT := 4
	const FRAME_INTERVAL_MS := 100
	const CROP_SIZE := 96
	const TILE_SIZE := 160
	const BOARD_GAP := 8
	var person: Dictionary = sim.persons.get(person_id, {})
	var legs: Array = person.get("legs", [])
	var leg_index := int(person.get("legIndex", -1))
	if str(person.get("state", "")) != "Walking" or leg_index < 0 or leg_index >= legs.size() or str(legs[leg_index].get("type", "")) != "walk":
		_fail("Actual Sim visitor is not on a walk leg (person=%s)" % str(person))
		return false
	var leg: Dictionary = legs[leg_index]
	var start_x := float(person.get("x", 0.0))
	var target_x := float(leg.get("x", start_x))
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._left_panel_scroll.hide()
	main_ui._right_panel_scroll.hide()
	await process_frame
	await process_frame
	var area: Vector2 = main_ui._world_view.size
	var center_x := area.x / 2.0 + (start_x - 32.0) * 24.0 + 12.0
	var floor_line: float = main_ui._floor_base_line(int(person.get("floor", 1)))
	var sprite_scale := 24.0 / 128.0
	var sprite_rect := Rect2(Vector2(center_x - 48.0 * sprite_scale, floor_line - 88.0 * sprite_scale), Vector2(96.0 * sprite_scale, 96.0 * sprite_scale))
	main_ui._fit_camera_to_rect(sprite_rect.grow(64.0))
	var old_speed: int = int(game.speed)
	var old_accumulator: float = float(game.accumulator)
	game.set_process(false)
	game.speed = 1
	var world_images: Array[Image] = []
	var records: Array[Dictionary] = []
	for frame_index in FRAME_COUNT:
		var interpolation_ms := float(frame_index * FRAME_INTERVAL_MS)
		game.accumulator = interpolation_ms / 1000.0
		var world_image: Image = await _capture_world_sample(sim, sim.shafts.values()[0], "walk_integration_%d" % frame_index, int(sim.time_ms))
		if world_image.is_empty():
			game.speed = old_speed
			game.accumulator = old_accumulator
			game.set_process(true)
			return false
		world_images.append(world_image)
		var projected_position_x: float = CharacterStateRenderer.interpolated_walk_x("Walking", start_x, target_x, interpolation_ms, float(sim.transport.WALK_CELLS_PER_SEC))
		records.append({
			"simulationTimeMs": int(sim.time_ms),
			"interpolationMs": interpolation_ms,
			"walkFrameIndex": frame_index,
			"personId": person_id,
			"personState": str(person.get("state", "")),
			"walkLegIndex": leg_index,
			"positionX": projected_position_x,
			"targetX": target_x,
			"projectedWorldPositionX": projected_position_x,
		})
	var previous_state := str(person.get("state", ""))
	person["state"] = "Outside"
	game.accumulator = 0.0
	var without_actor_image: Image = await _capture_world_sample(sim, sim.shafts.values()[0], "walk_integration_without_actor", int(sim.time_ms))
	person["state"] = previous_state
	game.speed = old_speed
	game.accumulator = old_accumulator
	game.set_process(true)
	if without_actor_image.is_empty():
		return false
	var min_actor_x := world_images[0].get_width()
	var min_actor_y := world_images[0].get_height()
	var max_actor_x := -1
	var max_actor_y := -1
	var changed_pixel_count := 0
	for y in without_actor_image.get_height():
		for x in without_actor_image.get_width():
			if world_images[0].get_pixel(x, y) == without_actor_image.get_pixel(x, y):
				continue
			changed_pixel_count += 1
			min_actor_x = mini(min_actor_x, x)
			min_actor_y = mini(min_actor_y, y)
			max_actor_x = maxi(max_actor_x, x)
			max_actor_y = maxi(max_actor_y, y)
	var actor_bounds := Rect2i(Vector2i(min_actor_x, min_actor_y), Vector2i(max_actor_x - min_actor_x + 1, max_actor_y - min_actor_y + 1))
	if changed_pixel_count <= 0 or actor_bounds.size.x <= 0 or actor_bounds.size.y <= 0:
		_fail("Actual Sim walk capture did not change when the actor was hidden")
		return false
	var crop_center := Vector2(actor_bounds.position) + actor_bounds.size / 2.0
	var crop_rect := Rect2i(Vector2i(roundi(crop_center.x) - CROP_SIZE / 2, roundi(crop_center.y) - CROP_SIZE / 2), Vector2i(CROP_SIZE, CROP_SIZE))
	if not Rect2i(Vector2i.ZERO, world_images[0].get_size()).encloses(crop_rect):
		_fail("Detected Sim walk actor is outside the world viewport crop: %s" % str(crop_rect))
		return false
	var crops: Array[Image] = []
	for frame_index in FRAME_COUNT:
		var crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
		crop.blit_rect(world_images[frame_index], crop_rect, Vector2i.ZERO)
		crops.append(crop)
		records[frame_index]["cropPx"] = [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y]
		records[frame_index]["cropSha256"] = _image_sha256(crop)
	var unique_hashes: Dictionary = {}
	for record in records:
		unique_hashes[str(record.cropSha256)] = true
	if unique_hashes.size() != FRAME_COUNT:
		_fail("Actual Sim walk capture did not produce four distinct rendered crops")
		return false
	var board_size := TILE_SIZE * 2 + BOARD_GAP * 3
	var board := Image.create(board_size, board_size, false, Image.FORMAT_RGBA8)
	board.fill(Color("#f4f1ea"))
	for frame_index in FRAME_COUNT:
		var tile := Image.new()
		tile.copy_from(crops[frame_index])
		tile.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)
		var tile_position := Vector2i(BOARD_GAP + (frame_index % 2) * (TILE_SIZE + BOARD_GAP), BOARD_GAP + floori(float(frame_index) / 2.0) * (TILE_SIZE + BOARD_GAP))
		board.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), tile_position)
	var output_absolute := ProjectSettings.globalize_path(WALK_INTEGRATION_OUTPUT_PATH)
	if board.save_png(output_absolute) != OK:
		_fail("Could not save actual Sim walk sequence")
		return false
	var manifest := {
		"schemaVersion": 1,
		"status": "actual_sim_candidate_character_review_only",
		"runtimeAssetRegistryChanged": false,
		"captureTool": "tools/capture_vc12_elevator_ui_motion.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"output": WALK_INTEGRATION_OUTPUT_PATH,
		"outputSizePx": [board_size, board_size],
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceCandidateSheet": "res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png",
		"sourceCandidateSheetSha256": FileAccess.get_sha256(ProjectSettings.globalize_path("res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png")),
		"cameraZoom": main_ui._camera_zoom,
		"floorMapping": {"stepPx": main_ui._world_floor_step(), "bandPx": main_ui._world_floor_thickness()},
		"simulation": {"seed": 314159, "personId": person_id, "personState": str(person.get("state", "")), "legIndex": leg_index, "walkStartX": start_x, "walkTargetX": target_x, "walkCellsPerSecond": sim.transport.WALK_CELLS_PER_SEC, "floor": int(person.get("floor", 1))},
		"fps": 1000.0 / float(FRAME_INTERVAL_MS),
		"loop": true,
		"frames": records,
		"uniqueRenderedCropCount": unique_hashes.size(),
		"detectedActorBoundsPx": [actor_bounds.position.x, actor_bounds.position.y, actor_bounds.size.x, actor_bounds.size.y],
		"pixelsChangedWhenActorHidden": changed_pixel_count,
		"limitations": [
			"The visitor and walk leg are generated by the seeded game simulation; fractional game-time is injected into the renderer fixture while the world state stays fixed.",
			"The walk sheet remains an unapproved candidate. This does not establish style/rights approval, full route quality, or runtime asset registration.",
			"ART-03/ART-05/VC-12 acceptance remains open.",
		],
	}
	var manifest_file := FileAccess.open(ProjectSettings.globalize_path(WALK_INTEGRATION_MANIFEST_PATH), FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write actual Sim walk manifest")
		return false
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	for frame_index in FRAME_COUNT:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://vc12_elevator_walk_integration_%d.png" % frame_index))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://vc12_elevator_walk_integration_without_actor.png"))
	print("Captured walk candidate for actual Sim visitor %d: %s" % [person_id, WALK_INTEGRATION_OUTPUT_PATH])
	return true


func _car_world_rect(sim, shaft: Dictionary, render_time_ms: int) -> Rect2:
	var area: Vector2 = main_ui._world_view.size
	var world_x := area.x / 2.0 + (float(shaft.x) - 32.0) * 24.0
	var floor_line: float = area.y - main_ui._world_ground_height() - sim.transport.car_position(shaft, float(render_time_ms)) * main_ui._world_floor_step()
	var source_scale := 24.0 / 128.0
	return Rect2(Vector2(world_x + 128.0 * source_scale - 32.0 * source_scale, floor_line - 104.0 * source_scale), Vector2(64.0 * source_scale, 104.0 * source_scale))


func _image_sha256(image: Image) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(image.get_data())
	return context.finish().hex_encode()


func _count_changed_pixels(first: Image, second: Image) -> int:
	var changed := 0
	for y in first.get_height():
		for x in first.get_width():
			if first.get_pixel(x, y) != second.get_pixel(x, y):
				changed += 1
	return changed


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
