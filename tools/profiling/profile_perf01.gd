extends SceneTree
## Phase profiler for the PERF-01 load (25F, 42 offices, 1,008 people, 07:30 start, 2 game hours).
## Run: Godot --headless --path . -s res://tools/profiling/profile_perf01.gd
const Simulation = preload("res://src/simulation/simulation.gd")

var acc := {}
var counts := {}

func t(name: String, started: int) -> void:
	acc[name] = int(acc.get(name, 0)) + Time.get_ticks_usec() - started

func _init() -> void:
	var sim = Simulation.new()
	sim.setup_from_files("res://data/scenarios/freeplay_normal.json", {"sandbox": true})
	sim.submit("BuildFloor", {"floor": 1, "xStart": 0, "xEnd": 23})
	sim.submit("BuildFloor", {"floor": 1, "xStart": 40, "xEnd": 63})
	for f in range(2, 26):
		sim.submit("BuildFloor", {"floor": f, "xStart": 0, "xEnd": 63})
	var stops: Array = []
	for f in range(1, 26):
		stops.append(f)
	for x in [10, 30, 50]:
		sim.submit("BuildElevator", {"x": x, "minFloor": 1, "maxFloor": 25, "stops": stops})
	var offices: Array = []
	for f in range(2, 26):
		for x in [2, 13, 22, 33, 42, 53]:
			if offices.size() < 42:
				offices.append(sim.submit("PlaceFacility", {"definitionId": "office", "x": x, "floor": f}).affectedIds[0])
	for i in 200000:
		var busy := false
		for fac in sim.facilities.values():
			if str(fac.state) == "Constructing": busy = true
		for sh in sim.shafts.values():
			if str(sh.lifecycle) == "Constructing": busy = true
		if not busy: break
		sim.step_second()
	sim.time_ms = sim.DAY_MS + 450 * 60_000
	sim.transport.refresh_cost_estimates()
	for id in offices:
		sim.economy.start_contract(sim.facilities[id])
	var total_start := Time.get_ticks_usec()
	for i in 7200:
		var s := Time.get_ticks_usec()
		sim.time_ms += sim.STEP_MS
		sim.event_system.advance(); t("event_system", s)
		s = Time.get_ticks_usec(); sim.building.advance(); t("building", s)
		s = Time.get_ticks_usec()
		if sim.transport.dirty: sim.transport.rebuild()
		t("rebuild", s)
		s = Time.get_ticks_usec(); sim.economy.accrue_operable_time(sim.STEP_MS); t("accrue", s)
		s = Time.get_ticks_usec()
		if sim.time_ms % sim.TEN_MIN_MS == 0: sim.economy.evaluate_utilities()
		t("utilities", s)
		if sim.time_ms % sim.FIVE_MIN_MS == 0:
			s = Time.get_ticks_usec(); sim.transport.refresh_cost_estimates(); t("refresh_costs", s)
			s = Time.get_ticks_usec(); sim.economy.spawn_demand(); t("spawn_demand", s)
			s = Time.get_ticks_usec(); sim.economy.check_congestion(); t("congestion", s)
		while sim.events.size() > 0:
			var top: Array = sim.events.peek()
			if int(top[0]) > sim.time_ms: break
			sim.events.pop()
			s = Time.get_ticks_usec()
			match str(top[4]):
				"car": sim.transport.on_car_event(int(top[2]), int(top[5]), int(top[0])); t("ev_car", s)
				"person": sim.agents.on_wake(int(top[2]), int(top[5]), int(top[0])); t("ev_person", s)
			counts[str(top[4])] = int(counts.get(str(top[4]), 0)) + 1
		s = Time.get_ticks_usec(); sim.agents.advance_walkers(sim.STEP_MS); t("walkers", s)
		s = Time.get_ticks_usec(); sim.agents.advance_waiters(); t("waiters", s)
		s = Time.get_ticks_usec(); sim._update_notification_resolution(); t("notif_resolution", s)
	var total := Time.get_ticks_usec() - total_start
	print("avg step %.0f us, persons=%d inside=%d" % [float(total) / 7200.0, sim.persons.size(), sim.people_in_building()])
	var names: Array = acc.keys()
	names.sort_custom(func(a, b): return int(acc[a]) > int(acc[b]))
	for n in names:
		print("%-18s %7.0f us/step  %5.1f%%" % [n, float(acc[n]) / 7200.0, 100.0 * float(acc[n]) / float(total)])
	print("event counts ", counts)
	sim.dispose()
	quit()
