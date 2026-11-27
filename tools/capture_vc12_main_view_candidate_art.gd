extends SceneTree
## Capture unapproved facility candidates inside the actual game UI renderer.

const SCENE_PATH := "res://scenes/main.tscn"
const ElevatorPassengerRenderer = preload("res://src/ui/elevator_passenger_renderer.gd")
const OUTPUT_FIT_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720.png"
const MANIFEST_FIT_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_1280x720_manifest.json"
const OUTPUT_PRESERVE_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720.png"
const MANIFEST_PRESERVE_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720_manifest.json"
const OUTPUT_MATCH_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720.png"
const MANIFEST_MATCH_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720_manifest.json"
const OUTPUT_COMPONENTS_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_components_1280x720.png"
const MANIFEST_COMPONENTS_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_components_1280x720_manifest.json"
const OUTPUT_FOREGROUND_PATH := "res://mockups/screenshots/vc12_main_view_foreground_occlusion_1280x720.png"
const MANIFEST_FOREGROUND_PATH := "res://mockups/screenshots/vc12_main_view_foreground_occlusion_1280x720_manifest.json"
const OUTPUT_FOREGROUND_BASELINE_PATH := "res://mockups/screenshots/vc12_main_view_foreground_occlusion_baseline_1280x720.png"
const FOREGROUND_REVIEW_MANIFEST_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review/manifest.json"
const OUTPUT_WALK_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_walk_candidate_v7_game_render_sequence_760x427.png"
const MANIFEST_WALK_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_walk_candidate_v7_game_render_sequence_760x427_manifest.json"
const OUTPUT_CHARACTER_STATE_PATH := "res://mockups/screenshots/vc12_character_state_candidate_v2_1280x720.png"
const MANIFEST_CHARACTER_STATE_PATH := "res://mockups/screenshots/vc12_character_state_candidate_v2_1280x720_manifest.json"
const OUTPUT_SIT_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_sit_candidate_v2_game_render_sequence_759x427.png"
const MANIFEST_SIT_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_sit_candidate_v2_game_render_sequence_manifest.json"
const OUTPUT_RIDER_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_riding_idle_candidate_v1_game_render_sequence_344x344.png"
const MANIFEST_RIDER_SEQUENCE_PATH := "res://mockups/screenshots/vc12_character_riding_idle_candidate_v1_game_render_sequence_344x344_manifest.json"
const OUTPUT_GRID_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_3x3_1280x720.png"
const MANIFEST_GRID_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_3x3_1280x720_manifest.json"
const OUTPUT_GRID_LEGACY_64PX_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_3x3_legacy_64px_floor_scale_1280x720.png"
const MANIFEST_GRID_LEGACY_64PX_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_3x3_legacy_64px_floor_scale_1280x720_manifest.json"
const OUTPUT_GRID_LOBBY_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/main_view_3x3_1280x720.png"
const MANIFEST_GRID_LOBBY_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/main_view_3x3_1280x720_manifest.json"
const OUTPUT_SIX_FLOOR_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_six_floor_1280x720.png"
const MANIFEST_SIX_FLOOR_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_six_floor_1280x720_manifest.json"
const OUTPUT_POWER_V3_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v3_six_floor_1280x720.png"
const MANIFEST_POWER_V3_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v3_six_floor_1280x720_manifest.json"
const POWER_V3_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v3.png"
const OUTPUT_POWER_V4_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v4_six_floor_1280x720.png"
const MANIFEST_POWER_V4_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v4_six_floor_1280x720_manifest.json"
const POWER_V4_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v4.png"
const OUTPUT_POWER_V5_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v5_six_floor_1280x720.png"
const MANIFEST_POWER_V5_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v5_six_floor_1280x720_manifest.json"
const POWER_V5_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v5.png"
const OUTPUT_POWER_V6_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v6_six_floor_1280x720.png"
const MANIFEST_POWER_V6_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v6_six_floor_1280x720_manifest.json"
const POWER_V6_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v6.png"
const OUTPUT_POWER_V7_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v7_six_floor_1280x720.png"
const MANIFEST_POWER_V7_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v7_six_floor_1280x720_manifest.json"
const POWER_V7_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v7.png"
const OUTPUT_POWER_V8_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v8_six_floor_1280x720.png"
const MANIFEST_POWER_V8_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v8_six_floor_1280x720_manifest.json"
const POWER_V8_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v8.png"
const OUTPUT_POWER_V9_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v9_six_floor_1280x720.png"
const MANIFEST_POWER_V9_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_power_v9_six_floor_1280x720_manifest.json"
const POWER_V9_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v9.png"
const OUTPUT_S2_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_s2_1280x720.png"
const MANIFEST_S2_PATH := "res://mockups/screenshots/vc12_main_view_candidate_art_s2_1280x720_manifest.json"
const LOBBY_FLAT_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidate_v2.png"
const EXPECTED_SIZE := Vector2i(1280, 720)
const FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
	{"id": "office", "floor": 1, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "apartment", "floor": 1, "x": 34, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
	{"id": "convenience", "floor": 2, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/convenience_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 2, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
]
const GRID_FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
	{"id": "office", "floor": 1, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "apartment", "floor": 1, "x": 34, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
	{"id": "convenience", "floor": 2, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/convenience_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 2, "x": 28, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
	{"id": "office", "floor": 2, "x": 33, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "apartment", "floor": 3, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 3, "x": 29, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
	{"id": "lobby", "floor": 3, "x": 34, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
]
const SIX_FLOOR_FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
	{"id": "office", "floor": 2, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "power", "floor": 2, "x": 31, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v2.png"},
	{"id": "apartment", "floor": 3, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
	{"id": "convenience", "floor": 4, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/convenience_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 5, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
	{"id": "office", "floor": 6, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
]
const S2_FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"},
	{"id": "office", "floor": 2, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "power", "floor": 2, "x": 31, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v2.png"},
	{"id": "office", "floor": 3, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "cafe", "floor": 4, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png"},
	{"id": "office", "floor": 5, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"},
	{"id": "apartment", "floor": 6, "x": 24, "path": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png"},
]

var game
var main_ui


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var command_line_args := OS.get_cmdline_user_args()
	var walk_sequence_preview := command_line_args.has("--vc12-art-preview-walk-sequence")
	var foreground_occlusion_preview := command_line_args.has("--vc12-art-preview-foreground-occlusion")
	var sit_sequence_preview := command_line_args.has("--vc12-art-preview-sit-sequence")
	var rider_sequence_preview := command_line_args.has("--vc12-art-preview-rider-sequence")
	var character_state_preview := command_line_args.has("--vc12-art-preview-character-state") or sit_sequence_preview or rider_sequence_preview
	var legacy_64px_grid_preview := command_line_args.has("--vc12-art-preview-3x3-64px-baseline")
	var lobby_v2_grid_preview := command_line_args.has("--vc12-art-preview-3x3-lobby-v2")
	var s2_preview := command_line_args.has("--vc12-art-preview-six-floor-s2")
	var six_floor_preview := command_line_args.has("--vc12-art-preview-six-floor") or s2_preview
	var power_v3_preview := command_line_args.has("--vc12-art-preview-power-v3")
	var power_v4_preview := command_line_args.has("--vc12-art-preview-power-v4")
	var power_v5_preview := command_line_args.has("--vc12-art-preview-power-v5")
	var power_v6_preview := command_line_args.has("--vc12-art-preview-power-v6")
	var power_v7_preview := command_line_args.has("--vc12-art-preview-power-v7")
	var power_v8_preview := command_line_args.has("--vc12-art-preview-power-v8")
	var power_v9_preview := command_line_args.has("--vc12-art-preview-power-v9")
	if int(power_v3_preview) + int(power_v4_preview) + int(power_v5_preview) + int(power_v6_preview) + int(power_v7_preview) + int(power_v8_preview) + int(power_v9_preview) > 1:
		_fail("Select only one power candidate version")
		return
	var grid_preview := command_line_args.has("--vc12-art-preview-3x3") or legacy_64px_grid_preview or lobby_v2_grid_preview
	var components_preview := command_line_args.has("--vc12-art-preview-components") or walk_sequence_preview or character_state_preview or grid_preview or foreground_occlusion_preview or six_floor_preview
	var match_floor_scale := command_line_args.has("--vc12-art-preview-match-floor-scale") or (components_preview and not legacy_64px_grid_preview)
	var preserve_aspect := command_line_args.has("--vc12-art-preview-preserve-aspect") or match_floor_scale or components_preview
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
	if power_v3_preview or power_v4_preview or power_v5_preview or power_v6_preview or power_v7_preview or power_v8_preview or power_v9_preview:
		if not six_floor_preview or not main_ui._vc12_candidate_textures.has("power"):
			_fail("Power candidate preview requires --vc12-art-preview-six-floor and the review-only power candidate texture")
			return
		var power_candidate_path := POWER_V9_CANDIDATE_PATH if power_v9_preview else (POWER_V8_CANDIDATE_PATH if power_v8_preview else (POWER_V7_CANDIDATE_PATH if power_v7_preview else (POWER_V6_CANDIDATE_PATH if power_v6_preview else (POWER_V5_CANDIDATE_PATH if power_v5_preview else (POWER_V4_CANDIDATE_PATH if power_v4_preview else POWER_V3_CANDIDATE_PATH)))))
		var power_candidate_image := Image.new()
		var power_candidate_load_error := power_candidate_image.load(ProjectSettings.globalize_path(power_candidate_path))
		if power_candidate_load_error != OK or power_candidate_image.get_size() != Vector2i(512, 160):
			_fail("Could not load 512x160 power candidate: error=%d size=%s" % [power_candidate_load_error, power_candidate_image.get_size()])
			return
		main_ui._vc12_candidate_textures["power"] = ImageTexture.create_from_image(power_candidate_image)
		main_ui._world_view.queue_redraw()
	if six_floor_preview:
		for floor_number in range(2, 7):
			var six_floor_result: Dictionary = simulation.submit("BuildFloor", {"floor": floor_number, "xStart": 24, "xEnd": 39})
			if not bool(six_floor_result.get("success", false)):
				_fail("Could not build six-floor review floor %d: %s" % [floor_number, str(six_floor_result.get("reasonCode", "unknown"))])
				return
	else:
		var floor_result: Dictionary = simulation.submit("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
		if not bool(floor_result.get("success", false)):
			_fail("Could not build capture floor: %s" % str(floor_result.get("reasonCode", "unknown")))
			return
	if components_preview:
		var preview_floors: Array = [] if six_floor_preview else ([1, 2, 3] if grid_preview else [1, 2])
		for floor_number in preview_floors:
			var span_result: Dictionary = simulation.submit("BuildFloor", {"floor": floor_number, "xStart": 20, "xEnd": 23})
			if not bool(span_result.get("success", false)):
				_fail("Could not build component preview floor span: %s" % str(span_result.get("reasonCode", "unknown")))
				return
		if grid_preview:
			var upper_span_result: Dictionary = simulation.submit("BuildFloor", {"floor": 3, "xStart": 24, "xEnd": 39})
			if not bool(upper_span_result.get("success", false)):
				_fail("Could not build 3x3 preview upper floor: %s" % str(upper_span_result.get("reasonCode", "unknown")))
				return
		var elevator_top := 3 if grid_preview else 2
		var elevator_stops: Array = [1, 2, 3] if grid_preview else [1, 2]
		var elevator_x := 20
		if six_floor_preview:
			elevator_top = 6
			elevator_stops = [1, 2, 3, 4, 5, 6]
			elevator_x = 38
		var elevator_result: Dictionary = simulation.submit("BuildElevator", {"x": elevator_x, "minFloor": 1, "maxFloor": elevator_top, "stops": elevator_stops})
		if not bool(elevator_result.get("success", false)):
			_fail("Could not build component preview elevator: %s" % str(elevator_result.get("reasonCode", "unknown")))
			return
		var stair_lower_floors: Array = [1, 2] if grid_preview else [1]
		if six_floor_preview:
			stair_lower_floors = [1, 2, 3, 4, 5]
		for lower_floor in stair_lower_floors:
			var stair_x := 23 if grid_preview and lower_floor == 2 else 22
			if six_floor_preview:
				stair_x = 35 if int(lower_floor) % 2 == 1 else 36
			var stairs_result: Dictionary = simulation.submit("BuildStairs", {"x": stair_x, "lowerFloor": lower_floor})
			if not bool(stairs_result.get("success", false)):
				_fail("Could not build component preview stairs: %s" % str(stairs_result.get("reasonCode", "unknown")))
				return
	var placements: Array[Dictionary] = []
	var facility_records: Array = S2_FACILITIES if s2_preview else (SIX_FLOOR_FACILITIES if six_floor_preview else (GRID_FACILITIES if grid_preview else FACILITIES))
	for record in facility_records:
		var result: Dictionary = simulation.submit("PlaceFacility", {"definitionId": record.id, "floor": record.floor, "x": record.x})
		if not bool(result.get("success", false)):
			_fail("Could not place %s: %s" % [record.id, str(result.get("reasonCode", "unknown"))])
			return
		var definition: Dictionary = simulation.definitions[str(record.id)]
		var source_path := LOBBY_FLAT_V2_PATH if lobby_v2_grid_preview and str(record.id) == "lobby" else str(record.path)
		if (power_v3_preview or power_v4_preview or power_v5_preview or power_v6_preview or power_v7_preview or power_v8_preview or power_v9_preview) and str(record.id) == "power":
			source_path = POWER_V9_CANDIDATE_PATH if power_v9_preview else (POWER_V8_CANDIDATE_PATH if power_v8_preview else (POWER_V7_CANDIDATE_PATH if power_v7_preview else (POWER_V6_CANDIDATE_PATH if power_v6_preview else (POWER_V5_CANDIDATE_PATH if power_v5_preview else (POWER_V4_CANDIDATE_PATH if power_v4_preview else POWER_V3_CANDIDATE_PATH)))))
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
			"sourceImage": source_path,
			"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
			"sourceSizePx": [source_size.x, source_size.y],
			"gameViewportSlotSizePx": [slot_size.x, slot_size.y],
			"drawnSizePx": [drawn_size.x, drawn_size.y],
			"xScale": float(drawn_size.x) / float(source_size.x),
			"yScale": float(drawn_size.y) / float(source_size.y),
		})
	var facility_access_reviews: Array[Dictionary] = []
	if grid_preview:
		# The screenshot is taken before construction completes. Activate only the
		# fixture's transport connectors so this review can verify entrance routes;
		# this does not advance or alter a normal game session.
		for shaft in simulation.shafts.values():
			shaft["lifecycle"] = "Operating"
		for stair in simulation.stairs.values():
			stair["lifecycle"] = "Operating"
		simulation.transport.mark_dirty()
		for facility in simulation.facilities.values():
			var entrance_floor: int = simulation.building.facility_entrance_floor(facility)
			var entrance_x: float = simulation.building.facility_entrance_x(facility)
			var route: Dictionary = simulation.transport.find_route(
				int(simulation.entrance.floor), float(simulation.entrance.x), entrance_floor, entrance_x
			)
			if not bool(route.get("ok", false)):
				_fail("Candidate fixture facility %s has no route from the building entrance" % str(facility.get("definitionId", "unknown")))
				return
			var transport_leg_count := 0
			for leg in route.get("legs", []):
				if str(leg.get("type", "")) != "walk":
					transport_leg_count += 1
			facility_access_reviews.append({
				"facilityId": str(facility.definitionId),
				"floor": entrance_floor,
				"entranceXCell": entrance_x,
				"reachableFromBuildingEntrance": true,
				"transportLegCount": transport_leg_count,
				"routeCostSeconds": float(route.get("cost", -1.0)),
			})
	if character_state_preview:
		simulation.persons.clear()
		var walk_duration_ms := int(simulation.transport.stair_travel_sec() * 1_000.0)
		for actor in [
			{"id": "preview-walking-right", "state": "Walking", "floor": 1, "x": 21.0, "legs": [{"type": "walk", "x": 23.0}], "label": "Walking right / candidate walk cycle"},
			{"id": "preview-walking-left", "state": "Walking", "floor": 1, "x": 24.0, "legs": [{"type": "walk", "x": 22.0}], "label": "Walking left / mirrored candidate walk cycle"},
			{"id": "preview-stairs-up", "state": "Stairs", "floor": 1, "x": 20.8, "legTimerMs": int(round(float(walk_duration_ms) * 0.75)), "legs": [{"type": "stair", "from": 1, "to": 2}], "label": "Stairs up / candidate walk cycle"},
			{"id": "preview-stairs-down", "state": "Stairs", "floor": 2, "x": 20.8, "legTimerMs": int(round(float(walk_duration_ms) * 0.75)), "legs": [{"type": "stair", "from": 2, "to": 1}], "label": "Stairs down / mirrored candidate walk cycle"},
			{"id": "preview-at-work", "state": "AtWork", "floor": 1, "x": 26.0, "label": "AtWork / stationary marker"},
			{"id": "preview-using-unknown", "state": "Using", "floor": 1, "x": 28.0, "label": "Using / unknown action fallback"},
			{"id": "preview-using-sit", "state": "Using", "candidateReviewAction": "sit", "floor": 1, "x": 30.5, "label": "Using + explicit sit / candidate sit loop"},
			{"id": "preview-waiting", "state": "Waiting", "floor": 1, "x": 33.0, "label": "Waiting / candidate idle cycle"},
		]:
			var person := {"state": str(actor.state), "floor": int(actor.floor), "x": float(actor.x), "kind": "visitor"}
			for key in ["candidateReviewAction", "legTimerMs", "legs"]:
				if actor.has(key):
					person[key] = actor[key]
			if actor.has("legs"):
				person["legIndex"] = 0
			simulation.persons[str(actor.id)] = person
		if not simulation.shafts.is_empty():
			var rider_ids: Array[int] = [9001, 9002, 9003]
			var rider_shaft_id := int(simulation.shafts.keys()[0])
			var rider_shaft: Dictionary = simulation.shafts[rider_shaft_id]
			rider_shaft["state"] = "Boarding"
			rider_shaft["floor"] = 1
			rider_shaft["passengers"] = rider_ids.duplicate()
			rider_shaft["boarding"] = []
			rider_shaft["alighting"] = []
			for rider_id in rider_ids:
				simulation.persons[rider_id] = {"id": rider_id, "kind": "visitor", "state": "Riding", "floor": 1, "x": 20.0, "legs": [], "legIndex": -1}
	var foreground_actors: Array[Dictionary] = []
	if foreground_occlusion_preview:
		var occlusion_manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOREGROUND_REVIEW_MANIFEST_PATH))
		if not occlusion_manifest is Dictionary:
			_fail("Could not load candidate foreground manifest")
			return
		simulation.persons.clear()
		for index in FACILITIES.size():
			var record: Dictionary = FACILITIES[index]
			var asset_id := str(record.id)
			var facility_review: Dictionary = {}
			for review_value in occlusion_manifest.get("facilities", []):
				var review: Dictionary = review_value
				if str(review.get("facilityId", "")) == asset_id:
					facility_review = review
					break
			var anchor: Array = facility_review.get("characterAnchorPx", [])
			if anchor.size() != 2:
				_fail("Missing review anchor for %s" % asset_id)
				return
			var actor_id := 9_101 + index
			var actor_x := float(record.x) + float(anchor[0]) / 128.0 - 0.5
			simulation.persons[actor_id] = {
				"id": actor_id,
				"kind": "visitor",
				"state": "Walking",
				"floor": int(record.floor),
				"x": actor_x,
				"legs": [{"type": "walk", "x": actor_x + 0.6}],
				"legIndex": 0,
			}
			foreground_actors.append({"id": actor_id, "facilityId": asset_id, "floor": int(record.floor), "xCell": actor_x, "anchorPx": anchor})
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	if six_floor_preview:
		if main_ui._left_panel_scroll.visible:
			main_ui._toggle_left_panel()
		if main_ui._right_panel_scroll.visible:
			main_ui._toggle_right_panel()
		await process_frame
		await process_frame
	main_ui._refresh()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var top_floor := 6 if six_floor_preview else (3 if grid_preview else 2)
	var top_line: float = main_ui._floor_base_line(top_floor)
	var floor_step: float = main_ui._world_floor_step()
	var left_cell := 24.0 if six_floor_preview else (20.0 if components_preview else 24.0)
	var span_cells := 16.0 if six_floor_preview else (20.0 if components_preview else 15.0)
	var left_x: float = center_x + (left_cell - 32.0) * 24.0
	var preview_height_floors := 7.0 if six_floor_preview else (3.0 if grid_preview else 2.0)
	var preview_top_margin_floors := 1.5 if six_floor_preview else 1.0
	main_ui._fit_camera_to_rect(Rect2(Vector2(left_x, top_line - floor_step * preview_top_margin_floors), Vector2(span_cells * 24.0, floor_step * preview_height_floors)))
	main_ui._world_view.queue_redraw()
	var expected_texture_count := (FACILITIES.size() + (1 if six_floor_preview else 0)) if preview_requested else 0
	if main_ui._vc12_candidate_textures.size() != expected_texture_count:
		_fail("Expected %d candidate textures, loaded %d" % [expected_texture_count, main_ui._vc12_candidate_textures.size()])
		return
	if foreground_occlusion_preview and (main_ui._vc12_candidate_foreground_backgrounds.size() != FACILITIES.size() or main_ui._vc12_candidate_foreground_layers.size() != FACILITIES.size()):
		_fail("Expected background and foreground candidate layers for all five facilities")
		return
	if components_preview and (main_ui._vc12_candidate_component_textures.size() != 6 or main_ui._vc12_candidate_character_frames.size() != 8 or main_ui._vc12_candidate_idle_frames.size() != 4 or main_ui._vc12_candidate_sit_frames.size() != 4):
		_fail("Expected six structure textures, eight walk frames, four idle frames and four sit frames; loaded %d, %d, %d and %d" % [main_ui._vc12_candidate_component_textures.size(), main_ui._vc12_candidate_character_frames.size(), main_ui._vc12_candidate_idle_frames.size(), main_ui._vc12_candidate_sit_frames.size()])
		return
	if not preview_requested:
		print("Confirmed default main view loads no VC12 candidate textures; floor mapping is %.0f/%.0f px (step/band)." % [main_ui._world_floor_step(), main_ui._world_floor_thickness()])
		main_ui.queue_free()
		game._replace_simulation(null)
		await process_frame
		quit()
		return
	var output_path := OUTPUT_FIT_PATH
	var manifest_path := MANIFEST_FIT_PATH
	if s2_preview:
		output_path = OUTPUT_S2_PATH
		manifest_path = MANIFEST_S2_PATH
	elif six_floor_preview:
		output_path = OUTPUT_SIX_FLOOR_PATH
		manifest_path = MANIFEST_SIX_FLOOR_PATH
		if power_v3_preview:
			output_path = OUTPUT_POWER_V3_PATH
			manifest_path = MANIFEST_POWER_V3_PATH
		elif power_v4_preview:
			output_path = OUTPUT_POWER_V4_PATH
			manifest_path = MANIFEST_POWER_V4_PATH
		elif power_v5_preview:
			output_path = OUTPUT_POWER_V5_PATH
			manifest_path = MANIFEST_POWER_V5_PATH
		elif power_v6_preview:
			output_path = OUTPUT_POWER_V6_PATH
			manifest_path = MANIFEST_POWER_V6_PATH
		elif power_v7_preview:
			output_path = OUTPUT_POWER_V7_PATH
			manifest_path = MANIFEST_POWER_V7_PATH
		elif power_v8_preview:
			output_path = OUTPUT_POWER_V8_PATH
			manifest_path = MANIFEST_POWER_V8_PATH
		elif power_v9_preview:
			output_path = OUTPUT_POWER_V9_PATH
			manifest_path = MANIFEST_POWER_V9_PATH
	elif character_state_preview:
		output_path = OUTPUT_CHARACTER_STATE_PATH
		manifest_path = MANIFEST_CHARACTER_STATE_PATH
	elif lobby_v2_grid_preview:
		output_path = OUTPUT_GRID_LOBBY_V2_PATH
		manifest_path = MANIFEST_GRID_LOBBY_V2_PATH
	elif legacy_64px_grid_preview:
		output_path = OUTPUT_GRID_LEGACY_64PX_PATH
		manifest_path = MANIFEST_GRID_LEGACY_64PX_PATH
	elif grid_preview:
		output_path = OUTPUT_GRID_PATH
		manifest_path = MANIFEST_GRID_PATH
	elif components_preview:
		output_path = OUTPUT_COMPONENTS_PATH
		manifest_path = MANIFEST_COMPONENTS_PATH
	if foreground_occlusion_preview:
		output_path = OUTPUT_FOREGROUND_PATH
		manifest_path = MANIFEST_FOREGROUND_PATH
	elif match_floor_scale and not six_floor_preview and not lobby_v2_grid_preview:
		output_path = OUTPUT_MATCH_PATH
		manifest_path = MANIFEST_MATCH_PATH
	elif preserve_aspect and not six_floor_preview and not lobby_v2_grid_preview:
		output_path = OUTPUT_PRESERVE_PATH
		manifest_path = MANIFEST_PRESERVE_PATH
	var baseline_foreground_output_sha256 := ""
	if foreground_occlusion_preview:
		main_ui._vc12_candidate_foreground_occlusion_preview = false
		main_ui._world_view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var baseline_image := root.get_texture().get_image()
		if baseline_image.get_size() != EXPECTED_SIZE:
			_fail("Unexpected baseline screenshot size: %s" % str(baseline_image.get_size()))
			return
		var baseline_output_absolute := ProjectSettings.globalize_path(OUTPUT_FOREGROUND_BASELINE_PATH)
		var baseline_save_error := baseline_image.save_png(baseline_output_absolute)
		if baseline_save_error != OK:
			_fail("Could not save the same-state baseline: %s" % str(baseline_save_error))
			return
		baseline_foreground_output_sha256 = FileAccess.get_sha256(baseline_output_absolute)
		main_ui._vc12_candidate_foreground_occlusion_preview = true
		main_ui._world_view.queue_redraw()
		await process_frame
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
	var foreground_layer_records: Array[Dictionary] = []
	if foreground_occlusion_preview:
		var foreground_review_dir := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review"
		for record in FACILITIES:
			var asset_id := str(record.id)
			var background_path := "%s/%s_background_for_character.png" % [foreground_review_dir, asset_id]
			var foreground_path := "%s/%s_foreground_candidate.png" % [foreground_review_dir, asset_id]
			foreground_layer_records.append({
				"facilityId": asset_id,
				"background": background_path.trim_prefix("res://"),
				"backgroundSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(background_path)),
				"foregroundCandidate": foreground_path.trim_prefix("res://"),
				"foregroundSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(foreground_path)),
			})
	var power_candidate_version := "not_applicable"
	var power_candidate_scene_id := "not_applicable"
	var power_candidate_image_path := ""
	var power_candidate_manifest_path := ""
	if power_v9_preview:
		power_candidate_version = "v9"
		power_candidate_scene_id = "VC12_six_floor_power_v9_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v9.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v9.json"
	elif power_v8_preview:
		power_candidate_version = "v8"
		power_candidate_scene_id = "VC12_six_floor_power_v8_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v8.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v8.json"
	elif power_v7_preview:
		power_candidate_version = "v7"
		power_candidate_scene_id = "VC12_six_floor_power_v7_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v7.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v7.json"
	elif power_v6_preview:
		power_candidate_version = "v6"
		power_candidate_scene_id = "VC12_six_floor_power_v6_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v6.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v6.json"
	elif power_v5_preview:
		power_candidate_version = "v5"
		power_candidate_scene_id = "VC12_six_floor_power_v5_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v5.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v5.json"
	elif power_v4_preview:
		power_candidate_version = "v4"
		power_candidate_scene_id = "VC12_six_floor_power_v4_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v4.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v4.json"
	elif power_v3_preview:
		power_candidate_version = "v3"
		power_candidate_scene_id = "VC12_six_floor_power_v3_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v3.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v3.json"
	elif six_floor_preview:
		power_candidate_version = "v2"
		power_candidate_scene_id = "VC12_six_floor_review"
		power_candidate_image_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v2.png"
		power_candidate_manifest_path = "mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/manifest_v2.json"
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_preview_not_approved",
		"captureSizePx": [EXPECTED_SIZE.x, EXPECTED_SIZE.y],
		"captureTool": "tools/capture_vc12_main_view_candidate_art.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"runtimeAssetRegistryChanged": false,
		"scaleMode": "preserve_source_aspect_ratio_and_match_floor_step" if match_floor_scale else ("preserve_source_aspect_ratio" if preserve_aspect else "fit_current_floor_slot"),
		"floorMapping": {"stepPx": floor_step, "bandPx": main_ui._world_floor_thickness(), "cameraZoom": main_ui._camera_zoom, "screenStoreyPx": floor_step * main_ui._camera_zoom, "worldViewportPx": [main_ui._world_view.size.x, main_ui._world_view.size.y]},
		"componentsPreview": components_preview,
		"foregroundOcclusionPreview": foreground_occlusion_preview,
		"foregroundOcclusionActors": foreground_actors if foreground_occlusion_preview else [],
		"foregroundLayers": foreground_layer_records,
		"foregroundOcclusionComparison": {
			"baselineImage": OUTPUT_FOREGROUND_BASELINE_PATH.trim_prefix("res://"),
			"baselineSha256": baseline_foreground_output_sha256,
			"candidateImage": output_path.trim_prefix("res://"),
			"candidateSha256": FileAccess.get_sha256(absolute_output),
			"sameSimulationState": true,
		} if foreground_occlusion_preview else {},
		"walkSequencePreview": walk_sequence_preview,
		"characterStatePreview": character_state_preview,
		"candidateCharacterAnimations": {
			"walk": {"sheet": "mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png", "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path("res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png")), "frames": 8, "fps": 10},
			"idle": {"sheet": "mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png", "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path("res://mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png")), "frames": 4, "fps": 4},
			"sit": {"sheet": "mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_right_sheet_4f.png", "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path("res://mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_right_sheet_4f.png")), "frames": 4, "fps": 4}
		} if character_state_preview else {},
		"gridPreview": grid_preview,
		"facilityAccessReview": {
			"status": "static_fixture_routes_reachable",
			"fixtureTransportLifecycleOverride": grid_preview,
			"persistentGameStateModified": false,
			"facilities": facility_access_reviews,
		} if grid_preview else {},
		"sixFloorPreview": six_floor_preview,
		"powerCandidateVersion": power_candidate_version,
		"comparisonSceneId": "S2_v0.9" if s2_preview else power_candidate_scene_id,
		"lobbyCandidate": "flat_v2" if lobby_v2_grid_preview else ("flat_v1" if grid_preview else "not_applicable"),
		"gridFloorScalePreview": "previous_runtime_64px_baseline" if legacy_64px_grid_preview else ("approved_runtime_30px" if grid_preview else "not_applicable"),
		"gridFixtureNotes": [
			"Upper stair placed at xCell 23 because the simulator rejects overlapping consecutive stair spans at the same x; visual stair design is not approved.",
			"Captured immediately after placement while facility construction may be active. Transport connectors are marked Operating only in this disposable review fixture to verify entrance reachability; this does not verify construction timing, operation, or gameplay acceptance.",
		] if grid_preview else [],
		"captureOutput": output_path,
		"captureSha256": FileAccess.get_sha256(absolute_output),
		"scene": SCENE_PATH,
		"simulation": {"seed": 314159, "timeMs": simulation.time_ms, "speed": 0, "floorCount": simulation.floors.size(), "facilityCount": simulation.facilities.size(), "personCount": simulation.persons.size(), "minFloor": simulation.min_floor, "maxFloor": simulation.max_floor},
		"facilityCandidateAssets": [{"facilityId": "power", "image": power_candidate_image_path, "manifest": power_candidate_manifest_path, "status": "candidate_review_only_not_approved"}] if six_floor_preview else [],
		"placements": placements,
		"componentFixture": {
			"floorCells": ["24..39 on 1F..6F; starting 1F span remains intact" if six_floor_preview else ("20..39 on 1F, 2F, and 3F" if grid_preview else "20..39 on 1F and 2F")],
			"comparisonSceneNotes": ["v0.9 S2 facility arrangement: 1F entrance represented by a lobby candidate, 2F office and power, 3F office, 4F cafe, 5F office, 6F apartment, with a 6-stop elevator.", "Static review fixture with no simulated population or construction completion; not operational-state or gameplay acceptance."] if s2_preview else [],
			"elevator": {"xCell": 38 if six_floor_preview else 20, "floors": [1, 2, 3, 4, 5, 6] if six_floor_preview else ([1, 2, 3] if grid_preview else [1, 2]), "sourceLayers": ["elevator_shaft_bg_256x160.png", "elevator_doors_closed_256x160.png", "elevator_doors_open_256x160.png", "elevator_car_64x104.png"]},
			"stairs": {"placements": ([{"xCell": 35, "lowerFloor": 1}, {"xCell": 36, "lowerFloor": 2}, {"xCell": 35, "lowerFloor": 3}, {"xCell": 36, "lowerFloor": 4}, {"xCell": 35, "lowerFloor": 5}] if six_floor_preview else ([{"xCell": 22, "lowerFloor": 1}, {"xCell": 23, "lowerFloor": 2}] if grid_preview else [{"xCell": 22, "lowerFloor": 1}])), "source": "stairs_two_floor_128x320.png"},
			"missingCandidateFacilityPlaceholders": [],
			"previewCharacter": {
				"xCell": 24.5 if character_state_preview else 23.5,
				"floor": 1,
				"source": "character_walk_candidate_v7/walk_right_sheet_8f.png",
				"framesLoaded": 8,
				"fps": 10,
				"loop": true,
				"drawnSizePx": [18, 18],
				"footAnchorPx": [48, 88],
				"renderOnly": true,
			},
			"characterStateFixture": [
				{"id": "preview-walking-right", "state": "Walking", "floor": 1, "xCell": 21.0, "legTargetXCell": 23.0, "presentation": "candidate walk cycle, right-facing source"},
				{"id": "preview-walking-left", "state": "Walking", "floor": 1, "xCell": 24.0, "legTargetXCell": 22.0, "presentation": "horizontally mirrored candidate walk cycle"},
				{"id": "preview-stairs-up", "state": "Stairs", "floor": 1, "fromFloor": 1, "toFloor": 2, "progressFraction": 0.25, "flightProgress": 0.25, "presentation": "candidate walk cycle, right-facing on ascending stair art"},
				{"id": "preview-stairs-down", "state": "Stairs", "floor": 2, "fromFloor": 2, "toFloor": 1, "progressFraction": 0.25, "flightProgress": 0.75, "presentation": "horizontally mirrored candidate walk cycle on descending stair art"},
				{"id": "preview-at-work", "state": "AtWork", "floor": 1, "xCell": 25.5, "presentation": "fallback marker"},
				{"id": "preview-using-unknown", "state": "Using", "floor": 1, "xCell": 28.0, "reviewAction": "", "presentation": "fallback marker because runtime action is unavailable"},
				{"id": "preview-using-sit", "state": "Using", "floor": 1, "xCell": 30.5, "reviewAction": "sit", "presentation": "candidate sit loop from explicit review fixture only"},
				{"id": "preview-waiting", "state": "Waiting", "floor": 1, "xCell": 33.0, "presentation": "candidate idle cycle"},
			] if character_state_preview else [],
			"elevatorRiderFixture": [
				{"id": 9001, "state": "Riding", "floor": 1, "presentation": "candidate idle in elevator window"},
				{"id": 9002, "state": "Riding", "floor": 1, "presentation": "candidate idle in elevator window"},
				{"id": 9003, "state": "Riding", "floor": 1, "presentation": "candidate idle in elevator window"},
			] if character_state_preview else [],
		} if components_preview else {},
		"limitations": [
			"Uses the main game UI and world drawing callback with unapproved candidate textures loaded only for this review mode.",
			"The approved default mapping uses a 30 px floor step and 3 px floor band, derived from 24 display px per 128 source px; the preview does not change simulation rules." if match_floor_scale else ("The preserve mode keeps source aspect ratio and anchors the image to the floor line; it leaves unused vertical space within each current floor slot." if preserve_aspect else "The fit mode stretches the candidate image to the current facility rectangle."),
			"The component mode places candidate floor, stair, elevator, and render-only character fixtures in the actual game world; these do not represent accepted runtime assets or operational population." if components_preview else "This capture previews facility candidates only; structure and character candidate layers are not enabled.",
			"Per-facility slot and drawn dimensions plus xScale and yScale are recorded for review.",
			"This is not final runtime art, style approval, rights approval, LOD acceptance, or gameplay acceptance.",
			"Walk direction flips are candidate-rendering conveniences derived from the current horizontal target or stair from/to floors; the source sheet is still right-facing only, and no dedicated left-facing artwork is implied.",
			"Candidate art comes from mockups/ and remains outside the runtime asset registry.",
			"Foreground layers use illustrative horizontal furniture splits with render-only walking actors; they are not approved semantic masks or runtime occlusion data." if foreground_occlusion_preview else "Foreground furniture masks are not enabled in this capture.",
		],
	}
	var manifest_path_absolute := ProjectSettings.globalize_path(manifest_path)
	var manifest_file := FileAccess.open(manifest_path_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write manifest: %s" % manifest_path)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured actual game UI with %d candidate facility placements: %s" % [placements.size(), output_path])
	if walk_sequence_preview:
		await _capture_walk_sequence(simulation)
	if sit_sequence_preview:
		await _capture_sit_sequence(simulation)
	if rider_sequence_preview:
		await _capture_rider_sequence(simulation)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _capture_walk_sequence(simulation) -> void:
	const FRAME_COUNT := 8
	const FRAME_INTERVAL_MS := 100
	const CROP_SIZE := 64
	const MAGNIFIED_SIZE := 128
	const CELL_WIDTH := 180
	const CELL_HEIGHT := 176
	var base_time_ms := int(simulation.time_ms)
	var source_path := "res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png"
	var frames: Array[Image] = []
	var crop_records: Array[Dictionary] = []
	var center_x: float = main_ui._world_view.size.x / 2.0 + (23.5 - 32.0) * 24.0 + 12.0
	var floor_line: float = main_ui._floor_base_line(1)
	var source_scale := 24.0 / 128.0
	var center_world := Vector2(center_x, floor_line - 88.0 * source_scale + 48.0 * source_scale)
	for frame_index in FRAME_COUNT:
		simulation.time_ms = base_time_ms + frame_index * FRAME_INTERVAL_MS
		main_ui._world_view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var full_capture := root.get_texture().get_image()
		var local_capture_point: Vector2 = main_ui._camera_offset + center_world * main_ui._camera_zoom
		var capture_center: Vector2 = main_ui._world_view.get_global_transform_with_canvas() * local_capture_point
		var crop_origin := Vector2i(roundi(capture_center.x) - CROP_SIZE / 2, roundi(capture_center.y) - CROP_SIZE / 2)
		var crop_rect := Rect2i(crop_origin, Vector2i(CROP_SIZE, CROP_SIZE))
		if not Rect2i(Vector2i.ZERO, full_capture.get_size()).encloses(crop_rect):
			_fail("Character frame crop outside captured game viewport: %s" % crop_rect)
			return
		var crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
		crop.blit_rect(full_capture, crop_rect, Vector2i.ZERO)
		frames.append(crop)
		crop_records.append({
			"frameIndex": frame_index,
			"simulationTimeMs": int(simulation.time_ms),
			"captureCropPx": [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y],
			"sheetCell": [frame_index % 4, floori(float(frame_index) / 4.0)],
		})
	main_ui.hide()
	root.size = Vector2i(760, 440)
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#f4f1ea")
	board.add_child(background)
	var heading := Label.new()
	heading.position = Vector2(16, 10)
	heading.text = "VC-12 / candidate walk frames rendered by the main game scene (2× crop)"
	heading.add_theme_color_override("font_color", Color("#20343c"))
	heading.add_theme_font_size_override("font_size", 17)
	board.add_child(heading)
	for frame_index in FRAME_COUNT:
		var cell_x := 12.0 + float(frame_index % 4) * CELL_WIDTH
		var cell_y := 44.0 + floori(float(frame_index) / 4.0) * CELL_HEIGHT
		var tile := Image.new()
		tile.copy_from(frames[frame_index])
		tile.resize(MAGNIFIED_SIZE, MAGNIFIED_SIZE, Image.INTERPOLATE_NEAREST)
		var preview := TextureRect.new()
		preview.position = Vector2(cell_x, cell_y)
		preview.size = Vector2(MAGNIFIED_SIZE, MAGNIFIED_SIZE)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.texture = ImageTexture.create_from_image(tile)
		board.add_child(preview)
		var index_label := Label.new()
		index_label.position = Vector2(cell_x, cell_y + MAGNIFIED_SIZE + 2.0)
		index_label.text = "Frame %d / %d ms" % [frame_index, frame_index * FRAME_INTERVAL_MS]
		index_label.add_theme_color_override("font_color", Color("#314c58"))
		index_label.add_theme_font_size_override("font_size", 12)
		board.add_child(index_label)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var board_image := root.get_texture().get_image()
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_WALK_SEQUENCE_PATH)
	var save_error := board_image.save_png(output_absolute)
	if save_error != OK:
		_fail("Could not save game-rendered walk sequence board: %s" % save_error)
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_animation_review_only",
		"runtimeAssetRegistryChanged": false,
		"captureTool": "tools/capture_vc12_main_view_candidate_art.gd",
		"output": OUTPUT_WALK_SEQUENCE_PATH,
		"outputSizePx": [board_image.get_width(), board_image.get_height()],
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceGameCaptureSizePx": [EXPECTED_SIZE.x, EXPECTED_SIZE.y],
		"sourceCandidateSheet": source_path,
		"sourceCandidateSheetSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
		"sourceFrameManifest": "res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/manifest.json",
		"frameCount": FRAME_COUNT,
		"fps": 1000.0 / float(FRAME_INTERVAL_MS),
		"loop": true,
		"sequenceOrder": "row-major frame 0 through 7",
		"cropSizePx": [CROP_SIZE, CROP_SIZE],
		"magnifiedTileSizePx": [MAGNIFIED_SIZE, MAGNIFIED_SIZE],
		"frames": crop_records,
		"limitations": [
			"Each tile is a crop from the actual main game drawing callback with the render-only character sample; the crop is enlarged 2x for review.",
			"Simulation time advances by 100 ms per captured frame; the character remains a render-only sample, not a simulated agent.",
			"The sequence does not verify walk-cycle quality, movement logic, passenger occlusion, rights, or final art approval.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_WALK_SEQUENCE_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write walk sequence manifest: %s" % MANIFEST_WALK_SEQUENCE_PATH)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured eight candidate walk frames from the game renderer: %s" % OUTPUT_WALK_SEQUENCE_PATH)


func _capture_sit_sequence(simulation) -> void:
	const FRAME_COUNT := 4
	const FRAME_INTERVAL_MS := 250
	const CROP_SIZE := 64
	const MAGNIFIED_SIZE := 128
	const CELL_WIDTH := 180
	const CELL_HEIGHT := 176
	var base_time_ms := int(simulation.time_ms)
	var source_path := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_right_sheet_4f.png"
	var frames: Array[Image] = []
	var frame_records: Array[Dictionary] = []
	var floor_step: float = main_ui._world_floor_step()
	var floor_line: float = main_ui._floor_base_line(1)
	var view_center_x: float = main_ui._world_view.size.x / 2.0
	main_ui._fit_camera_to_rect(Rect2(Vector2(view_center_x + (28.0 - 32.0) * 24.0, floor_line - floor_step), Vector2(5.0 * 24.0, floor_step)))
	await process_frame
	var center_x: float = main_ui._world_view.size.x / 2.0 + (30.5 - 32.0) * 24.0 + 12.0
	var source_scale := 24.0 / 128.0
	var center_world := Vector2(center_x, floor_line - 88.0 * source_scale + 48.0 * source_scale)
	for frame_index in FRAME_COUNT:
		simulation.time_ms = base_time_ms + frame_index * FRAME_INTERVAL_MS
		main_ui._world_view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var full_capture := root.get_texture().get_image()
		var local_capture_point: Vector2 = main_ui._camera_offset + center_world * main_ui._camera_zoom
		var capture_center: Vector2 = main_ui._world_view.get_global_transform_with_canvas() * local_capture_point
		var crop_origin := Vector2i(roundi(capture_center.x) - CROP_SIZE / 2, roundi(capture_center.y) - CROP_SIZE / 2)
		var crop_rect := Rect2i(crop_origin, Vector2i(CROP_SIZE, CROP_SIZE))
		if not Rect2i(Vector2i.ZERO, full_capture.get_size()).encloses(crop_rect):
			_fail("Sit candidate frame crop outside captured game viewport: %s" % crop_rect)
			return
		var crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
		crop.blit_rect(full_capture, crop_rect, Vector2i.ZERO)
		frames.append(crop)
		var crop_hash_context := HashingContext.new()
		crop_hash_context.start(HashingContext.HASH_SHA256)
		crop_hash_context.update(crop.get_data())
		frame_records.append({
			"frameIndex": frame_index,
			"simulationTimeMs": int(simulation.time_ms),
			"captureCropPx": [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y],
			"sheetFrameIndex": posmod(floori(float(simulation.time_ms) / float(FRAME_INTERVAL_MS)), FRAME_COUNT),
			"captureCropSha256": crop_hash_context.finish().hex_encode(),
		})
	main_ui.hide()
	root.size = Vector2i(760, 427)
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#f4f1ea")
	board.add_child(background)
	var heading := Label.new()
	heading.position = Vector2(16, 10)
	heading.text = "VC-12 / candidate sit frames rendered by the main game scene (2× crop)"
	heading.add_theme_color_override("font_color", Color("#20343c"))
	heading.add_theme_font_size_override("font_size", 17)
	board.add_child(heading)
	for frame_index in FRAME_COUNT:
		var cell_x := 12.0 + float(frame_index) * CELL_WIDTH
		var cell_y := 44.0
		var tile := Image.new()
		tile.copy_from(frames[frame_index])
		tile.resize(MAGNIFIED_SIZE, MAGNIFIED_SIZE, Image.INTERPOLATE_NEAREST)
		var preview := TextureRect.new()
		preview.position = Vector2(cell_x, cell_y)
		preview.size = Vector2(MAGNIFIED_SIZE, MAGNIFIED_SIZE)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.texture = ImageTexture.create_from_image(tile)
		board.add_child(preview)
		var index_label := Label.new()
		index_label.position = Vector2(cell_x, cell_y + MAGNIFIED_SIZE + 2.0)
		index_label.text = "Frame %d / %d ms" % [frame_index, frame_index * FRAME_INTERVAL_MS]
		index_label.add_theme_color_override("font_color", Color("#314c58"))
		index_label.add_theme_font_size_override("font_size", 12)
		board.add_child(index_label)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var board_image := root.get_texture().get_image()
	var unique_crop_hashes: Dictionary = {}
	for frame_record in frame_records:
		unique_crop_hashes[str(frame_record.captureCropSha256)] = true
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_SIT_SEQUENCE_PATH)
	var save_error := board_image.save_png(output_absolute)
	if save_error != OK:
		_fail("Could not save game-rendered sit sequence board: %s" % save_error)
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_animation_review_only",
		"captureTool": "tools/capture_vc12_main_view_candidate_art.gd",
		"output": OUTPUT_SIT_SEQUENCE_PATH,
		"outputSizePx": [board_image.get_width(), board_image.get_height()],
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceGameCaptureSizePx": [EXPECTED_SIZE.x, EXPECTED_SIZE.y],
		"sourceCandidateSheet": source_path,
		"sourceCandidateSheetSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
		"frameCount": FRAME_COUNT,
		"fps": 1000.0 / float(FRAME_INTERVAL_MS),
		"loop": true,
		"sequenceOrder": "row-major frame 0 through 3",
		"cropSizePx": [CROP_SIZE, CROP_SIZE],
		"magnifiedTileSizePx": [MAGNIFIED_SIZE, MAGNIFIED_SIZE],
		"reviewFixture": {"state": "Using", "candidateReviewAction": "sit", "xCell": 30.5, "floor": 1},
		"cameraZoom": main_ui._camera_zoom,
		"floorMapping": {"stepPx": floor_step, "bandPx": main_ui._world_floor_thickness()},
		"frames": frame_records,
		"uniqueRenderedCropCount": unique_crop_hashes.size(),
		"limitations": [
			"Each tile is a crop from the actual main game drawing callback with a render-only Using/sit review fixture; each capture advances 250 simulation milliseconds and enlarges the crop 2x for inspection.",
			"This is not a real simulated visitor with a runtime facility activity slot; activity placement, chair foreground masking, loop/style/rights acceptance and gameplay behavior remain open.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_SIT_SEQUENCE_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write sit sequence manifest: %s" % MANIFEST_SIT_SEQUENCE_PATH)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured four candidate sit frames from the game renderer: %s" % OUTPUT_SIT_SEQUENCE_PATH)


func _capture_rider_sequence(simulation) -> void:
	const FRAME_COUNT := 4
	const FRAME_INTERVAL_MS := 250
	const CROP_SIZE := 96
	const TILE_SIZE := 160
	const BOARD_GAP := 8
	var shaft_ids: Array = simulation.shafts.keys()
	if shaft_ids.is_empty():
		_fail("Rider sequence fixture has no elevator shaft")
		return
	var shaft_id := int(shaft_ids[0])
	var shaft: Dictionary = simulation.shafts[shaft_id]
	shaft["state"] = "Boarding"
	shaft["floor"] = 1
	var rider_ids: Array[int] = [9001, 9002, 9003]
	shaft["passengers"] = rider_ids.duplicate()
	shaft["boarding"] = []
	shaft["alighting"] = []
	simulation.persons.clear()
	for rider_id in rider_ids:
		simulation.persons[rider_id] = {"id": rider_id, "kind": "visitor", "state": "Riding", "floor": 1, "x": 20.0, "legs": [], "legIndex": -1}
	var area: Vector2 = main_ui._world_view.size
	var center_x := area.x / 2.0
	var world_shaft_x := center_x + (float(shaft.x) - 32.0) * 24.0
	var source_scale := 24.0 / 128.0
	var render_ms: float = float(simulation.time_ms) + game.interpolation_ms()
	var car_index: float = simulation.transport.car_position(shaft, render_ms)
	var car_floor_line: float = area.y - main_ui._world_ground_height() - car_index * main_ui._world_floor_step()
	var car_rect := Rect2(
		Vector2(world_shaft_x + 96.0 * source_scale, car_floor_line - 104.0 * source_scale),
		Vector2(64.0 * source_scale, 104.0 * source_scale)
	)
	main_ui._fit_camera_to_rect(car_rect.grow(48.0))
	main_ui._world_view.queue_redraw()
	var source_path := "res://mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png"
	var crops: Array[Image] = []
	var frame_records: Array[Dictionary] = []
	var marker_layout: Array[Dictionary] = ElevatorPassengerRenderer.marker_layout(shaft, simulation.persons, car_rect, main_ui._camera_zoom)
	var marker_ids: Array[int] = []
	for marker in marker_layout:
		if marker.has("personId"):
			marker_ids.append(int(marker.personId))
	if marker_ids != rider_ids:
		_fail("Unexpected candidate rider layout: %s" % str(marker_ids))
		return
	for frame_index in FRAME_COUNT:
		simulation.time_ms = 43_200_000 + frame_index * FRAME_INTERVAL_MS
		main_ui._world_view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var full_capture := root.get_texture().get_image()
		var local_capture_point: Vector2 = main_ui._camera_offset + car_rect.get_center() * main_ui._camera_zoom
		var capture_center: Vector2 = main_ui._world_view.get_global_transform_with_canvas() * local_capture_point
		var crop_rect := Rect2i(Vector2i(roundi(capture_center.x) - CROP_SIZE / 2, roundi(capture_center.y) - CROP_SIZE / 2), Vector2i(CROP_SIZE, CROP_SIZE))
		if not Rect2i(Vector2i.ZERO, full_capture.get_size()).encloses(crop_rect):
			_fail("Rider crop is outside the main capture: %s" % str(crop_rect))
			return
		var crop := Image.create(CROP_SIZE, CROP_SIZE, false, Image.FORMAT_RGBA8)
		crop.blit_rect(full_capture, crop_rect, Vector2i.ZERO)
		crops.append(crop)
		frame_records.append({
			"simulationTimeMs": int(simulation.time_ms),
			"idleSheetFrameIndex": frame_index,
			"doorOpenFraction": simulation.transport.door_open_fraction(shaft, 1, float(simulation.time_ms)),
			"carFloorIndex": simulation.transport.car_position(shaft, float(simulation.time_ms)),
			"carRectWorldPx": [car_rect.position.x, car_rect.position.y, car_rect.size.x, car_rect.size.y],
			"captureCropPx": [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y],
			"captureCropSha256": _image_sha256(crop),
		})
	var unique_hashes: Dictionary = {}
	for record in frame_records:
		unique_hashes[str(record.captureCropSha256)] = true
	if unique_hashes.size() != FRAME_COUNT:
		_fail("Rider animation capture did not produce four distinct rendered crops")
		return
	var board_size := TILE_SIZE * 2 + BOARD_GAP * 3
	var board := Image.create(board_size, board_size, false, Image.FORMAT_RGBA8)
	board.fill(Color("#f4f1ea"))
	var tile_positions: Array[Array] = []
	for frame_index in FRAME_COUNT:
		var tile := Image.new()
		tile.copy_from(crops[frame_index])
		tile.resize(TILE_SIZE, TILE_SIZE, Image.INTERPOLATE_NEAREST)
		var tile_position := Vector2i(BOARD_GAP + (frame_index % 2) * (TILE_SIZE + BOARD_GAP), BOARD_GAP + floori(float(frame_index) / 2.0) * (TILE_SIZE + BOARD_GAP))
		board.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), tile_position)
		tile_positions.append([tile_position.x, tile_position.y])
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_RIDER_SEQUENCE_PATH)
	var save_error := board.save_png(output_absolute)
	if save_error != OK:
		_fail("Could not save rider sequence board: %s" % str(save_error))
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_animation_review_only",
		"runtimeAssetRegistryChanged": false,
		"captureTool": "tools/capture_vc12_main_view_candidate_art.gd",
		"output": OUTPUT_RIDER_SEQUENCE_PATH,
		"outputSizePx": [board_size, board_size],
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceGameCaptureSizePx": [EXPECTED_SIZE.x, EXPECTED_SIZE.y],
		"sourceCandidateSheet": source_path,
		"sourceCandidateSheetSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
		"sourceFrames": FRAME_COUNT,
		"fps": 1000.0 / float(FRAME_INTERVAL_MS),
		"loop": true,
		"cameraZoom": main_ui._camera_zoom,
		"floorMapping": {"stepPx": main_ui._world_floor_step(), "bandPx": main_ui._world_floor_thickness()},
		"shaftId": shaft_id,
		"shaftState": str(shaft.state),
		"shaftFloor": int(shaft.floor),
		"riderFixture": rider_ids.map(func(id: int) -> Dictionary: return {"id": id, "state": "Riding", "kind": "visitor"}),
		"riderMarkerIds": marker_ids,
		"cropSizePx": [CROP_SIZE, CROP_SIZE],
		"magnifiedTileSizePx": [TILE_SIZE, TILE_SIZE],
		"tilePositionsPx": tile_positions,
		"frames": frame_records,
		"uniqueRenderedCropCount": unique_hashes.size(),
		"limitations": [
			"Riders are synthetic review fixtures attached to the elevator passenger roster; this proves renderer placement and idle frame switching, not a real Sim boarding trip.",
			"The candidate character is drawn in the elevator-car window region and candidate landing doors are rendered afterward; this is not final car foreground art, an approved runtime asset, or style/rights acceptance.",
			"The character art remains a candidate, and ART-03/ART-06/VC-12 gates remain open.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_RIDER_SEQUENCE_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write rider sequence manifest: %s" % MANIFEST_RIDER_SEQUENCE_PATH)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured four candidate elevator rider idle frames from the game renderer: %s" % OUTPUT_RIDER_SEQUENCE_PATH)


func _image_sha256(image: Image) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(image.get_data())
	return context.finish().hex_encode()


func _fail(message: String) -> void:
	push_error(message)
	if main_ui != null:
		main_ui.queue_free()
	if game != null:
		game._replace_simulation(null)
	quit(1)
