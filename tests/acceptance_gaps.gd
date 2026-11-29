extends SceneTree
## Acceptance tests for spec IDs not covered by run_tests.gd (IMPLEMENTATION_CONTRACT §4 / ROADMAP).
## Run: Godot --headless --path . -s res://tests/acceptance_gaps.gd [-- test_name ...]
## ART-02 lives in tests/test_asset_validator.py (it exercises the Python validator).

const Simulation = preload("res://src/simulation/simulation.gd")

var passed: Array = []
var failed: Array = []
var simulations_to_dispose: Array = []


func _init() -> void:
	var tests := ["trn_03", "trn_08", "agt_02_replan", "agt_02_stranded", "ui_04", "eco_02", "utl_01", "stress_recovery", "perf_02", "play_01_rank2"]
	var only := OS.get_cmdline_user_args()
	for test_name in tests:
		if not only.is_empty() and not only.has(test_name):
			continue
		var started := Time.get_ticks_msec()
		call("test_" + test_name)
		for simulation in simulations_to_dispose:
			simulation.dispose()
		simulations_to_dispose.clear()
		print("  (%s %d ms)" % [test_name, Time.get_ticks_msec() - started])
	print("")
	print("PASSED %d / FAILED %d" % [passed.size(), failed.size()])
	for entry in failed:
		print("  FAIL ", entry)
	quit(0 if failed.is_empty() else 1)


# ---------------------------------------------------------------- helpers

func check(id: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed.append(id)
		print("PASS %s %s" % [id, detail])
	else:
		failed.append("%s %s" % [id, detail])
		print("FAIL %s %s" % [id, detail])


func new_sim():
	var sim = Simulation.new()
	simulations_to_dispose.append(sim)
	var error: String = sim.setup_from_files("res://data/scenarios/freeplay_normal.json", {})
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


## Floors 1..top over cells 24..39 and general EVs at the given x positions serving every floor.
func tower(top: int, elevators: Array = [30]):
	var sim = new_sim()
	for f in range(2, top + 1):
		ok(sim, "BuildFloor", {"floor": f, "xStart": 24, "xEnd": 39})
	for x in elevators:
		var stops: Array = []
		for f in range(1, top + 1):
			stops.append(f)
		ok(sim, "BuildElevator", {"x": x, "minFloor": 1, "maxFloor": top, "stops": stops})
	finish_construction(sim)
	return sim


func spawn_at(sim, from_floor: int, x: float, to_floor: int, to_x: float = 36.0) -> int:
	var person: Dictionary = sim.agents.spawn("visitor")
	person["state"] = "Walking"
	person["floor"] = from_floor
	person["x"] = x
	sim.agents.go(person, to_floor, to_x, "hold")
	return int(person.id)


func arrived(sim, id: int, floor_number: int) -> bool:
	return sim.persons.has(id) and str(sim.persons[id].state) == "Arrived" and int(sim.persons[id].floor) == floor_number


func reservations_consistent(sim) -> bool:
	var held := {}
	for person in sim.persons.values():
		var key := str(person.get("reservation", ""))
		if not key.is_empty():
			held[key] = int(held.get(key, 0)) + 1
	for shaft in sim.shafts.values():
		for key in shaft.get("reserved", {}):
			var count := int(shaft.reserved[key])
			if count < 0 or count != int(held.get("%d:%s" % [int(shaft.id), key], 0)):
				return false
	return true


# ---------------------------------------------------------------- transport

## TRN-03: mixed up/down calls are served by direction, and alighting frees room before boarding.
func test_trn_03() -> void:
	var sim = tower(6)
	var shaft: Dictionary = sim.shafts.values()[0]
	var a := spawn_at(sim, 1, 31.0, 6)
	sim.step_second()
	var b := spawn_at(sim, 3, 31.0, 1)
	var c := spawn_at(sim, 4, 31.0, 6)
	var stops: Array = []
	run_until(sim, func() -> bool:
		if str(shaft.state) == "Boarding":
			var stop := [int(shaft.floor), int(shaft.dir)]
			if stops.is_empty() or stops[-1] != stop:
				stops.append(stop)
		return arrived(sim, a, 6) and arrived(sim, b, 1) and arrived(sim, c, 6), 600)
	var order: Array = []
	for stop in stops:
		order.append(int(stop[0]))
	var direction_ok: bool = order.find(4) < order.find(6) and order.find(6) < order.find(3) and order.find(3) >= 0
	var down_on_way_up := false
	for stop in stops:
		if int(stop[0]) == 3 and int(stop[1]) == 1:
			down_on_way_up = true

	# Full car: 2 of 12 alight at 3F while 3 wait there going up -> exactly 2 board, 1 waits.
	var sim2 = tower(6)
	var shaft2: Dictionary = sim2.shafts.values()[0]
	var riders: Array = []
	for i in 12:
		riders.append(spawn_at(sim2, 1, 31.0, 3 if i < 2 else 6))
	var waiting3: Array = []
	for i in 3:
		waiting3.append(spawn_at(sim2, 3, 31.0, 6))
	# Lambdas capture locals by value, so results go through a shared Dictionary.
	var at3 := {}
	var load := {"max": 0}
	run_until(sim2, func() -> bool:
		load["max"] = maxi(int(load.max), shaft2.passengers.size() + shaft2.boarding.size())
		if at3.is_empty() and str(shaft2.state) == "Boarding" and int(shaft2.floor) == 3:
			at3["alight"] = shaft2.alighting.size()
			at3["board"] = shaft2.boarding.size()
			at3["remaining"] = shaft2.passengers.size()
		return not at3.is_empty() and str(shaft2.state) == "Moving", 600)
	var max_load := int(load.max)
	var alight_first: bool = not at3.is_empty() and int(at3.alight) == 2 and int(at3.board) == 2 and int(at3.remaining) == 10 and max_load <= 12
	check("TRN-03", direction_ok and not down_on_way_up and alight_first, "stops=%s at3F=%s maxLoad=%d" % [str(stops), str(at3), max_load])


## TRN-08: a call made while the doors are closing goes on the next trip; capacity and reservations hold.
func test_trn_08() -> void:
	var sim = tower(6)
	var shaft: Dictionary = sim.shafts.values()[0]
	var first: Array = []
	for i in 12:
		first.append(spawn_at(sim, 1, 31.0, 6))
	run_until(sim, func() -> bool: return str(shaft.state) == "Closing" and int(shaft.floor) == 1, 300)
	var late_full := spawn_at(sim, 1, 31.0, 6)
	run_until(sim, func() -> bool: return str(shaft.state) == "Moving", 60)
	var full_ok: bool = shaft.passengers.size() == 12 and not shaft.passengers.has(late_full)

	var sim2 = tower(6)
	var shaft2: Dictionary = sim2.shafts.values()[0]
	for i in 3:
		spawn_at(sim2, 1, 31.0, 6)
	run_until(sim2, func() -> bool: return str(shaft2.state) == "Closing" and int(shaft2.floor) == 1, 300)
	var late_room := spawn_at(sim2, 1, 31.0, 6)
	run_until(sim2, func() -> bool: return str(shaft2.state) == "Moving", 60)
	var room_ok: bool = shaft2.passengers.size() == 3 and not shaft2.passengers.has(late_room)
	var reservations_ok: bool = reservations_consistent(sim) and reservations_consistent(sim2)

	var load := {"max": 0}
	run_until(sim, func() -> bool:
		load["max"] = maxi(int(load.max), shaft.passengers.size())
		return arrived(sim, late_full, 6), 900)
	var max_load := int(load.max)
	run_until(sim2, func() -> bool: return arrived(sim2, late_room, 6), 900)
	var delivered: bool = arrived(sim, late_full, 6) and arrived(sim2, late_room, 6)
	for id in first:
		delivered = delivered and arrived(sim, id, 6)
	check("TRN-08", full_ok and room_ok and reservations_ok and delivered and max_load <= 12 and reservations_consistent(sim), "full=%s room=%s reservations=%s delivered=%s" % [full_ok, room_ok, reservations_ok, delivered])


# ---------------------------------------------------------------- agents

## AGT-02 (a): the EV on a person's route is removed mid-walk -> re-search onto the other EV, nobody lost.
func test_agt_02_replan() -> void:
	var sim = tower(3, [30, 34])
	var id := spawn_at(sim, 3, 24.0, 1, 36.0)
	var person: Dictionary = sim.persons[id]
	var used := 0
	for leg in person.legs:
		if str(leg.type) == "ev":
			used = int(leg.ref)
	var removal: Dictionary = sim.submit("RemoveTransport", {"transportId": used})
	var rerouted := 0
	for leg in person.legs:
		if str(leg.type) == "ev":
			rerouted = int(leg.ref)
	run_until(sim, func() -> bool: return arrived(sim, id, 1), 600)
	check("AGT-02", used != 0 and removal.success and rerouted != 0 and rerouted != used and arrived(sim, id, 1) and sim.validate_invariants().is_empty(), "removed=%d rerouted=%d" % [used, rerouted])


## AGT-02 (b): no route at all -> failure reason recorded and shown, person kept as Stranded, then rescued
## to the exit once the connection returns. A person who still has an exit leaves instead of stranding.
func test_agt_02_stranded() -> void:
	var sim = tower(3)
	var shaft: Dictionary = sim.shafts.values()[0]
	# Exit still possible: 2F person heading to an unreachable 3F target walks out instead of stranding.
	var leaver := spawn_at(sim, 1, 36.0, 1, 36.0)
	shaft["powerRestricted"] = true
	sim.transport.mark_dirty()
	sim.transport.rebuild()
	sim.agents.go(sim.persons[leaver], 3, 36.0, "hold")
	var leaver_state := str(sim.persons[leaver].state) if sim.persons.has(leaver) else "Deleted"
	var leaver_ok: bool = leaver_state in ["Walking", "Outside", "Deleted"] and str(sim.persons.get(leaver, {}).get("purpose", "exit")) == "exit"

	var notices_before: int = sim.notifications.size()
	var id := spawn_at(sim, 3, 36.0, 1, 36.0)
	var person: Dictionary = sim.persons[id]
	var stranded: bool = str(person.state) == "Stranded"
	var reason := str(person.get("lastRouteFailure", ""))
	var notified := false
	for i in range(notices_before, sim.notifications.size()):
		if str(sim.notifications[i].get("code", "")) == "PERSON_STRANDED" and str(sim.notifications[i].get("message", sim.notifications[i].get("text", ""))).contains(reason):
			notified = true
	# While still disconnected, retries must not re-notify or lose the person.
	var notices_mid: int = sim.notifications.size()
	sim.advance_seconds(180)
	var kept: bool = sim.persons.has(id) and str(sim.persons[id].state) == "Stranded" and sim.notifications.size() == notices_mid
	shaft["powerRestricted"] = false
	sim.transport.mark_dirty()
	var rescued := run_until(sim, func() -> bool: return not sim.persons.has(id) or str(sim.persons[id].state) != "Stranded", 120)
	var reached_exit := run_until(sim, func() -> bool: return not sim.persons.has(id) or str(sim.persons[id].state) == "Outside", 900)
	check("AGT-02", leaver_ok and stranded and not reason.is_empty() and notified and kept and rescued and reached_exit and int(sim.stats.get("strandedRescued", 0)) == 1, "leaver=%s stranded=%s reason=%s notified=%s kept=%s rescued=%s exit=%s" % [leaver_state, stranded, reason, notified, kept, rescued, reached_exit])


# ---------------------------------------------------------------- UI (simulation side)

## UI-04: previewing edits (stop changes, builds, rent, removal) and then cancelling leaves the world unchanged.
func test_ui_04() -> void:
	var sim = tower(4)
	var shaft_id: int = sim.shafts.keys()[0]
	var office_id := int(ok(sim, "PlaceFacility", {"definitionId": "office", "x": 34, "floor": 2}).affectedIds[0])
	finish_construction(sim)
	var hash_before: String = sim.state_hash()
	var revision_before: int = sim.revision
	var cash_before: int = sim.cash
	var previews: Array = [
		sim.preview("SetStops", {"shaftId": shaft_id, "stops": [1, 4]}),
		sim.preview("SetStops", {"shaftId": shaft_id, "stops": [1, 3]}),
		sim.preview("BuildFloor", {"floor": 5, "xStart": 24, "xEnd": 39}),
		sim.preview("PlaceFacility", {"definitionId": "office", "x": 24, "floor": 3}),
		sim.preview("RemoveFacility", {"facilityId": office_id}),
		sim.preview("RemoveTransport", {"transportId": shaft_id}),
	]
	var stops_after: Array = sim.shafts[shaft_id].stops
	check("UI-04", sim.state_hash() == hash_before and sim.revision == revision_before and sim.cash == cash_before and stops_after == [1, 2, 3, 4] and previews.size() == 6, "previews=%d" % previews.size())


# ---------------------------------------------------------------- economy / utilities

## ECO-02: high rent lowers demand; three straight days of low satisfaction give notice, and the tenant
## leaves the next day with its people removed in one step.
func test_eco_02() -> void:
	var sim = new_sim()
	var office_id := int(ok(sim, "PlaceFacility", {"definitionId": "office", "x": 24, "floor": 1}).affectedIds[0])
	finish_construction(sim)
	var office: Dictionary = sim.facilities[office_id]
	var base_attraction: float = sim.economy.attraction(office)
	var base_rent := int(sim.definitions["office"].baseRentYenPerDay)
	ok(sim, "SetRent", {"facilityId": office_id, "rentYenPerDay": base_rent * 3 / 2})
	var high_attraction: float = sim.economy.attraction(office)
	ok(sim, "SetRent", {"facilityId": office_id, "rentYenPerDay": base_rent})
	var contract: Dictionary = sim.economy.start_contract(office)
	var contract_id := int(contract.id)
	var people_before := 0
	for person in sim.persons.values():
		if int(person.workId) == office_id:
			people_before += 1
	var notice_day := -1
	for day in 5:
		# Congested, unhappy trips: a very low satisfaction sample every day.
		office.samples.append([sim.day_number(), 10.0, 1])
		sim.time_ms = (int(sim.time_ms / sim.DAY_MS) + 1) * sim.DAY_MS - 1000
		sim.step_second()
		if notice_day < 0 and sim.contracts.has(contract_id) and bool(sim.contracts[contract_id].leaving):
			notice_day = day
		if not sim.contracts.has(contract_id):
			break
	var noticed := false
	for notification in sim.notifications:
		if str(notification.get("code", "")) == "TENANT_NOTICE":
			noticed = true
	var people_after := 0
	for person in sim.persons.values():
		if int(person.workId) == office_id:
			people_after += 1
	check("ECO-02", high_attraction < base_attraction and noticed and notice_day == 2 and not sim.contracts.has(contract_id) and people_before > 0 and people_after == 0 and sim.validate_invariants().is_empty(), "attraction %.1f->%.1f noticeDay=%d people %d->%d" % [base_attraction, high_attraction, notice_day, people_before, people_after])


## UTL-01: power shortage -> priority allocation, capacity limited, warning; EVs deliver riders, then stop.
func test_utl_01() -> void:
	var sim = new_sim()
	ok(sim, "BuildFloor", {"floor": 1, "xStart": 4, "xEnd": 23})
	for x in [8, 13, 18]:
		ok(sim, "PlaceFacility", {"definitionId": "convenience", "x": x, "floor": 1})
	ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 24, "floor": 1})
	finish_construction(sim)
	for facility in sim.facilities.values():
		if str(facility.state) == "Vacant":
			facility["state"] = "Operating"
	sim.economy.evaluate_utilities()
	var u: Dictionary = sim.utility
	var limited := 0
	var capacity_cut := false
	for facility in sim.facilities.values():
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if float(facility.get("utilityRate", 1.0)) < 1.0:
			limited += 1
			if int(definition.visitorCapacity) > 0 and sim.economy.effective_capacity(facility) < int(definition.visitorCapacity):
				capacity_cut = true
	var warned := false
	for notification in sim.notifications:
		if str(notification.get("code", "")) == "UTILITY_SHORTAGE":
			warned = true
	var shortage_ok: bool = float(u.powerRatio) < 1.0 and limited > 0 and capacity_cut and warned

	# Five EVs use exactly the 50 kW grid. Once a rider is aboard, a water plant (also top priority)
	# pushes the top tier over supply, so every EV becomes power-restricted mid-trip.
	var sim2 = tower(4, [24, 26, 28, 30, 32])
	ok(sim2, "BuildFloor", {"floor": 1, "xStart": 4, "xEnd": 23})
	var shaft: Dictionary = sim2.shafts.values()[0]
	var shaft_x := float(shaft.x) + 1.0
	var rider := spawn_at(sim2, 1, shaft_x, 4, 36.0)
	run_until(sim2, func() -> bool: return sim2.persons.has(rider) and str(sim2.persons[rider].state) == "Riding", 120)
	var was_riding: bool = sim2.persons.has(rider) and str(sim2.persons[rider].state) == "Riding"
	var water_id := int(ok(sim2, "PlaceFacility", {"definitionId": "water", "x": 4, "floor": 1}).affectedIds[0])
	sim2.building._complete_facility(sim2.facilities[water_id])
	sim2.facilities[water_id]["state"] = "Operating"
	sim2.economy.evaluate_utilities()
	var restricted: bool = bool(shaft.get("powerRestricted", false))
	var ev_warned := false
	for notification in sim2.notifications:
		if str(notification.get("code", "")) == "ELEVATOR_POWER_RESTRICTED":
			ev_warned = true
	run_until(sim2, func() -> bool: return arrived(sim2, rider, 4), 300)
	run_until(sim2, func() -> bool: return str(shaft.state) == "Suspended", 120)
	var new_route: Dictionary = sim2.transport.find_route(1, 31.0, 4, 36.0)
	var ev_ok: bool = was_riding and restricted and ev_warned and arrived(sim2, rider, 4) and str(shaft.state) == "Suspended" and not bool(new_route.get("ok", false))
	check("UTL-01", shortage_ok and ev_ok, "power=%.2f limited=%d capacityCut=%s warned=%s | riding=%s restricted=%s delivered=%s state=%s" % [u.powerRatio, limited, capacity_cut, warned, was_riding, restricted, arrived(sim2, rider, 4), shaft.state])


## Regression (ECONOMY_UTILITY_SPEC 9): recovery stops only while resting inside an under-supplied
## facility. A night Outside must recover even if the next destination (already the targetFacility
## when go() runs) is short of power; previously every tenant's stress climbed ~20/day until eviction.
func test_stress_recovery() -> void:
	var sim = new_sim()
	var office_id := int(ok(sim, "PlaceFacility", {"definitionId": "office", "x": 24, "floor": 1}).affectedIds[0])
	finish_construction(sim)
	sim.facilities[office_id]["utilityRate"] = 0.5
	var outside: Dictionary = sim.agents.spawn("worker")
	outside["state"] = "Outside"
	outside["stress"] = 50.0
	outside["targetFacility"] = office_id
	outside["restSinceMs"] = sim.time_ms - 60 * 60_000
	sim.agents._leave_rest(outside)
	var inside: Dictionary = sim.agents.spawn("worker")
	inside["state"] = "AtWork"
	inside["stress"] = 50.0
	inside["targetFacility"] = office_id
	inside["restSinceMs"] = sim.time_ms - 60 * 60_000
	sim.facilities[office_id]["present"] = 1
	sim.agents._leave_rest(inside)
	check("STRESS-RECOVERY", is_equal_approx(float(outside.stress), 20.0) and is_equal_approx(float(inside.stress), 50.0), "outside=%.1f inside(short facility)=%.1f" % [outside.stress, inside.stress])


# ---------------------------------------------------------------- endurance

## PERF-02 (reduced scale): seven game days of a small tenanted tower without runaway people, queues or stats.
func test_perf_02() -> void:
	var sim = tower(6, [30, 34])
	for f in range(2, 7):
		ok(sim, "PlaceFacility", {"definitionId": "office", "x": 24, "floor": f})
	ok(sim, "PlaceFacility", {"definitionId": "cafe", "x": 35, "floor": 1})
	finish_construction(sim)
	for facility in sim.facilities.values():
		if str(facility.definitionId) == "office":
			sim.economy.start_contract(facility)
	var day_samples: Array = []
	var max_queue := 0
	var start_day: int = sim.day_number()
	while sim.day_number() < start_day + 7:
		sim.step_second()
		if sim.time_ms % 600_000 == 0:
			var queued := 0
			for key in sim.queues:
				queued += sim.queues[key].size()
			max_queue = maxi(max_queue, queued)
		if sim.time_ms % sim.DAY_MS == 0:
			var stress_total := 0.0
			for person in sim.persons.values():
				stress_total += float(person.stress)
			day_samples.append({"stress": snappedf(stress_total / maxf(1.0, sim.persons.size()), 0.1), "persons": sim.persons.size(), "inside": sim.people_in_building(), "trips": sim.stats.tripSamples.size(), "waits": sim.stats.waitSamples.size(), "ledger": sim.ledger.size()})
	var stable := day_samples.size() >= 6
	for i in range(1, day_samples.size()):
		stable = stable and int(day_samples[i].persons) <= int(day_samples[0].persons) * 2 + 50
		stable = stable and int(day_samples[i].trips) <= int(day_samples[1].trips) * 2 + 500
		# Tenants must not drift toward eviction in a quiet building (power-short fixture on purpose).
		stable = stable and float(day_samples[i].stress) <= float(day_samples[0].stress) + 10.0
	var noticed := false
	for notification in sim.notifications:
		if str(notification.get("code", "")) == "TENANT_NOTICE":
			noticed = true
	stable = stable and not noticed
	var at_midnight_inside := 0 if day_samples.is_empty() else int(day_samples[-1].inside)
	check("PERF-02", stable and max_queue < 200 and sim.validate_invariants().is_empty(), "days=%s maxQueue=%d insideAtMidnight=%d" % [str(day_samples), max_queue, at_midnight_inside])


# ---------------------------------------------------------------- progression

## PLAY-01 / VC-09 (reachability half): from the default start (¥100M, rank 1) a plain build using only
## rank-1 player commands reaches rank 2 within 30 game days with contracts arriving naturally.
## Whether a new player understands the loop still needs a human playtest.
func test_play_01_rank2() -> void:
	var sim = new_sim()
	var results: Array = []
	results.append(sim.submit("BuildFloor", {"floor": 1, "xStart": 4, "xEnd": 23}))
	results.append(sim.submit("BuildFloor", {"floor": 1, "xStart": 40, "xEnd": 55}))
	for f in range(2, 6):
		results.append(sim.submit("BuildFloor", {"floor": f, "xStart": 20, "xEnd": 43}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "power", "x": 4, "floor": 1}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "power", "x": 8, "floor": 1}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "water", "x": 12, "floor": 1}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "cafe", "x": 40, "floor": 1}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "convenience", "x": 45, "floor": 1}))
	for f in range(2, 5):
		results.append(sim.submit("PlaceFacility", {"definitionId": "office", "x": 20, "floor": f}))
		results.append(sim.submit("PlaceFacility", {"definitionId": "office", "x": 36, "floor": f}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "apartment", "x": 20, "floor": 5}))
	results.append(sim.submit("PlaceFacility", {"definitionId": "apartment", "x": 37, "floor": 5}))
	for x in [28, 31]:
		results.append(sim.submit("BuildElevator", {"x": x, "minFloor": 1, "maxFloor": 5, "stops": [1, 2, 3, 4, 5]}))
	var rejected: Array = []
	for result in results:
		if not result.success:
			rejected.append(result.reasonCode)
	var start_day: int = sim.day_number()
	var rank_day := -1
	var daily: Array = []
	var last_reports := 0
	while sim.day_number() < start_day + 30 and rank_day < 0:
		sim.step_second()
		if sim.reports.size() != last_reports:
			last_reports = sim.reports.size()
			var r: Dictionary = sim.reports[-1]
			daily.append("D%d pop=%d sat=%.0f profit=%d util=%.2f cats=%d" % [int(r.get("day", 0)), sim.population(), float(r.satisfaction), int(r.operatingProfit), float(r.utilityRatio), int(r.revenueCategories)])
		if sim.rank >= 2:
			rank_day = sim.day_number() - start_day
	for line in daily:
		print("    ", line)
	check("PLAY-01-RANK2", rejected.is_empty() and rank_day >= 0 and sim.cash > 0 and sim.validate_invariants().is_empty(), "rejected=%s rankUpAfterDays=%d cash=%d" % [str(rejected), rank_day, sim.cash])
