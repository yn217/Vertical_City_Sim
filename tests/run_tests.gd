extends SceneTree
## Headless acceptance tests.
## Run: Godot --headless --path . -s res://tests/run_tests.gd [-- test_name ...]

const Simulation = preload("res://src/simulation/simulation.gd")
const GameScript = preload("res://src/core/game.gd")
const EventHeap = preload("res://src/core/event_heap.gd")
const AgentLodRenderer = preload("res://src/ui/agent_lod_renderer.gd")
const ElevatorPassengerRenderer = preload("res://src/ui/elevator_passenger_renderer.gd")
const CharacterStateRenderer = preload("res://src/ui/character_state_renderer.gd")

var passed: Array = []
var failed: Array = []
var runtime_definitions: Dictionary = {}
var simulations_to_dispose: Array = []


func _init() -> void:
	var definitions_result: Dictionary = Simulation.load_runtime_definitions()
	if not str(definitions_result.get("error", "")).is_empty():
		push_error(str(definitions_result.error))
		quit(1)
		return
	runtime_definitions = definitions_result.document
	var tests := [
		"vc01_runtime_data",
		"art_04_runtime_entrance",
		"art_05_runtime_3x3_connectivity",
		"art_09_renderer_lod",
		"art_06_runtime_car_interpolation",
		"art_06_elevator_passenger_layout",
		"art_03_candidate_animation_state",
		"art_03_walk_position_interpolation",
		"vc02_clock",
		"bld_01", "bld_02", "bld_03", "bld_05", "bld_06", "bld_07", "bld_04",
		"trn_01", "trn_06", "trn_02_07", "trn_04", "trn_05", "trn_10",
		"eco_03", "eco_04", "eco_05", "agt_01", "eco_01",
		"sav_01", "sav_02", "det_01", "utl_02", "perf_01", "game_simulation_dispose", "arr_01_parking_subway",
		"vc15_expansion_candidates",
		"hot_01_overlap", "hot_02_cleaning_shortage", "hot_03_three_nights", "hot_04_exit_protection",
		"hot_05_save_restore", "hot_06_lobby_capacity", "hot_07_shared_cleaning", "hot_7day_operation",
	]
	# Optional filter: Godot ... -s res://tests/run_tests.gd -- utl_02 trn_05
	var only := OS.get_cmdline_user_args()
	for test_name in tests:
		if not only.is_empty() and not only.has(test_name):
			continue
		var started := Time.get_ticks_msec()
		var check_count_before := passed.size() + failed.size()
		call("test_" + test_name)
		if passed.size() + failed.size() == check_count_before:
			check("HARNESS-%s" % test_name.to_upper(), false, "test produced no checks")
		for simulation in simulations_to_dispose:
			simulation.dispose()
		simulations_to_dispose.clear()
		print("  (%s %d ms)" % [test_name, Time.get_ticks_msec() - started])
	print("")
	print("PASSED %d / FAILED %d" % [passed.size(), failed.size()])
	if passed.is_empty() and failed.is_empty():
		push_error("TEST_HARNESS_NO_RESULTS")
		quit(1)
		return
	for entry in failed:
		print("  FAIL ", entry)
	quit(0 if failed.is_empty() else 1)


func check(id: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed.append(id)
		print("PASS %s %s" % [id, detail])
	else:
		failed.append("%s %s" % [id, detail])
		print("FAIL %s %s" % [id, detail])


func test_vc01_runtime_data() -> void:
	var result: Dictionary = Simulation.load_runtime_definitions()
	var load_error := str(result.get("error", ""))
	if not load_error.is_empty():
		check("VC01-LOAD", false, load_error)
		return
	var definitions: Dictionary = result.document
	var facilities: Array = definitions.get("facilities", [])
	var facility_ids: Array[String] = []
	var transport_ids: Array[String] = []
	for definition in facilities:
		if str(definition.get("category", "")) == "transport":
			transport_ids.append(str(definition.get("id", "")))
		else:
			facility_ids.append(str(definition.get("id", "")))
	facility_ids.sort()
	transport_ids.sort()
	check("VC01-COUNTS", facility_ids.size() == 31 and transport_ids.size() == 2, "%d facilities / %d transports" % [facility_ids.size(), transport_ids.size()])
	check("VC01-RUNTIME-IDS", facility_ids == ["apartment", "apparel", "bakery", "bookstore", "cafe", "cleaning", "convenience", "drugstore", "florist", "hotel_lobby", "hotel_room", "hotel_suite", "hotel_twin", "izakaya", "lobby", "office", "office_a", "office_b", "office_s", "parking", "power", "ramen", "restaurant", "restroom", "retail", "roof_garden", "security", "solar", "subway_gate", "sweets_shop", "water"] and transport_ids == ["elevator_standard", "stairs"], "runtime IDs match the MVP catalog + owner-requested food/retail, office grades and hotel (2026-11-27) + roof garden / solar, parking / subway gate (2026-11-28)")

	var facility_parse: Dictionary = Simulation.load_json_checked("res://data/facilities/office.json")
	var facility_schema_parse: Dictionary = Simulation.load_json_checked("res://data/schemas/facility.schema.json")
	var facility_doc: Dictionary = facility_parse.value
	var facility_schema: Dictionary = facility_schema_parse.value
	check("VC01-SCHEMA-VALID", Simulation._validate_schema_value(facility_doc, facility_schema, "office").is_empty(), "office definition satisfies facility schema")
	var schema_invalid := facility_doc.duplicate(true)
	schema_invalid["unexpectedField"] = true
	check("VC01-SCHEMA-REJECT", not Simulation._validate_schema_value(schema_invalid, facility_schema, "office").is_empty(), "unknown field rejected")
	check("VC01-SEMANTIC-VALID", Simulation._validate_runtime_definition(facility_doc, "facility", "office").is_empty(), "office definition satisfies semantic checks")
	var semantic_invalid := facility_doc.duplicate(true)
	semantic_invalid["widthCells"] = 0
	check("VC01-SEMANTIC-REJECT", not Simulation._validate_runtime_definition(semantic_invalid, "facility", "office").is_empty(), "zero-width facility rejected")


func test_art_04_runtime_entrance() -> void:
	# Compare the approved runtime definitions with the design-only visual asset spec,
	# then exercise each facility's entrance through the real transport graph.
	var asset_result: Dictionary = Simulation.load_json_checked("res://data/spec/facility_assets_v04.json")
	var assets_by_id: Dictionary = {}
	if not str(asset_result.get("error", "")).is_empty():
		check("ART-04-SPEC-LOAD", false, str(asset_result.error))
		return
	for asset in asset_result.value.get("assets", []):
		assets_by_id[str(asset.get("id", ""))] = asset
	for facility_id in ["lobby", "office", "apartment", "convenience", "cafe"]:
		var asset: Dictionary = assets_by_id.get(facility_id, {})
		var simulation = new_sim()
		var definition: Dictionary = simulation.definitions.get(facility_id, {})
		var geometry_matches := not asset.is_empty() and not definition.is_empty()
		geometry_matches = geometry_matches and str(definition.get("assetId", "")) == facility_id
		geometry_matches = geometry_matches and int(asset.get("pixelWidth", -1)) == int(definition.get("widthCells", 0)) * 128
		geometry_matches = geometry_matches and int(asset.get("pixelHeight", -1)) == int(definition.get("heightFloors", 0)) * 160
		var art_entrances: Array = asset.get("entrances", [])
		var runtime_entrances: Array = definition.get("entrances", [])
		geometry_matches = geometry_matches and art_entrances.size() == runtime_entrances.size()
		if geometry_matches:
			for entrance_index in runtime_entrances.size():
				var art_entrance: Dictionary = art_entrances[entrance_index]
				var runtime_entrance: Dictionary = runtime_entrances[entrance_index]
				var expected_top_index := int(definition.heightFloors) - 1 - int(runtime_entrance.floorOffset)
				geometry_matches = geometry_matches and is_equal_approx(float(art_entrance.xPx), float(runtime_entrance.xOffsetCells) * 128.0)
				geometry_matches = geometry_matches and int(art_entrance.floorTopIndex) == expected_top_index
		var placement: Dictionary = simulation.submit("PlaceFacility", {"definitionId": facility_id, "x": 24, "floor": 1})
		var connected := false
		var route_ok := false
		var entrance_x := -1.0
		if placement.success:
			finish_construction(simulation)
			var facility_id_runtime := int(placement.affectedIds[0])
			var facility: Dictionary = simulation.facilities[facility_id_runtime]
			entrance_x = simulation.building.facility_entrance_x(facility)
			var entrance_floor: int = simulation.building.facility_entrance_floor(facility)
			connected = simulation.transport.is_reachable(entrance_floor, entrance_x)
			var route: Dictionary = simulation.transport.find_route(
				int(simulation.entrance.floor), float(simulation.entrance.x), entrance_floor, entrance_x
			)
			route_ok = bool(route.get("ok", false))
		check("ART-04-%s" % facility_id, geometry_matches and placement.success and connected and route_ok, "geometry=%s x=%.2f connected=%s route=%s" % [geometry_matches, entrance_x, connected, route_ok])


func test_art_05_runtime_3x3_connectivity() -> void:
	# Mirror the review fixture in the real Sim: three contiguous floors, one EV,
	# two adjacent-but-nonoverlapping stair spans, and nine representative facilities.
	var sim = new_sim()
	var floor_results: Array[Dictionary] = [
		sim.submit("BuildFloor", {"floor": 1, "xStart": 20, "xEnd": 23}),
		sim.submit("BuildFloor", {"floor": 2, "xStart": 20, "xEnd": 39}),
		sim.submit("BuildFloor", {"floor": 3, "xStart": 20, "xEnd": 39}),
	]
	var floors_built := true
	for result in floor_results:
		floors_built = floors_built and bool(result.get("success", false))
	check("ART-05-GRID-FLOORS", floors_built, "1F entrance span and 2F/3F contiguous spans")
	if not floors_built:
		return
	var elevator_result: Dictionary = sim.submit("BuildElevator", {"x": 20, "minFloor": 1, "maxFloor": 3, "stops": [1, 2, 3]})
	var lower_stairs_result: Dictionary = sim.submit("BuildStairs", {"x": 22, "lowerFloor": 1})
	var upper_stairs_result: Dictionary = sim.submit("BuildStairs", {"x": 23, "lowerFloor": 2})
	var transport_built := bool(elevator_result.get("success", false)) and bool(lower_stairs_result.get("success", false)) and bool(upper_stairs_result.get("success", false))
	check("ART-05-GRID-TRANSPORT", transport_built, "EV stops 1F-3F; stairs span 1F-2F and 2F-3F")
	if not transport_built:
		return
	var elevator_id := int(elevator_result.affectedIds[0])
	var placements: Array[Dictionary] = [
		{"id": "lobby", "floor": 1, "x": 24},
		{"id": "office", "floor": 1, "x": 28},
		{"id": "apartment", "floor": 1, "x": 34},
		{"id": "convenience", "floor": 2, "x": 24},
		{"id": "cafe", "floor": 2, "x": 28},
		{"id": "office", "floor": 2, "x": 33},
		{"id": "apartment", "floor": 3, "x": 24},
		{"id": "cafe", "floor": 3, "x": 29},
		{"id": "lobby", "floor": 3, "x": 34},
	]
	var facility_ids: Array[int] = []
	var placement_ok := true
	for placement in placements:
		var result: Dictionary = sim.submit("PlaceFacility", {"definitionId": placement.id, "floor": placement.floor, "x": placement.x})
		if not bool(result.get("success", false)):
			placement_ok = false
			break
		facility_ids.append(int(result.affectedIds[0]))
	check("ART-05-GRID-PLACEMENTS", placement_ok and facility_ids.size() == 9, "%d/9 representative rooms placed" % facility_ids.size())
	if not placement_ok:
		return
	finish_construction(sim)
	var structures_operating := str(sim.shafts[elevator_id].lifecycle) == "Operating"
	for stair_id in sim.stairs:
		structures_operating = structures_operating and str(sim.stairs[stair_id].lifecycle) == "Operating"
	var all_facilities_accessible := true
	for facility_id in facility_ids:
		all_facilities_accessible = all_facilities_accessible and str(sim.facilities[facility_id].state) in ["Vacant", "Operating"]
	check("ART-05-GRID-COMPLETION", structures_operating and all_facilities_accessible, "EV/stairs complete; all rooms leave BlockedAccess")
	var routed_rooms := 0
	var stair_only_rooms := 0
	var elevator_only_rooms := 0
	var transport_legs := 0
	var stair_lifecycles: Dictionary = {}
	for stair_id in sim.stairs:
		stair_lifecycles[int(stair_id)] = str(sim.stairs[stair_id].lifecycle)
		sim.stairs[stair_id]["lifecycle"] = "Constructing"
	sim.transport.mark_dirty()
	for facility_id in facility_ids:
		var facility: Dictionary = sim.facilities[facility_id]
		var entrance_floor: int = sim.building.facility_entrance_floor(facility)
		var entrance_x: float = sim.building.facility_entrance_x(facility)
		var route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), entrance_floor, entrance_x)
		if not bool(route.get("ok", false)) or not sim.transport.is_reachable(entrance_floor, entrance_x):
			continue
		routed_rooms += 1
		for leg in route.legs:
			if str(leg.get("type", "")) in ["stair", "ev"]:
				transport_legs += 1
		if entrance_floor == 1:
			continue
		var elevator_route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), entrance_floor, entrance_x)
		var elevator_leg_count := 0
		var elevator_route_has_stairs := false
		if bool(elevator_route.get("ok", false)):
			for leg in elevator_route.legs:
				if str(leg.get("type", "")) == "ev":
					elevator_leg_count += 1
				elif str(leg.get("type", "")) == "stair":
					elevator_route_has_stairs = true
		if bool(elevator_route.get("ok", false)) and elevator_leg_count > 0 and not elevator_route_has_stairs:
			elevator_only_rooms += 1
	for stair_id in sim.stairs:
		sim.stairs[stair_id]["lifecycle"] = str(stair_lifecycles[int(stair_id)])
	sim.transport.mark_dirty()
	for facility_id in facility_ids:
		var facility: Dictionary = sim.facilities[facility_id]
		var entrance_floor: int = sim.building.facility_entrance_floor(facility)
		if entrance_floor == 1:
			continue
		var entrance_x: float = sim.building.facility_entrance_x(facility)
		var stair_route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), entrance_floor, entrance_x, elevator_id)
		var stair_leg_count := 0
		if bool(stair_route.get("ok", false)):
			for leg in stair_route.legs:
				if str(leg.get("type", "")) == "stair":
					stair_leg_count += 1
		if bool(stair_route.get("ok", false)) and stair_leg_count == entrance_floor - 1:
			stair_only_rooms += 1
	check("ART-05-GRID-ROUTES", routed_rooms == 9 and transport_legs >= 6, "%d/9 rooms routed; %d stair/EV legs" % [routed_rooms, transport_legs])
	check("ART-05-GRID-ELEVATOR-ALTERNATE", elevator_only_rooms == 6, "%d/6 upper-floor rooms reachable with both stair links unavailable" % elevator_only_rooms)
	check("ART-05-GRID-STAIR-ALTERNATE", stair_only_rooms == 6, "%d/6 upper-floor rooms reachable with the EV excluded" % stair_only_rooms)


func test_art_09_renderer_lod() -> void:
	var persons: Dictionary = {}
	for index in range(48):
		persons[index + 1] = {
			"kind": "visitor" if index % 2 == 0 else "office_worker",
			"state": ["Walking", "Waiting", "Using", "AtWork"][index % 4],
			"floor": 1 + (index / 24),
			"x": 20.0 + float(index % 12) * 0.2,
		}
	persons[100] = {"kind": "visitor", "state": "Outside", "floor": 1, "x": 20.0}
	persons[101] = {"kind": "office_worker", "state": "Riding", "floor": 1, "x": 20.0}
	persons[102] = {"kind": "visitor", "state": "Stairs", "floor": 1, "x": 30.5, "legIndex": 0, "legs": [{"type": "stair", "from": 1, "to": 2}], "legTimerMs": 6_000}
	persons[1]["legs"] = [{"type": "walk", "x": 28.0}]
	persons[1]["legIndex"] = 0
	var before: Dictionary = persons.duplicate(true)
	var near_batches: Array[Dictionary] = AgentLodRenderer.build_batches(persons, 1.0)
	var far_batches: Array[Dictionary] = AgentLodRenderer.build_batches(
		persons, 0.25, true, 500.0, 0.35)
	var near_count := 0
	var far_count := 0
	var stair_travelers := 0
	for batch in near_batches:
		near_count += int(batch.count)
	for batch in far_batches:
		far_count += int(batch.count)
	for person in persons.values():
		if str(person.get("state", "")) == "Stairs":
			stair_travelers += 1
	check("ART-09-LOD-COUNTS", near_count == 49 and far_count + stair_travelers == 49, "near=%d far batches=%d individual stair travelers=%d logical=49" % [near_count, far_count, stair_travelers])
	check("ART-09-LOD-REDUCTION", far_batches.size() < near_batches.size(), "%d individual markers -> %d distant markers" % [near_batches.size(), far_batches.size()])
	check("ART-09-LOD-STAIRS", stair_travelers == 1 and far_count == 48, "one moving stair traveler stays out of floor-grouped batches")
	var interpolated_walk_found := false
	for batch in far_batches:
		if int(batch.floor) == 1 and bool(batch.visitor) and float(batch.x) > 20.82:
			interpolated_walk_found = true
	check("ART-09-LOD-WALK-INTERPOLATION", interpolated_walk_found, "far grouped marker includes half-step walking interpolation")
	check("ART-09-LOD-STATE", persons == before, "renderer leaves all actor states and locations unchanged")


func test_art_06_runtime_car_interpolation() -> void:
	# Exercise the renderer-facing elevator position against a real 1F->10F trip.
	var sim = tower(10)
	spawn_trace(sim, 1, 1, 31.0, 10)
	if sim.shafts.is_empty():
		check("ART-06-MOTION-SHAFT", false, "tower fixture has no elevator shaft")
		return
	var shaft: Dictionary = sim.shafts.values()[0]
	var started := run_until(sim, func() -> bool: return str(shaft.state) == "Moving", 120)
	if not started:
		check("ART-06-MOTION-START", false, "elevator did not enter Moving state")
		return
	var from_index: int = sim.floor_index(int(shaft.fromFloor))
	var to_index: int = sim.floor_index(int(shaft.target))
	var depart_ms := float(shaft.departMs)
	var arrive_ms := float(shaft.arriveMs)
	var direction := signi(to_index - from_index)
	var positions: Array[float] = [sim.transport.car_position(shaft, depart_ms)]
	for fraction in [0.25, 0.5, 0.75]:
		positions.append(sim.transport.car_position(shaft, lerpf(depart_ms, arrive_ms, float(fraction))))
	positions.append(sim.transport.car_position(shaft, arrive_ms))
	positions.append(sim.transport.car_position(shaft, arrive_ms + 1.0))
	var monotonic := true
	for index in range(positions.size() - 1):
		if (positions[index + 1] - positions[index]) * direction < -0.0001:
			monotonic = false
	var intermediate := true
	for index in range(1, positions.size() - 2):
		if positions[index] <= from_index or positions[index] >= to_index:
			intermediate = false
	check("ART-06-MOTION-ANCHORS", is_equal_approx(positions[0], from_index) and is_equal_approx(positions[4], to_index) and is_equal_approx(positions[5], to_index), "from=%.2f to=%.2f" % [positions[0], positions[4]])
	check("ART-06-MOTION-PROGRESS", monotonic and intermediate, str(positions))
	var reached_opening := run_until(sim, func() -> bool: return str(shaft.state) == "Opening", 120)
	if not reached_opening:
		check("ART-06-DOOR-OPENING", false, "elevator did not enter Opening")
		return
	var target_floor := int(shaft.floor)
	var opening_start_ms := int(shaft.arriveMs)
	var opening_fractions: Array[float] = [
		sim.transport.door_open_fraction(shaft, target_floor, float(opening_start_ms)),
		sim.transport.door_open_fraction(shaft, target_floor, float(opening_start_ms + 1_000)),
		sim.transport.door_open_fraction(shaft, target_floor, float(opening_start_ms + 2_000)),
	]
	var other_floor_fraction: float = sim.transport.door_open_fraction(shaft, target_floor - 1, float(opening_start_ms + 1_000))
	check("ART-06-DOOR-OPENING", is_equal_approx(opening_fractions[0], 0.0) and is_equal_approx(opening_fractions[1], 0.5) and is_equal_approx(opening_fractions[2], 1.0) and is_equal_approx(other_floor_fraction, 0.0), "opening=%s other-floor=%.2f" % [str(opening_fractions), other_floor_fraction])
	var reached_boarding := run_until(sim, func() -> bool: return str(shaft.state) == "Boarding", 10)
	check("ART-06-DOOR-BOARDING", reached_boarding and is_equal_approx(sim.transport.door_open_fraction(shaft, target_floor, float(sim.time_ms)), 1.0), "state=%s fraction=%.2f" % [str(shaft.state), sim.transport.door_open_fraction(shaft, target_floor, float(sim.time_ms))])
	var reached_closing := run_until(sim, func() -> bool: return str(shaft.state) == "Closing", 10)
	if not reached_closing:
		check("ART-06-DOOR-CLOSING", false, "elevator did not enter Closing")
		return
	var closing_start_ms := int(shaft.departMs)
	var closing_start_fraction: float = sim.transport.door_open_fraction(shaft, target_floor, float(closing_start_ms))
	var closing_half_fraction: float = sim.transport.door_open_fraction(shaft, target_floor, float(closing_start_ms + 1_000))
	var completed_close := run_until(sim, func() -> bool: return str(shaft.state) != "Closing", 10)
	var closed_fraction: float = sim.transport.door_open_fraction(shaft, target_floor, float(sim.time_ms))
	check("ART-06-DOOR-CLOSING", completed_close and is_equal_approx(closing_start_fraction, 1.0) and is_equal_approx(closing_half_fraction, 0.5) and is_equal_approx(closed_fraction, 0.0), "closing=%.2f/%.2f closed=%.2f state=%s" % [closing_start_fraction, closing_half_fraction, closed_fraction, str(shaft.state)])


func test_art_06_elevator_passenger_layout() -> void:
	var persons := {
		11: {"kind": "visitor", "state": "Riding"},
		12: {"kind": "office_worker", "state": "Boarding"},
		13: {"kind": "visitor", "state": "Walking"},
		14: {"kind": "visitor", "state": "Riding"},
	}
	var before: Dictionary = persons.duplicate(true)
	var shaft := {"passengers": [11], "boarding": [12, 13], "alighting": [14]}
	var car_rect := Rect2(Vector2(100.0, 200.0), Vector2(40.0, 30.0))
	var near_markers := ElevatorPassengerRenderer.marker_layout(shaft, persons, car_rect, 1.0)
	var near_ids: Array[int] = []
	var inside_car := true
	for marker in near_markers:
		near_ids.append(int(marker.get("personId", -1)))
		inside_car = inside_car and car_rect.has_point(marker.position)
	var far_markers := ElevatorPassengerRenderer.marker_layout(shaft, persons, car_rect, 0.25)
	var far_total := 0
	for marker in far_markers:
		far_total += int(marker.count)
	check("ART-06-RIDERS-TRANSITION-ROSTERS", near_markers.size() == 3 and near_ids == [11, 12, 14], str(near_ids))
	check("ART-06-RIDERS-IN-CAR", inside_car and far_total == 3, "inside=%s far grouped count=%d" % [str(inside_car), far_total])
	check("ART-06-RIDERS-LOD-STATE", persons == before, "renderer leaves passenger state unchanged")


func test_art_03_candidate_animation_state() -> void:
	var walking_states := ["Walking", "Stairs"]
	var stationary_states := ["Waiting", "AtWork", "Home", "Using", "ShopQueue", "Riding", "Boarding", "Arrived"]
	var moving_ok := true
	var stationary_ok := true
	for state in walking_states:
		moving_ok = moving_ok and CharacterStateRenderer.uses_walk_cycle(state)
	for state in stationary_states:
		stationary_ok = stationary_ok and not CharacterStateRenderer.uses_walk_cycle(state)
	var waiting_idle := CharacterStateRenderer.candidate_animation_for_state("Waiting") == "idle"
	var walking_action_ok := true
	for state in walking_states:
		walking_action_ok = walking_action_ok and CharacterStateRenderer.candidate_animation_for_state(state) == "walk"
	var fallback_ok := true
	for state in ["AtWork", "Home", "Using", "ShopQueue", "Boarding", "Arrived"]:
		fallback_ok = fallback_ok and CharacterStateRenderer.candidate_animation_for_state(state) == ""
	var riding_idle := CharacterStateRenderer.candidate_animation_for_state("Riding") == "idle"
	var explicit_sit_ok := CharacterStateRenderer.candidate_animation_for_state("Using", "sit") == "sit"
	var explicit_rest_ok := CharacterStateRenderer.candidate_animation_for_state("Using", "rest") == "sit"
	var unspecified_using_stays_fallback := CharacterStateRenderer.candidate_animation_for_state("Using") == ""
	var unrelated_action_stays_fallback := CharacterStateRenderer.candidate_animation_for_state("Using", "work") == ""
	var direction_ok := (
		not CharacterStateRenderer.candidate_walk_flips_horizontally("Walking", 20.0, 21.0, 1, 1)
		and CharacterStateRenderer.candidate_walk_flips_horizontally("Walking", 21.0, 20.0, 1, 1)
		and not CharacterStateRenderer.candidate_walk_flips_horizontally("Walking", 20.0, 20.0, 1, 1)
		and not CharacterStateRenderer.candidate_walk_flips_horizontally("Stairs", 20.0, 20.0, 1, 2)
		and CharacterStateRenderer.candidate_walk_flips_horizontally("Stairs", 20.0, 20.0, 2, 1)
		and not CharacterStateRenderer.candidate_walk_flips_horizontally("Waiting", 21.0, 20.0, 1, 1)
	)
	check("ART-03-WALK-CYCLE-STATE", moving_ok and walking_action_ok, str(walking_states))
	check("ART-03-WAITING-RIDING-IDLE-STATE", stationary_ok and waiting_idle and riding_idle and fallback_ok, str(stationary_states))
	check("ART-03-USING-SIT-EXPLICIT-REVIEW-ACTION", explicit_sit_ok and explicit_rest_ok and unspecified_using_stays_fallback and unrelated_action_stays_fallback, "Using only selects the sit candidate for explicit sit/rest review metadata")
	check("ART-03-WALK-DIRECTION-CANDIDATE", direction_ok, "walk mirrors for leftward travel and descending stairs only")


func test_art_03_walk_position_interpolation() -> void:
	var halfway_right := CharacterStateRenderer.interpolated_walk_x("Walking", 20.0, 21.0, 500.0, 0.35)
	var halfway_left := CharacterStateRenderer.interpolated_walk_x("Walking", 21.0, 20.0, 500.0, 0.35)
	var clamped_to_target := CharacterStateRenderer.interpolated_walk_x("Walking", 20.0, 20.1, 1000.0, 0.35)
	var nonwalking_unchanged := CharacterStateRenderer.interpolated_walk_x("Waiting", 20.0, 21.0, 500.0, 0.35) == 20.0
	var within_one_step := is_equal_approx(CharacterStateRenderer.interpolated_walk_x("Walking", 20.0, 21.0, 1500.0, 0.35), 20.35)
	check("ART-03-WALK-POSITION-INTERPOLATION", is_equal_approx(halfway_right, 20.175) and is_equal_approx(halfway_left, 20.825) and is_equal_approx(clamped_to_target, 20.1) and nonwalking_unchanged and within_one_step, "right=%.3f left=%.3f target=%.3f" % [halfway_right, halfway_left, clamped_to_target])


func test_vc02_clock() -> void:
	var game = GameScript.new()
	var start_error: String = game.new_game({"seed": 314159})
	if not start_error.is_empty() or game.sim == null:
		check("VC02-START", false, start_error)
		game.free()
		return
	var start_time := int(game.sim.time_ms)
	check("VC02-FIXED-SEED", int(game.sim.seed) == 314159, "seed=%d" % int(game.sim.seed))
	game.submit_command("SetSpeed", {"speed": 1})
	game._process(0.005)
	check("VC02-SUBSTEP", int(game.sim.time_ms) == start_time and is_equal_approx(game.interpolation_ms(), 300.0), "time remains on integer-second boundary")
	game._process(0.012)
	check("VC02-INTEGER-MS", int(game.sim.time_ms) == start_time + 1_000 and int(game.sim.time_ms) % 1_000 == 0, "time=%d" % int(game.sim.time_ms))
	var pause_result: Dictionary = game.submit_command("Pause", {"paused": true})
	var paused_at := int(game.sim.time_ms)
	game._process(0.5)
	check("VC02-PAUSE", pause_result.success and game.speed == 0 and int(game.sim.time_ms) == paused_at, "paused clock does not advance")
	var resume_result: Dictionary = game.submit_command("Pause", {"paused": false})
	check("VC02-RESUME", resume_result.success and game.speed == 1, "resume restores previous speed")
	game.submit_command("SetSpeed", {"speed": 4})
	var invalid_speed: Dictionary = game.submit_command("SetSpeed", {"speed": 3})
	check("VC02-SPEED-VALIDATION", game.speed == 4 and invalid_speed.reasonCode == "SPEED_INVALID", "invalid speed rejected without changing speed")
	game.submit_command("Pause", {"paused": true})
	game.submit_command("Pause", {"paused": false})
	check("VC02-RESUME-SPEED", game.speed == 4, "pause/resume preserves selected multiplier")
	var command_history_valid: bool = game.command_history.size() == 7
	for index in game.command_history.size():
		var command: Dictionary = game.command_history[index]
		command_history_valid = command_history_valid and int(command.get("id", -1)) == index + 1 and command.has("submittedTickMs") and command.has("expectedRevision") and command.has("kind") and command.has("payload") and command.has("result")
	check("VC02-COMMAND-AUDIT", command_history_valid, "7 bus commands have ordered IDs and complete audit envelopes")
	var event_heap = EventHeap.new()
	for entry in [
		[500, 2, 1, 1, "car", 0],
		[500, 1, 8, 5, "person", 0],
		[500, 1, 3, 9, "person", 0],
		[500, 1, 3, 2, "person", 0],
		[499, 9, 99, 10, "person", 0],
	]:
		event_heap.push(entry)
	var event_sequence_order: Array[int] = []
	while event_heap.size() > 0:
		event_sequence_order.append(int(event_heap.pop()[3]))
	check("VC02-EVENT-ORDER", event_sequence_order == [10, 2, 9, 5, 1], "sequence=%s" % str(event_sequence_order))
	game.sim.dispose()
	game.sim = null
	game.free()

	# A frame overrun may delay the simulation, but must never discard elapsed game time.
	var overloaded_game = GameScript.new()
	var overloaded_error: String = overloaded_game.new_game({"seed": 314159})
	if not overloaded_error.is_empty() or overloaded_game.sim == null:
		check("VC02-OVERRUN-START", false, overloaded_error)
		overloaded_game.free()
		return
	var overloaded_start := int(overloaded_game.sim.time_ms)
	overloaded_game.submit_command("SetSpeed", {"speed": 8})
	overloaded_game._process(1.3)
	var backlog_after_frame := float(overloaded_game.accumulator)
	var retained_backlog: bool = overloaded_game.slowed and int(overloaded_game.sim.time_ms) == overloaded_start + 600_000 and is_equal_approx(backlog_after_frame, 24.0)
	overloaded_game.submit_command("Pause", {"paused": true})
	overloaded_game._process(0.5)
	var paused_backlog_retained: bool = overloaded_game.speed == 0 and int(overloaded_game.sim.time_ms) == overloaded_start + 600_000 and is_equal_approx(float(overloaded_game.accumulator), 24.0)
	overloaded_game.submit_command("Pause", {"paused": false})
	overloaded_game._process(0.0)
	var caught_up_without_loss: bool = not overloaded_game.slowed and int(overloaded_game.sim.time_ms) == overloaded_start + 624_000 and is_zero_approx(overloaded_game.accumulator)
	check("VC02-OVERRUN-RETAIN", retained_backlog, "backlog=%.3fs after 600-step frame" % backlog_after_frame)
	check("VC02-OVERRUN-PAUSE", paused_backlog_retained, "pause holds unprocessed simulation time without advancing")
	check("VC02-OVERRUN-CATCHUP", caught_up_without_loss, "all 624 game seconds processed without dropping time")
	overloaded_game.sim.dispose()
	overloaded_game.sim = null
	overloaded_game.free()

	# Deadline events inside a fixed one-second tick must mutate the world at
	# their exact millisecond timestamp, not at the tick boundary.
	var deadline_sim = new_sim()
	var cafe_result: Dictionary = deadline_sim.submit("PlaceFacility", {"definitionId": "cafe", "x": 24, "floor": 1})
	var cafe_id := int(cafe_result.affectedIds[0]) if cafe_result.success else 0
	if cafe_id == 0:
		check("VC02-DEADLINE-EVENT", false, "could not create direct-operated event fixture")
		return
	var cafe: Dictionary = deadline_sim.facilities[cafe_id]
	deadline_sim.building._complete_facility(cafe)
	cafe["inUse"] = 1
	cafe["present"] = 1
	var visitor: Dictionary = deadline_sim.agents.spawn("visitor", {
		"state": "Using",
		"targetFacility": cafe_id,
		"price": 900,
		"floor": deadline_sim.building.facility_entrance_floor(cafe),
		"x": deadline_sim.building.facility_entrance_x(cafe),
		"restSinceMs": deadline_sim.time_ms,
		"after": "hold",
	})
	var deadline_start_ms := int(deadline_sim.time_ms)
	var use_done_ms := deadline_start_ms + 500
	var visitor_start_x := float(visitor.x)
	deadline_sim.agents.wake(visitor, use_done_ms, "use_done")
	deadline_sim.step_second()
	var sales_time_ms := -1
	for entry in deadline_sim.ledger:
		if str(entry.get("category", "")) == "sales" and int(entry.get("facilityId", 0)) == cafe_id:
			sales_time_ms = int(entry.timeMs)
	var walked_cells := absf(float(visitor.x) - visitor_start_x)
	var max_walk_after_deadline: float = float(deadline_sim.transport.WALK_CELLS_PER_SEC) * 0.5
	check("VC02-DEADLINE-EVENT", sales_time_ms == use_done_ms and int(deadline_sim.time_ms) == deadline_start_ms + 1_000, "deadline=%d salesAt=%d final=%d" % [use_done_ms, sales_time_ms, deadline_sim.time_ms])
	check("VC02-DEADLINE-WALK", str(visitor.state) == "Walking" and walked_cells > 0.0 and walked_cells <= max_walk_after_deadline + 0.000001, "walked=%.6f maxAfterDeadline=%.6f" % [walked_cells, max_walk_after_deadline])

	var ev_deadline_sim = tower(11, [30], {"sandbox": true})
	var ev_passenger: Dictionary = ev_deadline_sim.agents.spawn("visitor")
	ev_passenger["floor"] = 1
	ev_passenger["x"] = 30.0
	ev_deadline_sim.agents.go(ev_passenger, 11, 30.0, "hold")
	var ev_trip_id := int(ev_passenger.get("trafficTripId", 0))
	var ev_shaft: Dictionary = ev_deadline_sim.shafts.values()[0]
	var ev_arrived := false
	for _second in 60:
		if str(ev_passenger.state) == "Arrived":
			ev_arrived = true
			break
		ev_deadline_sim.step_second()
	ev_arrived = ev_arrived or str(ev_passenger.state) == "Arrived"
	var ev_alight_event_ms := -1
	for event in ev_deadline_sim.stats.get("transportEvents", []):
		if int(event[3]) == ev_trip_id:
			ev_alight_event_ms = int(event[0])
	var expected_ev_alight_ms := int(ev_shaft.arriveMs) + 4_000
	check("VC02-EV-DEADLINE", ev_arrived and ev_alight_event_ms == expected_ev_alight_ms and int(ev_passenger.legStartMs) == expected_ev_alight_ms, "arrive=%d alight=%d legStart=%d expected=%d" % [ev_shaft.arriveMs, ev_alight_event_ms, ev_passenger.legStartMs, expected_ev_alight_ms])


func _track_simulation(simulation):
	simulations_to_dispose.append(simulation)
	return simulation


func new_sim(overrides: Dictionary = {}):
	var sim = _track_simulation(Simulation.new())
	var error: String = sim.setup_from_files("res://data/scenarios/freeplay_normal.json", overrides)
	assert(error.is_empty(), error)
	return sim


func ok(sim, kind: String, payload: Dictionary) -> Dictionary:
	var result: Dictionary = sim.submit(kind, payload)
	if not result.success:
		push_error("command %s failed: %s" % [kind, result.reasonCode])
	return result


func run_until(sim, predicate: Callable, max_seconds: int) -> bool:
	for i in max_seconds:
		if predicate.call():
			return true
		sim.step_second()
	return predicate.call()


func finish_construction(sim) -> void:
	run_until(sim, func() -> bool:
		for facility in sim.facilities.values():
			if str(facility.state) == "Constructing":
				return false
		for shaft in sim.shafts.values():
			if str(shaft.lifecycle) == "Constructing":
				return false
		for stair in sim.stairs.values():
			if str(stair.get("lifecycle", "Operating")) == "Constructing":
				return false
		return true, 200_000)


## Floors 1..top over cells 24..39 plus one general EV at x=30 serving all floors.
func tower(top: int, elevators: Array = [30], overrides: Dictionary = {}):
	var sim = new_sim(overrides)
	for f in range(2, top + 1):
		ok(sim, "BuildFloor", {"floor": f, "xStart": 24, "xEnd": 39})
	for x in elevators:
		var stops: Array = []
		for f in range(1, top + 1):
			stops.append(f)
		ok(sim, "BuildElevator", {"x": x, "minFloor": 1, "maxFloor": top, "stops": stops})
	finish_construction(sim)
	return sim


# ---------------------------------------------------------------- building

func test_bld_01() -> void:
	var sim = new_sim()
	var cash: int = sim.cash
	var next_id: int = sim.next_ids.facility
	var result: Dictionary = sim.submit("PlaceFacility", {"definitionId": "office", "x": 2, "floor": 1})
	check("BLD-01", not result.success and result.reasonCode == "NO_SUPPORT" and sim.cash == cash and sim.next_ids.facility == next_id, result.reasonCode)


func test_bld_02() -> void:
	var sim = new_sim()
	var cash: int = sim.cash
	var a: Dictionary = sim.submit("BuildFloor", {"floor": 3, "xStart": 24, "xEnd": 30})
	var b: Dictionary = sim.submit("BuildFloor", {"floor": 1, "xStart": 60, "xEnd": 70})
	ok(sim, "PlaceFacility", {"definitionId": "office", "x": 24, "floor": 1})
	var cash_after: int = sim.cash
	var c: Dictionary = sim.submit("PlaceFacility", {"definitionId": "cafe", "x": 26, "floor": 1})
	var d: Dictionary = sim.submit("PlaceFacility", {"definitionId": "restaurant", "x": 30, "floor": 1})
	check("BLD-02", a.reasonCode == "NO_SUPPORT" and b.reasonCode == "OUT_OF_BOUNDS" and c.reasonCode == "OCCUPIED" and d.reasonCode == "RANK_LOCKED" and sim.cash == cash_after and cash_after == cash - 6_000_000, "%s/%s/%s/%s" % [a.reasonCode, b.reasonCode, c.reasonCode, d.reasonCode])


func test_bld_03() -> void:
	var sim = new_sim()
	var before: int = sim.cash
	var preview: Dictionary = sim.preview("BuildFloor", {"floor": 2, "xStart": 35, "xEnd": 24})
	var cash_after_preview: int = sim.cash
	var result: Dictionary = sim.submit("BuildFloor", {"floor": 2, "xStart": 35, "xEnd": 24})
	check("BLD-03", preview.ok and int(preview.cost) == 1_200_000 and cash_after_preview == before and result.costYen == 1_200_000 and sim.cash == before - 1_200_000 and int(sim.ledger[-1].amountYen) == -1_200_000 and result.affectedIds.size() == 12)


func test_bld_05() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	var placed: Dictionary = ok(sim, "PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2})
	var id: int = placed.affectedIds[0]
	finish_construction(sim)
	var blocked: String = sim.facilities[id].state
	ok(sim, "BuildStairs", {"x": 26, "lowerFloor": 1})
	finish_construction(sim)
	var after: String = sim.facilities[id].state
	check("BLD-05", placed.warnings.has("WARN_ACCESS_MISSING") and blocked == "BlockedAccess" and after == "Vacant", "%s -> %s" % [blocked, after])


func test_bld_06() -> void:
	var sim = new_sim()
	var stale: int = sim.revision
	ok(sim, "BuildFloor", {"floor": 1, "xStart": 40, "xEnd": 41})
	var cash: int = sim.cash
	var ids: Dictionary = sim.next_ids.duplicate()
	var ledger_size: int = sim.ledger.size()
	var result: Dictionary = sim.submit("PlaceFacility", {"definitionId": "office", "x": 24, "floor": 1, "expectedRevision": stale})
	check("BLD-06", result.reasonCode == "STALE_REVISION" and sim.cash == cash and sim.next_ids == ids and sim.ledger.size() == ledger_size and sim.facilities.is_empty())


func test_bld_07() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": -1, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildStairs", {"x": 30, "lowerFloor": -1})
	finish_construction(sim)
	var route: Dictionary = sim.transport.find_route(1, 32.0, -1, 36.0)
	var floors_seen := {}
	for leg in route.legs:
		floors_seen[int(leg.get("floor", leg.get("to", 1)))] = true
	var stair: Dictionary = sim.stairs.values()[0]
	var diff: int = absi(Simulation.floor_index(1) - Simulation.floor_index(-1))
	check("BLD-07", diff == 1 and int(stair.upper) == 1 and route.ok and not floors_seen.has(0) and int(sim.ledger[0].amountYen) == -3_200_000, "diff=%d legs=%d" % [diff, route.legs.size()])


func test_bld_04() -> void:
	var sim = new_sim()
	ok(sim, "PlaceFacility", {"definitionId": "office", "x": 24, "floor": 1})
	finish_construction(sim)
	var office: Dictionary = sim.facilities.values()[0]
	sim.economy.start_contract(office)
	var refused: Dictionary = sim.submit("RemoveFacility", {"facilityId": int(office.id)})
	sim.time_ms = 9 * 3_600_000
	run_until(sim, func() -> bool: return int(office.present) >= 3, 7200)
	var people_inside: int = office.present
	var cash: int = sim.cash
	var removal: Dictionary = sim.submit("RemoveFacility", {"facilityId": int(office.id), "confirmTermination": true})
	# Evicted occupants leave at once; the facility is Closing until nobody is inside or using it.
	var closing: bool = not sim.facilities.has(int(office.id)) or str(sim.facilities[int(office.id)].state) == "Closing"
	run_until(sim, func() -> bool: return not sim.facilities.has(int(office.id)), 3600)
	var dangling := 0
	for person in sim.persons.values():
		if int(person.workId) == int(office.id) or int(person.targetFacility) == int(office.id):
			dangling += 1
	check("BLD-04", refused.reasonCode == "CONTRACT_ACTIVE" and people_inside > 0 and removal.success and closing and sim.cash == cash - 300_000 and not sim.facilities.has(int(office.id)) and dangling == 0 and sim.contracts.is_empty() and sim.validate_invariants().is_empty(), "inside=%d dangling=%d" % [people_inside, dangling])


# ---------------------------------------------------------------- transport

func test_trn_01() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": -1, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildStairs", {"x": 26, "lowerFloor": -1})
	ok(sim, "BuildStairs", {"x": 37, "lowerFloor": 1})
	finish_construction(sim)
	var down: Dictionary = sim.transport.find_route(2, 30.0, -1, 30.0)
	var stair_floors: Array = []
	for leg in down.legs:
		if str(leg.type) == "stair":
			stair_floors.append([int(leg.from), int(leg.to)])
	check("TRN-01", down.ok and stair_floors == [[2, 1], [1, -1]], str(stair_floors))


func test_trn_06() -> void:
	var shaft := {"maxSpeed": 2.5, "acceleration": 1.0}
	var sim = new_sim()
	var a: int = sim.transport.travel_ms(shaft, 1, 2)
	var b: int = sim.transport.travel_ms(shaft, 1, 11)
	var c: int = sim.transport.travel_ms(shaft, 1, -1)
	check("TRN-06", a == 4000 and b == 18500 and c == 4000, "1F->2F %dms, 1F->11F %dms" % [a, b])


func spawn_trace(sim, count: int, from_floor: int, landing_x: float, to_floor: int) -> Array:
	var ids: Array = []
	for i in count:
		var person: Dictionary = sim.agents.spawn("visitor")
		person["state"] = "Walking"
		person["floor"] = from_floor
		person["x"] = landing_x
		sim.agents.go(person, to_floor, 36.0, "hold")
		ids.append(int(person.id))
	return ids


func test_trn_02_07() -> void:
	var sim = tower(6)
	var ids := spawn_trace(sim, 24, 1, 31.0, 6)
	var shaft: Dictionary = sim.shafts.values()[0]
	var first_trip: Array = []
	var max_load := 0
	var duplicates := false
	for i in 1200:
		sim.step_second()
		max_load = maxi(max_load, shaft.passengers.size())
		if first_trip.is_empty() and str(shaft.state) == "Moving" and not shaft.passengers.is_empty():
			first_trip = shaft.passengers.duplicate()
		var seen := {}
		for person_id in shaft.passengers:
			if seen.has(person_id):
				duplicates = true
			seen[person_id] = true
	var arrived := 0
	for id in ids:
		if sim.persons.has(id) and str(sim.persons[id].state) == "Arrived" and int(sim.persons[id].floor) == 6:
			arrived += 1
	check("TRN-02", first_trip == ids.slice(0, 12) and max_load <= 12, "first trip %s" % str(first_trip))
	check("TRN-07", arrived == 24 and not duplicates and sim.persons.size() == 24 and sim.queues.is_empty(), "arrived=%d" % arrived)


func test_trn_04() -> void:
	var sim = tower(3)
	var office: Dictionary = ok(sim, "PlaceFacility", {"definitionId": "office", "x": 34, "floor": 2})
	finish_construction(sim)
	var shaft_id: int = sim.shafts.keys()[0]
	var result: Dictionary = sim.submit("SetStops", {"shaftId": shaft_id, "stops": [1, 3]})
	check("TRN-04", result.reasonCode == "WOULD_ISOLATE" and result.affectedIds.has(int(office.affectedIds[0])) and sim.shafts[shaft_id].stops == [1, 2, 3], str(result.affectedIds))


func trace_p95(elevators: Array) -> Dictionary:
	var sim = tower(6, elevators)
	sim.stats.waitSamples.clear()
	var ids := spawn_trace(sim, 24, 1, 31.0, 6)
	run_until(sim, func() -> bool:
		for id in ids:
			if str(sim.persons[id].state) != "Arrived":
				return false
		return true, 3600)
	var waits: Array = []
	for sample in sim.stats.waitSamples:
		waits.append(int(sample[4]))
	var arrived := 0
	for id in ids:
		if str(sim.persons[id].state) == "Arrived":
			arrived += 1
	return {"p95": sim.transport.p95_sec(waits), "arrived": arrived}


func test_trn_05() -> void:
	var one := trace_p95([30])
	var two := trace_p95([30, 34])
	check("TRN-05", one.arrived == 24 and two.arrived == 24 and float(two.p95) < float(one.p95), "P95 1EV=%.1fs 2EV=%.1fs" % [one.p95, two.p95])


func test_trn_10() -> void:
	var sim = tower(4)
	var shaft_id: int = sim.shafts.keys()[0]
	spawn_trace(sim, 3, 1, 31.0, 4)
	run_until(sim, func() -> bool: return not sim.shafts[shaft_id].passengers.is_empty() and str(sim.shafts[shaft_id].state) == "Moving", 120)
	var result: Dictionary = sim.submit("SetStops", {"shaftId": shaft_id, "stops": [1, 4]})
	var pending_before: Array = sim.shafts[shaft_id].pendingStops.duplicate()
	run_until(sim, func() -> bool: return sim.shafts[shaft_id].pendingStops.is_empty(), 600)
	check("TRN-10", result.success and result.get("pending", false) and pending_before == [1, 4] and sim.shafts[shaft_id].stops == [1, 4], str(sim.shafts[shaft_id].stops))


# ---------------------------------------------------------------- economy

func test_eco_03() -> void:
	var sim = new_sim()
	var cafe: Dictionary = sim.facilities[int(ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 24, "floor": 1}).affectedIds[0])]
	sim.building._complete_facility(cafe)
	cafe["completedAtMs"] = 0
	for i in 103:
		sim.economy.record_visit(cafe, 900)
	sim.time_ms = sim.DAY_MS - 1000
	sim.step_second()
	var report: Dictionary = sim.reports[-1]
	check("ECO-03", int(report.sales) == 92_700 and int(report.variableCost) == -32_445 and int(report.fixedCost) == -60_000 and int(report.operatingProfit) == 255, "sales=%d cost=%d fixed=%d profit=%d" % [report.sales, report.variableCost, report.fixedCost, report.operatingProfit])


func test_eco_04() -> void:
	var sim = new_sim()
	var cafe: Dictionary = sim.facilities[int(ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 24, "floor": 1}).affectedIds[0])]
	sim.time_ms = 12 * 3_600_000
	sim.building._complete_facility(cafe)
	sim.time_ms = sim.DAY_MS - 1000
	sim.step_second()
	check("ECO-04", int(sim.reports[-1].fixedCost) == -30_000, str(sim.reports[-1].fixedCost))


func test_eco_05() -> void:
	var sim = new_sim()
	sim.rank = 2  # retail unlocks at rank 2; the scenario no longer accepts an initialRank override
	var retail: Dictionary = sim.facilities[int(ok(sim, "PlaceFacility", {"definitionId": "retail", "x": 24, "floor": 1}).affectedIds[0])]
	finish_construction(sim)
	sim.economy.start_contract(retail)
	var cash: int = sim.cash
	for i in 10:
		sim.economy.record_visit(retail, 1500)
	check("ECO-05", sim.cash == cash and int(retail.referenceSales) == 15_000)


func test_agt_01() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildStairs", {"x": 26, "lowerFloor": 1})
	var office: Dictionary = sim.facilities[int(ok(sim, "PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2}).affectedIds[0])]
	ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 33, "floor": 1})
	finish_construction(sim)
	sim.economy.start_contract(office)
	var at_work_peak := 0
	var lunch_sales := false
	var all_out_evening := false
	while sim.minute_of_day() < 21 * 60 + 30 and sim.day_number() == 1:
		sim.step_second()
		var at_work := 0
		for person in sim.persons.values():
			if str(person.state) == "AtWork":
				at_work += 1
		at_work_peak = maxi(at_work_peak, at_work)
		if int(sim.day_report.sales) > 0:
			lunch_sales = true
	all_out_evening = true
	for person in sim.persons.values():
		if str(person.kind) == "worker" and str(person.state) != "Outside":
			all_out_evening = false
	check("AGT-01", at_work_peak == 24 and lunch_sales and all_out_evening, "peak=%d lunchSales=%s out=%s" % [at_work_peak, lunch_sales, all_out_evening])


func test_eco_01() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildFloor", {"floor": 3, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildElevator", {"x": 24, "minFloor": 1, "maxFloor": 3, "stops": [1, 2, 3]})
	ok(sim, "PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2})
	ok(sim, "PlaceFacility", {"definitionId": "apartment", "x": 30, "floor": 3})
	ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 33, "floor": 1})
	ok(sim, "PlaceFacility", {"definitionId": "convenience", "x": 27, "floor": 1})
	sim.advance_seconds(3 * 86_400)
	var ledger_total := 0
	var rent := 0
	for entry in sim.ledger:
		ledger_total += int(entry.amountYen)
		if str(entry.category) == "rent":
			rent += int(entry.amountYen)
	var rent_reported := 0
	for report in sim.reports:
		rent_reported += int(report.rent)
	check("ECO-01", sim.cash == sim.initial_cash + ledger_total and sim.validate_invariants().is_empty() and sim.reports.size() == 3 and rent == rent_reported, "contracts=%d people=%d rent=%d" % [sim.contracts.size(), sim.persons.size(), rent])


# ---------------------------------------------------------------- save / determinism

func round_trip(sim):
	var text := JSON.stringify(sim.to_dict(), "", true, true)
	var copy = _track_simulation(Simulation.new())
	var error: String = copy.load_dict(JSON.parse_string(text), runtime_definitions)
	return copy if error.is_empty() else error


func test_sav_01() -> void:
	var sim = tower(6)
	spawn_trace(sim, 20, 1, 31.0, 6)
	spawn_trace(sim, 4, 3, 31.0, 1)
	var shaft: Dictionary = sim.shafts.values()[0]
	run_until(sim, func() -> bool: return str(shaft.state) == "Moving" and not shaft.passengers.is_empty() and not sim.queues.is_empty(), 300)
	var copy = round_trip(sim)
	if copy is String:
		check("SAV-01", false, copy)
		return
	var same_now: bool = copy.state_hash() == sim.state_hash()
	var route_ok: bool = copy.transport.find_route(1, 31.0, 6, 36.0).ok
	sim.advance_seconds(900)
	copy.advance_seconds(900)
	check("SAV-01", same_now and route_ok and copy.state_hash() == sim.state_hash(), "hash@save=%s hash@+900s=%s" % [same_now, copy.state_hash() == sim.state_hash()])
	check("TRN-09", same_now and copy.shafts.values()[0].passengers == sim.shafts.values()[0].passengers)


func test_sav_02() -> void:
	var sim = tower(3)
	spawn_trace(sim, 1, 1, 31.0, 3)
	if not run_until(sim, func() -> bool: return not sim.queues.is_empty(), 120):
		check("SAV-02 queue fixture", false, "visitor did not reach the elevator queue")
		return
	var doc: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict(), "", true, true))
	var future := doc.duplicate(true)
	future["schemaVersion"] = 99
	var broken := doc.duplicate(true)
	broken.erase("persons")
	var cheat := doc.duplicate(true)
	cheat["cashYen"] = int(cheat.cashYen) + 1
	var queue_ref := doc.duplicate(true)
	var queue_key: String = str(queue_ref.queues.keys()[0])
	var queued_id: int = int(queue_ref.queues[queue_key][0])
	for person in queue_ref.persons:
		if int(person.id) == queued_id:
			person["queueKey"] = "999:1:1"
			break
	var hash_before: String = sim.state_hash()
	var results: Array = []
	for candidate_doc in [future, broken, cheat, queue_ref]:
		var candidate = _track_simulation(Simulation.new())
		results.append(candidate.load_dict(candidate_doc, runtime_definitions))
	check("SAV-02", results[0] == "SAVE_SCHEMA_UNSUPPORTED" and str(results[1]).begins_with("SAVE_FIELD_MISSING") and results[2] == "INVARIANT_CASH_LEDGER" and results[3] == "INVARIANT_QUEUE_PERSON_REF" and sim.state_hash() == hash_before, str(results))
	check("SAV-03", sim.state_hash() == hash_before)


func test_game_simulation_dispose() -> void:
	var game = GameScript.new()
	var first_error: String = game.new_game()
	var previous = game.sim
	var second_error: String = game.new_game()
	var replaced_and_disposed: bool = first_error.is_empty() and second_error.is_empty() and game.sim != previous and previous.building == null and previous.transport == null
	check("GAME-SIM-DISPOSE", replaced_and_disposed)
	if game.sim != null:
		game.sim.dispose()
		game.sim = null
	game.free()


func scripted_world(chunk: int):
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	ok(sim, "BuildElevator", {"x": 24, "minFloor": 1, "maxFloor": 2, "stops": [1, 2]})
	var office: int = ok(sim, "PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2}).affectedIds[0]
	ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 33, "floor": 1})
	sim.advance_seconds(7200)
	sim.economy.start_contract(sim.facilities[office])
	var remaining := 86_400
	while remaining > 0:
		var n := mini(chunk, remaining)
		sim.advance_seconds(n)
		remaining -= n
	return sim


func test_det_01() -> void:
	var a = scripted_world(1)
	var b = scripted_world(480)
	check("DET-01", a.state_hash() == b.state_hash() and a.persons.size() > 0, "persons=%d" % a.persons.size())


func test_utl_02() -> void:
	# Spec: life-safety/transport/utility load has top priority, so the water plant is only
	# under-supplied when that priority tier alone exceeds supply. 9 EVs (90 kW) + water (5 kW)
	# against the 50 kW base grid -> water plant power rate ~0.53, and water capacity follows it
	# (power -> water, no circular solve).
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 1, "xStart": 4, "xEnd": 23})
	ok(sim, "BuildFloor", {"floor": 2, "xStart": 4, "xEnd": 39})
	ok(sim, "PlaceFacility", {"definitionId": "water", "x": 4, "floor": 1})
	for i in range(9):
		ok(sim, "BuildElevator", {"x": 8 + i * 3, "minFloor": 1, "maxFloor": 2, "stops": [1, 2]})
	finish_construction(sim)
	sim.economy.evaluate_utilities()
	var u: Dictionary = sim.utility
	var water_id := -1
	for facility in sim.facilities.values():
		if str(facility.definitionId) == "water":
			water_id = int(facility.id)
	var plant_rate := float(u.powerRates.get(water_id, 1.0))
	var expected_water := 20.0 + 100.0 * plant_rate
	check("UTL-02", plant_rate < 0.6 and plant_rate > 0.45 and absf(float(u.waterSupply) - expected_water) < 0.001, "plantPowerRate=%.3f water=%.1f" % [plant_rate, u.waterSupply])


func test_perf_01() -> void:
	# The default freeplay scenario already allows B3..25F. floorLimits is a
	# scenario field, not an allowed runtime override.
	var sim = new_sim({"sandbox": true})
	ok(sim, "BuildFloor", {"floor": 1, "xStart": 0, "xEnd": 23})
	ok(sim, "BuildFloor", {"floor": 1, "xStart": 40, "xEnd": 63})
	for f in range(2, 26):
		ok(sim, "BuildFloor", {"floor": f, "xStart": 0, "xEnd": 63})
	for x in [10, 30, 50]:
		var stops: Array = []
		for f in range(1, 26):
			stops.append(f)
		ok(sim, "BuildElevator", {"x": x, "minFloor": 1, "maxFloor": 25, "stops": stops})
	var offices: Array = []
	for f in range(2, 26):
		for x in [2, 13, 22, 33, 42, 53]:
			if offices.size() < 42:
				offices.append(ok(sim, "PlaceFacility", {"definitionId": "office", "x": x, "floor": f}).affectedIds[0])
	finish_construction(sim)
	# Start the 25F/1,000-person load at a repeatable morning boundary instead
	# of simulating the preceding 25.5 idle hours on every benchmark run.
	sim.time_ms = sim.DAY_MS + 450 * 60_000
	sim.transport.refresh_cost_estimates()
	var access_costs_match := true
	for facility in sim.facilities.values():
		if str(facility.state) in ["Constructing", "BlockedAccess"]:
			continue
		var route: Dictionary = sim.transport.find_route(
			int(sim.entrance.floor), float(sim.entrance.x),
			sim.building.facility_entrance_floor(facility), sim.building.facility_entrance_x(facility))
		var expected_cost := float(route.cost) if route.ok else -1.0
		if not is_equal_approx(float(facility.accessSec), expected_cost):
			access_costs_match = false
			break
	check("TRN-ACCESS-BATCH", access_costs_match)
	for id in offices:
		sim.economy.start_contract(sim.facilities[id])
	var started := Time.get_ticks_usec()
	sim.advance_seconds(2 * 3600)
	var usec := float(Time.get_ticks_usec() - started) / 7200.0
	var inside: int = sim.people_in_building()
	var static_memory_mib := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var info: Dictionary = sim.transport.shaft_stats(sim.shafts.keys()[0])
	var valid_world: bool = sim.persons.size() >= 1000 and inside >= 1000 and sim.validate_invariants().is_empty()
	check("PERF-01-STATE", valid_world, "people=%d inside=%d" % [sim.persons.size(), inside])
	check("PERF-01-8X", usec <= 2083.0, "avg step=%.0fus (8x target <=2083us); EV1 p95=%.0fs; static memory=%.1fMiB; FPS=headless" % [usec, info.p95Sec, static_memory_mib])


## ARR-01 (2026-11-28 owner-approved draft): parking / subway gate placement rules, alternative arrival
## points, parking fee on exit, and determinism (same seed and commands -> same state hash).
func _arrival_world() -> Array:
	var game = GameScript.new()
	game.new_game({"sandbox": true, "seed": 77})
	game.skip_tutorial()
	for x in range(0, 47):
		game.submit_command("BuildFloor", {"floor": 1, "xStart": x, "xEnd": x})
	for f in range(2, 6):
		game.submit_command("BuildFloor", {"floor": f, "xStart": 10, "xEnd": 46})
	game.submit_command("BuildFloor", {"floor": -1, "xStart": 0, "xEnd": 46})
	var rules := [
		str(game.submit_command("PlaceFacility", {"definitionId": "parking", "x": 30, "floor": 2}).reasonCode),
		str(game.submit_command("PlaceFacility", {"definitionId": "subway_gate", "x": 14, "floor": -1}).reasonCode),
	]
	var gate: Dictionary = game.submit_command("PlaceFacility", {"definitionId": "subway_gate", "x": 0, "floor": -1})
	var parking: Dictionary = game.submit_command("PlaceFacility", {"definitionId": "parking", "x": 13, "floor": -1})
	game.submit_command("BuildElevator", {"x": 40, "minFloor": -1, "maxFloor": 5, "stops": [-1, 1, 2, 3, 4, 5]})
	game.submit_command("BuildStairs", {"x": 26, "lowerFloor": -1})
	game.submit_command("PlaceFacility", {"definitionId": "lobby", "x": 10, "floor": 1})
	for spec in [["cafe", 16, 1], ["convenience", 22, 1], ["restaurant", 10, 2], ["retail", 18, 2], ["office", 10, 3], ["office", 18, 3], ["apartment", 10, 4], ["apartment", 16, 4], ["power", 10, 5], ["water", 16, 5]]:
		game.submit_command("PlaceFacility", {"definitionId": spec[0], "x": spec[1], "floor": spec[2]})
	return [game, rules, gate, parking]


func test_arr_01_parking_subway() -> void:
	var world := _arrival_world()
	var game = world[0]
	var sim = game.sim
	check("ARR-01-RULES", world[1] == ["UNDERGROUND_ONLY", "LOT_EDGE_ONLY"] and bool(world[2].success) and bool(world[3].success), str(world[1]))
	var parking_id := int(world[3].affectedIds[0])
	var via := {}
	var over_capacity := false
	for i in 2 * 86400:
		sim.step_second()
		if i % 600 == 0:
			for person in sim.persons.values():
				if person.has("arrivalVia"):
					via[str(person.arrivalVia)] = true
			over_capacity = over_capacity or int(sim.facilities[parking_id].get("parked", 0)) > 20
	var fees := 0
	for entry in sim.ledger:
		if int(entry.facilityId) == parking_id and str(entry.category) == "sales":
			fees += int(entry.amountYen)
	check("ARR-01-ARRIVALS", via.has("subway") and via.has("parking") and not over_capacity, "via=%s" % str(via.keys()))
	check("ARR-01-PARKING-FEE", fees > 0 and fees % 1200 == 0, "fees=%d" % fees)
	var first_hash: String = sim.state_hash()
	sim.dispose()
	game.free()
	var replay := _arrival_world()
	for i in 2 * 86400:
		replay[0].sim.step_second()
	check("ARR-01-DETERMINISM", replay[0].sim.state_hash() == first_hash, "replay hash matches")
	replay[0].sim.dispose()
	replay[0].free()


# ---------------------------------------------------------------- VC-15 expansion candidates

const EXPANSION_CANDIDATES := "res://data/spec/expansion_runtime_candidates_v15.json"


func _candidate_sim(candidates: Array, sandbox: bool):
	var defs: Dictionary = runtime_definitions.duplicate(true)
	defs.facilities.append_array(candidates.duplicate(true))
	var scenario: Dictionary = Simulation.load_json("res://data/scenarios/freeplay_normal.json")
	scenario["sandbox"] = sandbox
	scenario["initialCashYen"] = 9_000_000_000
	var sim = _track_simulation(Simulation.new())
	var error: String = sim.setup(scenario, defs)
	return sim if error.is_empty() else error


## Shelf packing of the candidates from x=3 (elevator at x=0): returns [{id, x, floor}], tallest first.
func _fill_floor(sim, floor_number: int) -> void:
	for cell in int(sim.width):
		if not sim.has_floor(floor_number, cell):
			ok(sim, "BuildFloor", {"floor": floor_number, "xStart": cell, "xEnd": cell})


func _candidate_layout(candidates: Array, width: int) -> Array:
	var sorted := candidates.duplicate()
	sorted.sort_custom(func(a, b): return [int(b.heightFloors), int(b.widthCells), str(a.id)] < [int(a.heightFloors), int(a.widthCells), str(b.id)] if int(a.heightFloors) != int(b.heightFloors) or int(a.widthCells) != int(b.widthCells) else str(a.id) < str(b.id))
	var layout: Array = []
	var floor_number := 1
	var x := 3
	var shelf_height := 0
	for definition in sorted:
		var w := int(definition.widthCells)
		if x + w > width:
			floor_number += shelf_height
			x = 3
			shelf_height = 0
		layout.append({"id": str(definition.id), "x": x, "floor": floor_number})
		x += w
		shelf_height = maxi(shelf_height, int(definition.heightFloors))
	return layout


func test_vc15_expansion_candidates() -> void:
	var loaded: Dictionary = Simulation.load_definition_candidates(EXPANSION_CANDIDATES)
	if not str(loaded.get("error", "")).is_empty():
		check("VC15-LOAD", false, str(loaded.error))
		return
	var stages: Dictionary = loaded.stages
	var counts := {}
	for fid in stages:
		counts[str(stages[fid].stage)] = int(counts.get(str(stages[fid].stage), 0)) + 1
	var runtime_ids := {}
	for definition in runtime_definitions.facilities:
		runtime_ids[str(definition.id)] = true
	var runtime_ok := true
	for fid in stages:
		if str(stages[fid].stage) == "runtime" and not runtime_ids.has(str(fid)):
			runtime_ok = false
	var candidates: Array = []
	var blocked: Array = []
	for definition in loaded.facilities:
		var stage := str(stages.get(str(definition.id), {}).get("stage", ""))
		if stage == "candidate":
			candidates.append(definition)
		elif stage == "blocked":
			blocked.append(definition)
		else:
			runtime_ok = false
	check("VC15-LOAD", stages.size() == 70 and runtime_ok and candidates.size() + blocked.size() == loaded.facilities.size(), "stages=%s candidates=%d blocked=%d" % [str(counts), candidates.size(), blocked.size()])

	# Unlock: each candidate is RANK_LOCKED below its unlockRank and placeable at it (preview only).
	var ranked = _candidate_sim(candidates + blocked, false)
	if ranked is String:
		check("VC15-UNLOCK", false, ranked)
		return
	for f in [1, 2, 3]:
		_fill_floor(ranked, f)
	var unlock_failures: Array = []
	for definition in candidates:
		var payload := {"definitionId": str(definition.id), "x": 0, "floor": 1}
		ranked.rank = int(definition.unlockRank) - 1
		var locked: Dictionary = ranked.preview("PlaceFacility", payload)
		ranked.rank = int(definition.unlockRank)
		var open: Dictionary = ranked.preview("PlaceFacility", payload)
		if bool(locked.ok) or str(locked.reason) != "RANK_LOCKED" or not bool(open.ok) or int(open.cost) != int(definition.buildCostYen):
			unlock_failures.append("%s:%s/%s" % [definition.id, locked.reason, open.reason])
	check("VC15-UNLOCK", not candidates.is_empty() and unlock_failures.is_empty(), "%d candidates, failures=%s" % [candidates.size(), str(unlock_failures)])

	# Place / construct / operate / remove every candidate in one sandbox tower.
	var sim = _candidate_sim(candidates, true)
	if sim is String:
		check("VC15-PLACE", false, sim)
		return
	var layout := _candidate_layout(candidates, int(sim.width))
	var by_id := {}
	for definition in candidates:
		by_id[str(definition.id)] = definition
	var top := 1
	for item in layout:
		top = maxi(top, int(item.floor) + int(by_id[item.id].heightFloors) - 1)
	for f in [1, -1, -2] + range(2, top + 1):
		_fill_floor(sim, f)
	var stops: Array = [-2, -1] + range(1, top + 1)
	ok(sim, "BuildElevator", {"x": 0, "minFloor": -2, "maxFloor": top, "stops": stops})
	# Utilities for the candidates' demand (~2400 kW, ~510 water/day): power plants on B1, water plants on B2.
	var power_kw := 0.0
	var water_units := 0.0
	for definition in candidates:
		power_kw += float(definition.powerKw)
		water_units += float(definition.waterUnitsPerDay)
	for i in ceili((power_kw + 200.0) / 200.0):
		ok(sim, "PlaceFacility", {"definitionId": "power", "x": 3 + 4 * i, "floor": -1})
	for i in ceili((water_units + 50.0) / 100.0):
		ok(sim, "PlaceFacility", {"definitionId": "water", "x": 3 + 3 * i, "floor": -2})
	var placed := {}
	var place_failures: Array = []
	var max_build_ms := 0
	for item in layout:
		var result: Dictionary = sim.submit("PlaceFacility", {"definitionId": item.id, "x": item.x, "floor": item.floor})
		if bool(result.success) and int(result.costYen) == int(by_id[item.id].buildCostYen):
			placed[int(result.affectedIds[0])] = item.id
			max_build_ms = maxi(max_build_ms, int(by_id[item.id].buildDurationMs))
		else:
			place_failures.append("%s@%dF:%s" % [item.id, item.floor, result.reasonCode])
	check("VC15-PLACE", place_failures.is_empty() and placed.size() == candidates.size(), "%d placed on %d floors, failures=%s" % [placed.size(), top, str(place_failures)])
	var constructing_at_start := 0
	for id in placed:
		if str(sim.facilities[id].state) == "Constructing":
			constructing_at_start += 1
	run_until(sim, func():
		for id in placed:
			if str(sim.facilities[id].state) == "Constructing":
				return false
		return true, max_build_ms / 1000 + 5)
	var wrong_state: Array = []
	for id in placed:
		var definition: Dictionary = by_id[placed[id]]
		var expected: Array = ["Vacant", "Operating"] if str(definition.lifecycleKind) == "rental" else ["Operating"]
		if str(sim.facilities[id].state) not in expected:
			wrong_state.append("%s:%s" % [placed[id], sim.facilities[id].state])
	check("VC15-OPERATE", not placed.is_empty() and constructing_at_start == placed.size() and wrong_state.is_empty() and sim.validate_invariants().is_empty(), "built after %d min, wrong=%s invariants=%s" % [max_build_ms / 60000, str(wrong_state), sim.validate_invariants()])
	for id in placed.keys():
		sim.submit("RemoveFacility", {"facilityId": int(id), "confirmTermination": true})
	run_until(sim, func():
		for id in placed:
			if sim.facilities.has(id):
				return false
		return true, 3600)
	var left: Array = []
	for id in placed:
		if sim.facilities.has(id):
			left.append(placed[id])
	check("VC15-REMOVE", not placed.is_empty() and left.is_empty() and sim.validate_invariants().is_empty(), "left=%s invariants=%s" % [str(left), sim.validate_invariants()])
	# Blocked candidates still validate and load, but stay out of the operation test until their rule exists.
	check("VC15-BLOCKED", blocked.size() == 2 and str(stages.observatory.stage) == "blocked" and str(stages.pedestrian_deck.stage) == "blocked", str(blocked.map(func(d): return d.id)))


# ---------------------------------------------------------------- VC-16 hotel operation

## Sandbox hotel: 1F lobbies / cleaners / utilities, rooms on 2F-3F, one lift at x=0. `rooms` = [[def, floor, x]].
## Returns {sim, rooms: [ids], lobbies: [ids]} once everything is built, or {error}.
func _hotel_world(lobby_xs: Array, cleaners: Array, rooms: Array, extra_defs: Array = [], auto: bool = false) -> Dictionary:
	var sim = _candidate_sim(extra_defs, true)
	if sim is String:
		return {"error": sim}
	sim.hotel_system.auto_booking = auto
	for f in [1, 2, 3]:
		_fill_floor(sim, f)
	ok(sim, "BuildElevator", {"x": 0, "minFloor": 1, "maxFloor": 3, "stops": [1, 2, 3]})
	ok(sim, "PlaceFacility", {"definitionId": "power", "x": 56, "floor": 1})
	ok(sim, "PlaceFacility", {"definitionId": "water", "x": 60, "floor": 1})
	ok(sim, "PlaceFacility", {"definitionId": "power", "x": 56, "floor": 3})
	ok(sim, "PlaceFacility", {"definitionId": "water", "x": 60, "floor": 3})
	var lobbies: Array = []
	for x in lobby_xs:
		lobbies.append(int(ok(sim, "PlaceFacility", {"definitionId": "hotel_lobby", "x": int(x), "floor": 1}).affectedIds[0]))
	for cleaner in cleaners:
		ok(sim, "PlaceFacility", {"definitionId": str(cleaner[0]), "x": int(cleaner[1]), "floor": 1})
	var room_ids: Array = []
	for room in rooms:
		room_ids.append(int(ok(sim, "PlaceFacility", {"definitionId": str(room[0]), "x": int(room[2]), "floor": int(room[1])}).affectedIds[0]))
	var built := run_until(sim, func():
		for facility in sim.facilities.values():
			if str(facility.state) == "Constructing":
				return false
		return true, 8 * 3600)
	if not built:
		return {"error": "hotel world did not finish construction"}
	return {"sim": sim, "rooms": room_ids, "lobbies": lobbies}


func _run_to(sim, at_ms: int) -> void:
	while int(sim.time_ms) < at_ms:
		sim.step_second()


func _room_sales(sim, room_id: int) -> int:
	var total := 0
	for entry in sim.ledger:
		if int(entry.facilityId) == room_id and str(entry.category) == "sales":
			total += int(entry.amountYen)
	return total


func _ledger_sum(sim, category: String) -> int:
	var total := 0
	for entry in sim.ledger:
		if str(entry.category) == category:
			total += int(entry.amountYen)
	return total


func test_hot_01_overlap() -> void:
	var world := _hotel_world([10], [["cleaning", 20]], [["hotel_room", 2, 10]])
	if world.has("error"):
		check("HOT-01", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var room: int = world.rooms[0]
	var d: int = sim.day_number() + 1
	var first: Dictionary = hotel.create_booking(room, d, 2, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 2) + 9 * 3_600_000)
	var overlap: Dictionary = hotel.create_booking(room, d + 1, 1, hotel.day_start_ms(d + 1) + 16 * 3_600_000, hotel.day_start_ms(d + 2) + 9 * 3_600_000)
	var before: Dictionary = hotel.create_booking(room, d - 1, 2, hotel.day_start_ms(d - 1) + 16 * 3_600_000, hotel.day_start_ms(d + 1) + 9 * 3_600_000)
	var after: Dictionary = hotel.create_booking(room, d + 2, 1, hotel.day_start_ms(d + 2) + 16 * 3_600_000, hotel.day_start_ms(d + 3) + 9 * 3_600_000)
	check("HOT-01", not first.is_empty() and overlap.is_empty() and before.is_empty() and not after.is_empty() and hotel.validate().is_empty(), "back-to-back allowed, overlapping nights refused")


## Room checks out on day d+1 at 09:00, the next party arrives 15:00. Without a cleaner the room stays Dirty: the
## party waits in the lobby and is cancelled after 60 min with 20 % compensation. With a cleaner it checks in.
func _turnover(with_cleaner: bool) -> Dictionary:
	var world := _hotel_world([10], [["cleaning", 20]] if with_cleaner else [], [["hotel_room", 2, 10]])
	if world.has("error"):
		return world
	var sim = world.sim
	var hotel = sim.hotel_system
	var room: int = world.rooms[0]
	var d: int = sim.day_number() + 1
	var first: Dictionary = hotel.create_booking(room, d, 1, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 1) + 9 * 3_600_000)
	var second: Dictionary = hotel.create_booking(room, d + 1, 1, hotel.day_start_ms(d + 1) + 15 * 3_600_000, hotel.day_start_ms(d + 2) + 9 * 3_600_000)
	_run_to(sim, hotel.day_start_ms(d + 1) + 18 * 3_600_000)
	return {"sim": sim, "first": hotel._booking(int(first.id)), "second": hotel._booking(int(second.id)), "room": room}


func test_hot_02_cleaning_shortage() -> void:
	var short := _turnover(false)
	var staffed := _turnover(true)
	if short.has("error") or staffed.has("error"):
		check("HOT-02", false, str(short.get("error", staffed.get("error", ""))))
		return
	var compensation: int = _ledger_sum(short.sim, "hotel_compensation")
	var dirty := str(short.sim.facilities[short.room].get("roomState", "Ready")) == "Dirty"
	check("HOT-02", str(short.first.status) == "CheckedOut" and str(short.second.status) == "Cancelled" and str(short.second.get("cancelReason", "")) == "room_not_ready" and compensation == -10000 and dirty and str(staffed.second.status) == "CheckedIn" and _ledger_sum(staffed.sim, "hotel_compensation") == 0, "no cleaner: %s %s comp=%d dirty=%s / cleaner: %s" % [short.second.status, short.second.get("cancelReason", ""), compensation, dirty, staffed.second.status])


func test_hot_03_three_nights() -> void:
	var world := _hotel_world([10], [["cleaning", 20]], [["hotel_twin", 2, 10]])
	if world.has("error"):
		check("HOT-03", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var room: int = world.rooms[0]
	var d: int = sim.day_number() + 1
	var booking: Dictionary = hotel.create_booking(room, d, 3, hotel.day_start_ms(d) + 17 * 3_600_000, hotel.day_start_ms(d + 3) + 8 * 3_600_000)
	var nightly: Array = []
	for k in range(1, 4):
		_run_to(sim, hotel.day_start_ms(d + k) + 60_000)
		nightly.append(_room_sales(sim, room))
	_run_to(sim, hotel.day_start_ms(d + 4) + 3_600_000)
	var stored: Dictionary = hotel._booking(int(booking.id))
	check("HOT-03", nightly == [65000, 130000, 195000] and _room_sales(sim, room) == 195000 and str(stored.status) == "CheckedOut" and (stored.paidNights as Array).size() == 3 and sim.validate_invariants().is_empty(), "sales after each midnight %s, total %d, status %s" % [str(nightly), _room_sales(sim, room), stored.status])


func test_hot_04_exit_protection() -> void:
	var world := _hotel_world([10], [["cleaning", 20]], [["hotel_room", 2, 10], ["hotel_room", 2, 14]])
	if world.has("error"):
		check("HOT-04", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var d: int = sim.day_number() + 1
	var booking: Dictionary = hotel.create_booking(world.rooms[0], d, 2, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 2) + 9 * 3_600_000)
	_run_to(sim, hotel.day_start_ms(d) + 23 * 3_600_000)
	var checked_in := str(hotel._booking(int(booking.id)).status) == "CheckedIn"
	var closed: Dictionary = sim.submit("CloseFacility", {"facilityId": int(world.lobbies[0])})
	var before: int = hotel.bookings_sorted().size()
	hotel.auto_booking = true
	_run_to(sim, hotel.day_start_ms(d + 2) + 12 * 3_600_000)
	var stored: Dictionary = hotel._booking(int(booking.id))
	var guests_left := 0
	for person in sim.persons.values():
		if int(person.get("bookingId", 0)) == int(booking.id):
			guests_left += 1
	check("HOT-04", checked_in and bool(closed.success) and str(stored.status) == "CheckedOut" and guests_left == 0 and _room_sales(sim, world.rooms[0]) == 100000 and hotel.bookings_sorted().size() == before and sim.validate_invariants().is_empty(), "lobby closed mid-stay: status=%s guests=%d sales=%d new bookings=%d" % [stored.status, guests_left, _room_sales(sim, world.rooms[0]), hotel.bookings_sorted().size() - before])


func test_hot_05_save_restore() -> void:
	var world := _hotel_world([10], [["cleaning", 20]], [["hotel_room", 2, 10], ["hotel_suite", 2, 14], ["hotel_twin", 3, 10]])
	if world.has("error"):
		check("HOT-05", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var d: int = sim.day_number() + 1
	hotel.create_booking(world.rooms[0], d, 1, hotel.day_start_ms(d) + 15 * 3_600_000, hotel.day_start_ms(d + 1) + 8 * 3_600_000)
	hotel.create_booking(world.rooms[1], d, 1, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 1) + 8 * 3_600_000 + 600_000)
	hotel.create_booking(world.rooms[2], d, 2, hotel.day_start_ms(d) + 17 * 3_600_000, hotel.day_start_ms(d + 2) + 9 * 3_600_000)
	var mid := run_until(sim, func(): return not sim.hotel.get("jobs", {}).is_empty() and not sim.hotel.get("dirty", []).is_empty(), 3 * 86400)
	var stay_active := false
	for booking in hotel.bookings_sorted():
		stay_active = stay_active or str(booking.status) == "CheckedIn"
	var doc: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict(), "", true, true))
	var defs: Dictionary = runtime_definitions.duplicate(true)
	var copy = _track_simulation(Simulation.new())
	var load_error: String = copy.load_dict(doc, defs)
	copy.hotel_system.auto_booking = false
	var same_at_save: bool = load_error.is_empty() and copy.state_hash() == sim.state_hash()
	for i in 6 * 3600:
		sim.step_second()
		copy.step_second()
	check("HOT-05", mid and stay_active and same_at_save and copy.state_hash() == sim.state_hash() and copy.validate_invariants().is_empty(), "saved mid-clean with a stay in progress=%s, load=%s hash@save=%s hash@+6h=%s" % [stay_active, load_error, same_at_save, copy.state_hash() == sim.state_hash()])


func test_hot_06_lobby_capacity() -> void:
	var rooms: Array = []
	for i in 10:
		rooms.append(["hotel_room", 2 + i / 5, 3 + 3 * (i % 5)])
	var world := _hotel_world([30], [["cleaning", 20]], rooms)
	if world.has("error"):
		check("HOT-06", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var d: int = sim.day_number() + 1
	var ids: Array = []
	for room in world.rooms:
		ids.append(int(hotel.create_booking(room, d, 1, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 1) + 9 * 3_600_000).id))
	var max_serving := 0
	var max_queue := 0
	_run_to(sim, hotel.day_start_ms(d) + 16 * 3_600_000)
	for i in 3600:
		sim.step_second()
		for key in sim.hotel.get("serving", {}):
			max_serving = maxi(max_serving, sim.hotel.serving[key].size())
		for key in sim.hotel.get("queues", {}):
			max_queue = maxi(max_queue, sim.hotel.queues[key].size())
	var checked_in := 0
	for booking_id in ids:
		if str(hotel._booking(booking_id).status) == "CheckedIn":
			checked_in += 1
	var max_wait := int(hotel._kpi_day(d).maxCheckinWaitMs)
	check("HOT-06", max_serving == 4 and max_queue >= 1 and checked_in == 10 and max_wait >= 90_000, "max at desk=%d max queued=%d checked in=%d longest wait=%ds" % [max_serving, max_queue, checked_in, max_wait / 1000])


## Two lobbies (two front desks) share one MVP cleaning room: 1 room at a time, each room once. A hotel_laundry
## (VC-15 candidate definition, loaded only here) cleans 4 at a time.
func _shared_cleaning(cleaner: String, extra: Array) -> Dictionary:
	var rooms: Array = []
	for i in 6:
		rooms.append(["hotel_room", 2, 3 + 3 * i])
	var world := _hotel_world([10, 30], [[cleaner, 20]], rooms, extra)
	if world.has("error"):
		return world
	var sim = world.sim
	var hotel = sim.hotel_system
	var d: int = sim.day_number() + 1
	for room in world.rooms:
		hotel.create_booking(room, d, 1, hotel.day_start_ms(d) + 16 * 3_600_000, hotel.day_start_ms(d + 1) + 8 * 3_600_000)
	_run_to(sim, hotel.day_start_ms(d + 1) + 8 * 3_600_000)
	var max_jobs := 0
	var starts := {}
	for i in 6 * 3600:
		sim.step_second()
		var jobs: Dictionary = sim.hotel.get("jobs", {})
		max_jobs = maxi(max_jobs, jobs.size())
		for key in jobs:
			starts["%s@%d" % [key, int(jobs[key].startMs)]] = true
	var ready := 0
	for room in world.rooms:
		if str(sim.facilities[room].get("roomState", "Ready")) == "Ready":
			ready += 1
	return {"maxJobs": max_jobs, "jobs": starts.size(), "ready": ready, "lobbies": world.lobbies.size(), "valid": sim.validate_invariants()}


func test_hot_07_shared_cleaning() -> void:
	var mvp := _shared_cleaning("cleaning", [])
	var laundry_defs: Array = []
	var loaded: Dictionary = Simulation.load_definition_candidates(EXPANSION_CANDIDATES)
	for definition in loaded.get("facilities", []):
		if str(definition.id) == "hotel_laundry":
			laundry_defs.append(definition)
	var laundry := _shared_cleaning("hotel_laundry", laundry_defs)
	if mvp.has("error") or laundry.has("error"):
		check("HOT-07", false, str(mvp.get("error", laundry.get("error", ""))))
		return
	check("HOT-07", mvp.maxJobs == 1 and mvp.jobs == 6 and mvp.ready == 6 and mvp.lobbies == 2 and str(mvp.valid).is_empty() and laundry.maxJobs == 4 and laundry.jobs == 6 and laundry.ready == 6, "cleaning room: max %d at once, %d jobs, %d ready / laundry: max %d, %d jobs, %d ready" % [mvp.maxJobs, mvp.jobs, mvp.ready, laundry.maxJobs, laundry.jobs, laundry.ready])


func test_hot_7day_operation() -> void:
	var rooms: Array = []
	for i in 8:
		rooms.append(["hotel_room" if i < 5 else "hotel_twin", 2, 3 + 4 * i])
	for i in 3:
		rooms.append(["hotel_suite", 3, 3 + 9 * i])
	var world := _hotel_world([10], [["cleaning", 20], ["cleaning", 24]], rooms, [], true)
	if world.has("error"):
		check("HOT-7DAY", false, str(world.error))
		return
	var sim = world.sim
	var hotel = sim.hotel_system
	var start_day: int = sim.day_number()
	var invariant_error := ""
	for day in 7:
		_run_to(sim, hotel.day_start_ms(start_day + day + 1) + 60_000)
		if invariant_error.is_empty():
			invariant_error = sim.validate_invariants()
	var paid_nights := 0
	var expected_sales := 0
	var statuses := {}
	for booking in hotel.bookings_sorted():
		statuses[str(booking.status)] = int(statuses.get(str(booking.status), 0)) + 1
		paid_nights += (booking.paidNights as Array).size()
		expected_sales += (booking.paidNights as Array).size() * int(booking.ratePerNight)
	var room_sales := 0
	for room in world.rooms:
		room_sales += _room_sales(sim, room)
	var kpi: Dictionary = hotel.kpis(start_day + 5)
	check("HOT-7DAY", invariant_error.is_empty() and int(statuses.get("CheckedOut", 0)) > 0 and paid_nights > 0 and room_sales == expected_sales and kpi.adr != null and kpi.occupancy != null and float(kpi.occupancy) <= 1.0, "bookings %s, paid nights %d, room sales %d/%d, day %d ADR %s occ %s RevPAR %s inv=%s" % [str(statuses), paid_nights, room_sales, expected_sales, start_day + 5, str(kpi.adr), str(kpi.occupancy), str(kpi.revpar), invariant_error])
