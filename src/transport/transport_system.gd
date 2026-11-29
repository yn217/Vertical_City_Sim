extends RefCounted
## Walkable floor segments, route graph, Dijkstra routing and LOOK elevator control.

const WALK_CELLS_PER_SEC: float = 0.35 # 1.4 m/s over 4 m cells
const STAIR_SEC: float = 12.0
const DOOR_OPEN_MS: int = 2_000
const DOOR_CLOSE_MS: int = 2_000
const MIN_DWELL_MS: int = 2_000
const PER_PERSON_MS: int = 600
const TRANSFER_SEC: float = 15.0
const DEFAULT_WAIT_SEC: float = 30.0
const FLOOR_METERS: float = 4.0
const WINDOW_MS: int = 1_800_000
const WINDOW_SCAN_MARGIN_MS: int = 600_000
const SAMPLE_RETENTION_MS: int = 86_400_000
const ROUTE_WALK: int = 0
const ROUTE_STAIR: int = 1
const ROUTE_ELEVATOR: int = 2

var sim
var dirty: bool = true
var seg_rows: Dictionary = {}
var reachable: Dictionary = {}
var points: Array = []
var point_floors := PackedInt32Array()
var point_floor_indices := PackedInt32Array()
var point_xs := PackedFloat64Array()
var point_segments := PackedInt32Array()
var point_kinds := PackedStringArray()
var point_refs := PackedInt32Array()
var seg_points: Dictionary = {}
var stair_partner: Dictionary = {}
var shaft_points: Dictionary = {}
var wait_estimates: Dictionary = {}
## Non-authoritative route cache. Entries expire when topology or 5-minute
## wait-estimate generation changes and are rebuilt after loading a save.
var route_cache: Dictionary = {}
var route_estimate_generation: int = 0


func _init(simulation) -> void:
	sim = simulation


func stair_travel_sec() -> float:
	var definition: Dictionary = sim.definitions.get("stairs", {})
	var speed := float(definition.get("speedMps", FLOOR_METERS / STAIR_SEC))
	return FLOOR_METERS / speed if speed > 0.0 else STAIR_SEC


func _queue_entry_before(left_id: int, right_id: int) -> bool:
	var left: Dictionary = sim.persons.get(left_id, {})
	var right: Dictionary = sim.persons.get(right_id, {})
	var left_time := int(left.get("queueEnterMs", 0))
	var right_time := int(right.get("queueEnterMs", 0))
	if left_time != right_time:
		return left_time < right_time
	return left_id < right_id


# ---------------------------------------------------------------- topology

func mark_dirty() -> void:
	dirty = true
	rebuild()


func rebuild() -> void:
	dirty = false
	sim.topology_version += 1
	route_cache.clear()
	for queue_key in sim.queues:
		var queue: Array = sim.queues[queue_key]
		queue.sort_custom(_queue_entry_before)
	seg_rows = _compute_segments({})
	points.clear()
	seg_points.clear()
	stair_partner.clear()
	shaft_points.clear()
	_add_point(int(sim.entrance.floor), float(sim.entrance.x), "entrance", 0)
	var stair_ids: Array = sim.stairs.keys()
	stair_ids.sort()
	for id in stair_ids:
		var stair: Dictionary = sim.stairs[id]
		if str(stair.get("lifecycle", "Operating")) != "Operating":
			continue
		var a := _add_point(int(stair.lower), float(stair.x) + 0.5, "stair", int(id))
		var b := _add_point(int(stair.upper), float(stair.x) + 0.5, "stair", int(id))
		if a >= 0 and b >= 0:
			stair_partner[a] = b
			stair_partner[b] = a
	var shaft_ids: Array = sim.shafts.keys()
	shaft_ids.sort()
	for id in shaft_ids:
		var shaft: Dictionary = sim.shafts[id]
		if str(shaft.lifecycle) != "Operating":
			continue
		var landing := {}
		for stop in shaft.stops:
			var index := _add_point(int(stop), float(shaft.x) + 1.0, "landing", int(id))
			if index >= 0:
				landing[int(stop)] = index
		shaft_points[int(id)] = landing
	_rebuild_point_arrays()
	reachable = _reachable_set(seg_rows, {}, {}, -1)
	for facility in sim.facilities.values():
		sim.building.refresh_facility_access(facility)


func _add_point(floor_number: int, x: float, kind: String, ref: int) -> int:
	var seg := segment_at(floor_number, x)
	if seg < 0:
		return -1
	var index := points.size()
	points.append({"floor": floor_number, "x": x, "seg": seg, "kind": kind, "ref": ref})
	if not seg_points.has(seg):
		seg_points[seg] = []
	seg_points[seg].append(index)
	return index


func _rebuild_point_arrays() -> void:
	var count := points.size()
	point_floors.resize(count)
	point_floor_indices.resize(count)
	point_xs.resize(count)
	point_segments.resize(count)
	point_kinds.resize(count)
	point_refs.resize(count)
	for i in count:
		var point: Dictionary = points[i]
		point_floors[i] = int(point.floor)
		point_floor_indices[i] = sim.floor_index(int(point.floor))
		point_xs[i] = float(point.x)
		point_segments[i] = int(point.seg)
		point_kinds[i] = str(point.kind)
		point_refs[i] = int(point.ref)


func _compute_segments(removed: Dictionary) -> Dictionary:
	var rows := {}
	for floor_number in sim.floors:
		var source: Array = sim.floors[floor_number]
		var row: Array = []
		row.resize(sim.width)
		var start := -1
		var removed_cells: Dictionary = removed.get(floor_number, {})
		for cell in sim.width:
			var present := int(source[cell]) != 0 and not removed_cells.has(cell)
			if present:
				if start < 0:
					start = cell
				row[cell] = (int(floor_number) + 100) * 1000 + start
			else:
				start = -1
				row[cell] = -1
		rows[floor_number] = row
	return rows


static func _seg_lookup(rows: Dictionary, floor_number: int, x: float, width: int) -> int:
	if not rows.has(floor_number):
		return -1
	var row: Array = rows[floor_number]
	var cell := int(floor(x))
	if cell >= 0 and cell < width and int(row[cell]) >= 0:
		return int(row[cell])
	if cell - 1 >= 0 and cell - 1 < width and int(row[cell - 1]) >= 0:
		return int(row[cell - 1])
	return -1


func segment_at(floor_number: int, x: float) -> int:
	return _seg_lookup(seg_rows, floor_number, x, sim.width)


func is_reachable(floor_number: int, x: float) -> bool:
	var seg := segment_at(floor_number, x)
	return seg >= 0 and reachable.has(seg)


func _reachable_set(rows: Dictionary, stop_overrides: Dictionary, _unused: Dictionary, exclude_id: int) -> Dictionary:
	var adjacency := {}
	var link := func(a: int, b: int) -> void:
		if a < 0 or b < 0:
			return
		if not adjacency.has(a):
			adjacency[a] = []
		if not adjacency.has(b):
			adjacency[b] = []
		adjacency[a].append(b)
		adjacency[b].append(a)
	for stair in sim.stairs.values():
		if int(stair.id) == exclude_id or str(stair.get("lifecycle", "Operating")) != "Operating":
			continue
		link.call(_seg_lookup(rows, int(stair.lower), float(stair.x) + 0.5, sim.width), _seg_lookup(rows, int(stair.upper), float(stair.x) + 0.5, sim.width))
	for shaft in sim.shafts.values():
		if int(shaft.id) == exclude_id or str(shaft.lifecycle) != "Operating" or bool(shaft.get("powerRestricted", false)):
			continue
		var stops: Array = stop_overrides.get(int(shaft.id), shaft.stops)
		var first := -1
		for stop in stops:
			var seg := _seg_lookup(rows, int(stop), float(shaft.x) + 1.0, sim.width)
			if seg < 0:
				continue
			if first < 0:
				first = seg
			else:
				link.call(first, seg)
	var start := _seg_lookup(rows, int(sim.entrance.floor), float(sim.entrance.x), sim.width)
	var seen := {}
	if start < 0:
		return seen
	var frontier: Array = [start]
	seen[start] = true
	while not frontier.is_empty():
		var current: int = frontier.pop_back()
		for next in adjacency.get(current, []):
			if not seen.has(next):
				seen[next] = true
				frontier.append(next)
	return seen


## Returns ids of facilities (and 0 for stranded people) that would lose access.
func isolation_check(change: Dictionary) -> Array:
	var impact := _compute_isolation_impact(change, false)
	var affected: Array = impact.facilityIds.duplicate()
	if not impact.personIds.is_empty():
		affected.append(0)
	affected.sort()
	return affected


## Returns the exact active facility and person ids that would lose their route to the entrance.
func isolation_impact(change: Dictionary) -> Dictionary:
	return _compute_isolation_impact(change, true)


func _compute_isolation_impact(change: Dictionary, collect_all_people: bool) -> Dictionary:
	var rows := _compute_segments(change.get("removedCells", {}))
	var exclude := int(change.get("excludeStair", change.get("excludeShaft", -1)))
	var after := _reachable_set(rows, change.get("shaftStops", {}), {}, exclude)
	var affected_facilities: Array[int] = []
	for facility in sim.facilities.values():
		if str(facility.state) == "Constructing":
			continue
		var f: int = sim.building.facility_entrance_floor(facility)
		var x: float = sim.building.facility_entrance_x(facility)
		var now := segment_at(f, x)
		if now >= 0 and reachable.has(now):
			var later := _seg_lookup(rows, f, x, sim.width)
			if later < 0 or not after.has(later):
				affected_facilities.append(int(facility.id))
	var affected_people: Array[int] = []
	for person in sim.persons.values():
		if str(person.state) in ["Outside", "Riding", "Boarding"]:
			continue
		var now_seg := segment_at(int(person.floor), float(person.x))
		if now_seg >= 0 and reachable.has(now_seg):
			var later_seg := _seg_lookup(rows, int(person.floor), float(person.x), sim.width)
			if later_seg < 0 or not after.has(later_seg):
				affected_people.append(int(person.id))
				if not collect_all_people:
					break
	affected_facilities.sort()
	affected_people.sort()
	return {"facilityIds": affected_facilities, "personIds": affected_people}


# ---------------------------------------------------------------- routing

func walk_seconds(a: float, b: float) -> float:
	return absf(a - b) / WALK_CELLS_PER_SEC


func find_route(from_floor: int, from_x: float, to_floor: int, to_x: float, excluded_shaft_id: int = 0) -> Dictionary:
	var cache_key := _route_cache_key(from_floor, from_x, to_floor, to_x, excluded_shaft_id)
	if route_cache.has(cache_key):
		return route_cache[cache_key].duplicate(true)
	var origin_seg := segment_at(from_floor, from_x)
	var dest_seg := segment_at(to_floor, to_x)
	if origin_seg < 0 or dest_seg < 0:
		var no_floor := {"ok": false, "reason": "NO_FLOOR", "legs": [], "cost": INF}
		_cache_route(cache_key, no_floor)
		return no_floor
	if origin_seg == dest_seg:
		var direct_walk := {
			"ok": true, "reason": "", "legs": [{"type": "walk", "floor": from_floor, "x": to_x}],
			"cost": walk_seconds(from_x, to_x),
		}
		_cache_route(cache_key, direct_walk)
		return direct_walk
	var n := points.size()
	var dest := n
	var dist := PackedFloat64Array()
	dist.resize(n + 1)
	dist.fill(INF)
	var prev_from := PackedInt32Array()
	prev_from.resize(n + 1)
	prev_from.fill(-1)
	var prev_kind := PackedByteArray()
	prev_kind.resize(n + 1)
	prev_kind.fill(ROUTE_WALK)
	var prev_ref := PackedInt32Array()
	prev_ref.resize(n + 1)
	prev_ref.fill(0)
	var last_transport := PackedInt32Array()
	last_transport.resize(n + 1)
	last_transport.fill(-1)
	var visited := PackedByteArray()
	visited.resize(n + 1)
	visited.fill(0)
	var route_heuristic := PackedFloat64Array()
	route_heuristic.resize(n + 1)
	route_heuristic.fill(0.0)
	var max_elevator_speed := 0.0
	for shaft in sim.shafts.values():
		if int(shaft.get("id", 0)) == excluded_shaft_id or str(shaft.get("lifecycle", "Operating")) != "Operating" or bool(shaft.get("powerRestricted", false)):
			continue
		max_elevator_speed = maxf(max_elevator_speed, float(shaft.get("maxSpeed", 0.0)))
	var heuristic_key := "%d|%d|%d|%s" % [sim.topology_version, n, to_floor, str(max_elevator_speed)]
	if _heuristic_cache.has(heuristic_key):
		var cached: PackedFloat64Array = _heuristic_cache[heuristic_key]
		for i in n:
			route_heuristic[i] = cached[i]
	else:
		for i in n:
			route_heuristic[i] = _route_floor_heuristic(point_floors[i], to_floor, max_elevator_speed)
		if _heuristic_cache.size() >= 512:
			_heuristic_cache.clear()
		_heuristic_cache[heuristic_key] = route_heuristic.duplicate()
	var heap_keys := PackedFloat64Array()
	var heap_ids := PackedInt32Array()
	for index in seg_points.get(origin_seg, []):
		var cost := walk_seconds(from_x, point_xs[index])
		if cost < float(dist[index]):
			dist[index] = cost
			prev_from[index] = -1
			prev_kind[index] = ROUTE_WALK
			prev_ref[index] = 0
			_heap_push(heap_keys, heap_ids, float(dist[index]) + float(route_heuristic[index]), index)
	while true:
		var u := -1
		while not heap_ids.is_empty():
			var top_key := heap_keys[0]
			var candidate := _heap_pop(heap_keys, heap_ids)
			if visited[candidate] or top_key != float(dist[candidate]) + float(route_heuristic[candidate]) or top_key == INF:
				continue
			u = candidate
			break
		if u < 0 or u == dest:
			break
		visited[u] = 1
		var point_seg := int(point_segments[u])
		var point_x := point_xs[u]
		var point_floor := int(point_floors[u])
		var point_kind := str(point_kinds[u])
		var point_ref := int(point_refs[u])
		for v in seg_points.get(point_seg, []):
			if v != u:
				if _relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, v, walk_seconds(point_x, point_xs[v]), ROUTE_WALK, 0, last_transport[u]):
					_heap_push(heap_keys, heap_ids, float(dist[v]) + float(route_heuristic[v]), v)
		if point_seg == dest_seg:
			if _relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, dest, walk_seconds(point_x, to_x), ROUTE_WALK, 0, last_transport[u]):
				_heap_push(heap_keys, heap_ids, float(dist[dest]) + float(route_heuristic[dest]), dest)
		var transfer := 0.0
		if int(last_transport[u]) >= 0 and int(last_transport[u]) != point_ref:
			transfer = TRANSFER_SEC
		if point_kind == "stair" and stair_partner.has(u):
			if _relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, int(stair_partner[u]), stair_travel_sec() + transfer, ROUTE_STAIR, point_ref, point_ref):
				_heap_push(heap_keys, heap_ids, float(dist[int(stair_partner[u])]) + float(route_heuristic[int(stair_partner[u])]), int(stair_partner[u]))
		elif point_kind == "landing":
			var shaft: Dictionary = sim.shafts.get(point_ref, {})
			if shaft.is_empty() or point_ref == excluded_shaft_id or bool(shaft.get("powerRestricted", false)):
				continue
			var landing: Dictionary = shaft_points.get(point_ref, {})
			var wait_up := _predicted_wait_fast(shaft, point_floor, 1)
			var wait_down := _predicted_wait_fast(shaft, point_floor, -1)
			# Same arithmetic as travel_ms_by_index + _relax, with the travel times looked up from a per-shaft
			# table and the relaxation inlined (this inner loop dominates route planning).
			var travel_table := _travel_table(shaft)
			var u_index := int(point_floor_indices[u])
			var u_dist := float(dist[u])
			for stop in landing:
				var v: int = landing[stop]
				if v == u:
					continue
				var v_index := int(point_floor_indices[v])
				var direction := signi(v_index - u_index)
				var wait := wait_up if direction > 0 else wait_down
				var cost := wait + travel_table[absi(v_index - u_index)] / 1000.0 + DOOR_LEG_SEC + transfer
				var total := u_dist + cost
				if total < float(dist[v]) - 0.000001:
					dist[v] = total
					prev_from[v] = u
					prev_kind[v] = ROUTE_ELEVATOR
					prev_ref[v] = point_ref
					last_transport[v] = point_ref
					_heap_push(heap_keys, heap_ids, float(dist[v]) + float(route_heuristic[v]), v)
	if float(dist[dest]) == INF:
		var no_route := {"ok": false, "reason": "NO_ROUTE", "legs": [], "cost": INF}
		_cache_route(cache_key, no_route)
		return no_route
	var chain: Array = []
	var cursor := dest
	while cursor != -1:
		chain.push_front({"to": cursor, "kind": int(prev_kind[cursor]), "ref": int(prev_ref[cursor]), "from": int(prev_from[cursor])})
		cursor = int(prev_from[cursor])
	var legs: Array = []
	var floor_now := from_floor
	for step in chain:
		var target_x: float = to_x if int(step.to) == dest else float(points[int(step.to)].x)
		var target_floor: int = to_floor if int(step.to) == dest else int(points[int(step.to)].floor)
		match int(step.kind):
			ROUTE_WALK:
				if not legs.is_empty() and str(legs[-1].type) == "walk":
					legs[-1]["x"] = target_x
				else:
					legs.append({"type": "walk", "floor": floor_now, "x": target_x})
			ROUTE_STAIR:
				legs.append({"type": "stair", "ref": int(step.ref), "from": floor_now, "to": target_floor, "x": target_x})
				floor_now = target_floor
			ROUTE_ELEVATOR:
				legs.append({"type": "ev", "ref": int(step.ref), "from": floor_now, "to": target_floor, "x": target_x})
				floor_now = target_floor
	var result := {"ok": true, "reason": "", "legs": legs, "cost": float(dist[dest])}
	_cache_route(cache_key, result)
	return result


const DOOR_LEG_SEC: float = (DOOR_OPEN_MS + DOOR_CLOSE_MS + PER_PERSON_MS * 2) / 1000.0
var _heuristic_cache := {}
var _travel_tables := {}


## travel_ms_by_index(shaft, a, b) depends only on |a - b|, maxSpeed and acceleration: table it per shaft kinematics.
func _travel_table(shaft: Dictionary) -> PackedInt32Array:
	var key := "%s|%s" % [str(shaft.maxSpeed), str(shaft.acceleration)]
	var table: PackedInt32Array = _travel_tables.get(key, PackedInt32Array())
	var needed: int = sim.floor_index(int(shaft.top)) - sim.floor_index(int(shaft.bottom)) + 1
	if table.size() < needed:
		table = PackedInt32Array()
		for delta in needed:
			table.append(travel_ms_by_index(shaft, 0, delta))
		_travel_tables[key] = table
	return table


func _route_floor_heuristic(from_floor: int, to_floor: int, max_elevator_speed: float) -> float:
	var floor_delta := absi(sim.floor_index(to_floor) - sim.floor_index(from_floor))
	if floor_delta == 0:
		return 0.0
	var lower_bound := stair_travel_sec() * float(floor_delta)
	if max_elevator_speed > 0.0:
		lower_bound = minf(lower_bound, 5.0 + float(floor_delta) * FLOOR_METERS / max_elevator_speed)
	return lower_bound


func _route_cache_key(from_floor: int, from_x: float, to_floor: int, to_x: float, excluded_shaft_id: int) -> String:
	return "%d|%d|%d|%.6f|%d|%.6f|%d|%s" % [sim.topology_version, route_estimate_generation, from_floor, from_x, to_floor, to_x, excluded_shaft_id, _route_state_signature()]


func _route_state_signature() -> String:
	var parts := PackedStringArray()
	var shaft_ids: Array = sim.shafts.keys()
	shaft_ids.sort()
	for shaft_id in shaft_ids:
		var shaft: Dictionary = sim.shafts[shaft_id]
		parts.append("s%d:%d:%d" % [int(shaft_id), int(shaft.floor), int(bool(shaft.get("powerRestricted", false)))])
		var reserved: Dictionary = shaft.get("reserved", {})
		var reserved_keys: Array = reserved.keys()
		reserved_keys.sort()
		for reserved_key in reserved_keys:
			parts.append("r%d:%s:%d" % [int(shaft_id), str(reserved_key), int(reserved[reserved_key])])
	var queue_keys: Array = sim.queues.keys()
	queue_keys.sort()
	for queue_key in queue_keys:
		parts.append("q%s:%d" % [str(queue_key), sim.queues[queue_key].size()])
	return ";".join(parts)


func _cache_route(key: String, result: Dictionary) -> void:
	if route_cache.size() >= 4096:
		route_cache.clear()
	route_cache[key] = result.duplicate(true)


## Computes multiple route costs from one origin in a shared graph traversal.
## Used for facility access estimates, which all share the building entrance.
func find_route_costs(from_floor: int, from_x: float, destinations: Dictionary) -> Dictionary:
	var costs: Dictionary = {}
	var origin_seg := segment_at(from_floor, from_x)
	if origin_seg < 0:
		for id in destinations:
			costs[id] = -1.0
		return costs
	var targets_by_segment: Dictionary = {}
	for id in destinations:
		var target: Dictionary = destinations[id]
		var target_seg := segment_at(int(target.floor), float(target.x))
		if target_seg < 0:
			costs[id] = -1.0
			continue
		if not targets_by_segment.has(target_seg):
			targets_by_segment[target_seg] = []
		targets_by_segment[target_seg].append([id, float(target.x)])
		costs[id] = walk_seconds(from_x, float(target.x)) if target_seg == origin_seg else INF

	var n := points.size()
	var dist := PackedFloat64Array()
	dist.resize(n)
	dist.fill(INF)
	var prev_from := PackedInt32Array()
	prev_from.resize(n)
	prev_from.fill(-1)
	var prev_kind := PackedByteArray()
	prev_kind.resize(n)
	prev_kind.fill(ROUTE_WALK)
	var prev_ref := PackedInt32Array()
	prev_ref.resize(n)
	prev_ref.fill(0)
	var last_transport := PackedInt32Array()
	last_transport.resize(n)
	last_transport.fill(-1)
	var visited := PackedByteArray()
	visited.resize(n)
	visited.fill(0)
	for index in seg_points.get(origin_seg, []):
		dist[index] = walk_seconds(from_x, float(points[index].x))
	while true:
		var u := -1
		var best := INF
		for i in n:
			if not visited[i] and float(dist[i]) < best:
				best = float(dist[i])
				u = i
		if u < 0:
			break
		visited[u] = true
		var point_seg := int(point_segments[u])
		var point_x := point_xs[u]
		var point_floor := int(point_floors[u])
		var point_kind := str(point_kinds[u])
		var point_ref := int(point_refs[u])
		for target_data in targets_by_segment.get(point_seg, []):
			var id: Variant = target_data[0]
			var candidate_cost := best + walk_seconds(point_x, float(target_data[1]))
			costs[id] = minf(float(costs[id]), candidate_cost)
		for v in seg_points.get(point_seg, []):
			if v != u:
				_relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, v, walk_seconds(point_x, point_xs[v]), ROUTE_WALK, 0, last_transport[u])
		var transfer := 0.0
		if int(last_transport[u]) >= 0 and int(last_transport[u]) != point_ref:
			transfer = TRANSFER_SEC
		if point_kind == "stair" and stair_partner.has(u):
			_relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, int(stair_partner[u]), stair_travel_sec() + transfer, ROUTE_STAIR, point_ref, point_ref)
		elif point_kind == "landing":
			var shaft: Dictionary = sim.shafts.get(point_ref, {})
			if shaft.is_empty() or bool(shaft.get("powerRestricted", false)):
				continue
			var wait_up := predicted_wait(shaft, point_floor, 1)
			var wait_down := predicted_wait(shaft, point_floor, -1)
			for stop in shaft_points.get(point_ref, {}):
				var v: int = shaft_points[point_ref][stop]
				if v == u:
					continue
				var direction := signi(point_floor_indices[v] - point_floor_indices[u])
				var wait := wait_up if direction > 0 else wait_down
				var route_cost := wait + travel_ms_by_index(shaft, point_floor_indices[u], point_floor_indices[v]) / 1000.0 + (DOOR_OPEN_MS + DOOR_CLOSE_MS + PER_PERSON_MS * 2) / 1000.0 + transfer
				_relax(dist, prev_from, prev_kind, prev_ref, last_transport, u, v, route_cost, ROUTE_ELEVATOR, point_ref, point_ref)
	for id in costs:
		if float(costs[id]) == INF:
			costs[id] = -1.0
	return costs


func _relax(dist: PackedFloat64Array, prev_from: PackedInt32Array, prev_kind: PackedByteArray, prev_ref: PackedInt32Array, last_transport: PackedInt32Array, u: int, v: int, cost: float, kind: int, ref: int, transport_tag: int) -> bool:
	var total := float(dist[u]) + cost
	if total < float(dist[v]) - 0.000001:
		dist[v] = total
		prev_from[v] = u
		prev_kind[v] = kind
		prev_ref[v] = ref
		last_transport[v] = transport_tag
		return true
	return false


# Binary min-heap on (score, node index) for find_route. Ordering by score then index reproduces the old linear
# scan exactly (strictly smaller score wins, ties go to the lowest index); stale entries are skipped on pop.
func _heap_push(keys: PackedFloat64Array, ids: PackedInt32Array, key: float, id: int) -> void:
	keys.append(key)
	ids.append(id)
	var i := keys.size() - 1
	while i > 0:
		var parent := (i - 1) >> 1
		if keys[parent] < key or (keys[parent] == key and ids[parent] < id):
			break
		keys[i] = keys[parent]
		ids[i] = ids[parent]
		i = parent
	keys[i] = key
	ids[i] = id


func _heap_pop(keys: PackedFloat64Array, ids: PackedInt32Array) -> int:
	var top := ids[0]
	var last := keys.size() - 1
	var key := keys[last]
	var id := ids[last]
	keys.resize(last)
	ids.resize(last)
	if last > 0:
		var i := 0
		while true:
			var child := 2 * i + 1
			if child >= last:
				break
			if child + 1 < last and (keys[child + 1] < keys[child] or (keys[child + 1] == keys[child] and ids[child + 1] < ids[child])):
				child += 1
			if key < keys[child] or (key == keys[child] and id < ids[child]):
				break
			keys[i] = keys[child]
			ids[i] = ids[child]
			i = child
		keys[i] = key
		ids[i] = id
	return top


func refresh_cost_estimates() -> void:
	# Observed direction averages over the 30-minute window, refreshed every 5 game minutes.
	wait_estimates.clear()
	var totals := {}
	for sample in sim.stats.get("waitSamples", []):
		var key := "%d:%d" % [int(sample[1]), int(sample[2])]
		var entry: Array = totals.get(key, [0.0, 0])
		entry[0] = float(entry[0]) + float(sample[4]) / 1000.0
		entry[1] = int(entry[1]) + 1
		totals[key] = entry
	for key in totals:
		wait_estimates[key] = float(totals[key][0]) / int(totals[key][1])
	route_estimate_generation += 1
	route_cache.clear()
	var origin_floor := int(sim.entrance.floor)
	var origin_x := float(sim.entrance.x)
	var destinations: Dictionary = {}
	for facility in sim.facilities.values():
		if str(facility.state) in ["Constructing", "BlockedAccess"]:
			if float(facility.get("accessSec", -1.0)) != -1.0:
				sim.touch_facilities()
			facility["accessSec"] = -1.0
			continue
		destinations[int(facility.id)] = {
			"floor": sim.building.facility_entrance_floor(facility),
			"x": sim.building.facility_entrance_x(facility),
		}
	var access_costs := find_route_costs(origin_floor, origin_x, destinations)
	for facility in sim.facilities.values():
		if destinations.has(int(facility.id)):
			var access := float(access_costs.get(int(facility.id), -1.0))
			# Only a change of reachability (sign) matters to cached eligibility lists.
			if (access >= 0.0) != (float(facility.get("accessSec", -1.0)) >= 0.0):
				sim.touch_facilities()
			facility["accessSec"] = access


## Route-choice estimate only: observed average (default 30 s) or car ETA, plus
## the share of round trips needed for people already queued or reserved.
func predicted_wait(shaft: Dictionary, floor_number: int, direction: int) -> float:
	return _predicted_wait_fast(shaft, floor_number, direction)


## predicted_wait with the same arithmetic but fewer string builds and lookups (route planning hot path).
func _predicted_wait_fast(shaft: Dictionary, floor_number: int, direction: int) -> float:
	var shaft_id := int(shaft.id)
	var observed := float(wait_estimates.get("%d:%d" % [shaft_id, direction], DEFAULT_WAIT_SEC))
	var floor_idx: int = sim.floor_index(floor_number)
	var eta: float = travel_ms_by_index(shaft, sim.floor_index(int(shaft.floor)), floor_idx) / 1000.0 + DOOR_OPEN_MS / 1000.0
	var queue: Array = sim.queues.get("%d:%d:%d" % [shaft_id, floor_number, direction], [])
	var reserved_map: Dictionary = shaft.get("reserved", {})
	var reserved := 0 if reserved_map.is_empty() else int(reserved_map.get("%d:%d" % [floor_number, direction], 0))
	var round_trip: float = 2.0 * travel_ms_by_index(shaft, sim.floor_index(int(shaft.bottom)), sim.floor_index(int(shaft.top))) / 1000.0 + shaft.stops.size() * 6.0
	var estimate: float = maxf(observed, eta) + float(queue.size() + reserved) / float(shaft.capacity) * round_trip
	return clampf(estimate, 5.0, 600.0)


## One reservation for the next elevator leg, so simultaneous planners spread over cars.
func reserve(person: Dictionary) -> void:
	release_reservation(person)
	for i in range(maxi(0, int(person.legIndex)), person.legs.size()):
		var leg: Dictionary = person.legs[i]
		if str(leg.type) != "ev":
			continue
		var shaft: Dictionary = sim.shafts.get(int(leg.ref), {})
		if shaft.is_empty():
			return
		var direction := signi(sim.floor_index(int(leg.to)) - sim.floor_index(int(leg.from)))
		var key := "%d:%d" % [int(leg.from), direction]
		if not shaft.has("reserved"):
			shaft["reserved"] = {}
		shaft.reserved[key] = int(shaft.reserved.get(key, 0)) + 1
		person["reservation"] = "%d:%s" % [int(shaft.id), key]
		return


func release_reservation(person: Dictionary) -> void:
	var tag := str(person.get("reservation", ""))
	if tag.is_empty():
		return
	person["reservation"] = ""
	var parts := tag.split(":")
	var shaft: Dictionary = sim.shafts.get(int(parts[0]), {})
	if shaft.is_empty() or not shaft.has("reserved"):
		return
	var key := "%s:%s" % [parts[1], parts[2]]
	var left := int(shaft.reserved.get(key, 0)) - 1
	if left <= 0:
		shaft.reserved.erase(key)
	else:
		shaft.reserved[key] = left


# ---------------------------------------------------------------- elevator motion

func travel_ms(shaft: Dictionary, from_floor: int, to_floor: int) -> int:
	return travel_ms_by_index(shaft, sim.floor_index(from_floor), sim.floor_index(to_floor))


func travel_ms_by_index(shaft: Dictionary, from_index: int, to_index: int) -> int:
	var d := absf(float(to_index - from_index)) * FLOOR_METERS
	if d <= 0.0:
		return 0
	var v := float(shaft.maxSpeed)
	var a := float(shaft.acceleration)
	var t := 0.0
	if d <= v * v / a:
		t = 2.0 * sqrt(d / a)
	else:
		t = 2.0 * v / a + (d - v * v / a) / v
	return int(round(t * 1000.0))


## Floor index (float) of the car at the given time, for rendering only.
func car_position(shaft: Dictionary, at_ms: float) -> float:
	var from_index := float(sim.floor_index(int(shaft.fromFloor)))
	if str(shaft.state) != "Moving":
		return float(sim.floor_index(int(shaft.floor)))
	var to_index := float(sim.floor_index(int(shaft.target)))
	var d := absf(to_index - from_index) * FLOOR_METERS
	var total := float(int(shaft.arriveMs) - int(shaft.departMs)) / 1000.0
	var t := clampf((at_ms - float(shaft.departMs)) / 1000.0, 0.0, total)
	var v := float(shaft.maxSpeed)
	var a := float(shaft.acceleration)
	var s := 0.0
	if d <= v * v / a:
		var half := total / 2.0
		s = 0.5 * a * t * t if t <= half else d - 0.5 * a * (total - t) * (total - t)
	else:
		var ta := v / a
		if t <= ta:
			s = 0.5 * a * t * t
		elif t <= total - ta:
			s = 0.5 * a * ta * ta + v * (t - ta)
		else:
			s = d - 0.5 * a * (total - t) * (total - t)
	return from_index + signf(to_index - from_index) * s / FLOOR_METERS


## Door gap fraction at a landing, for presentation only.
func door_open_fraction(shaft: Dictionary, floor_number: int, at_ms: float) -> float:
	if floor_number != int(shaft.get("floor", 0)):
		return 0.0
	match str(shaft.get("state", "")):
		"Opening":
			var opening_start_ms := float(shaft.get("arriveMs", at_ms))
			return clampf((at_ms - opening_start_ms) / float(DOOR_OPEN_MS), 0.0, 1.0)
		"Boarding":
			return 1.0
		"Closing":
			var closing_start_ms := float(shaft.get("departMs", at_ms))
			return 1.0 - clampf((at_ms - closing_start_ms) / float(DOOR_CLOSE_MS), 0.0, 1.0)
		_:
			return 0.0


static func queue_key(shaft_id: int, floor_number: int, direction: int) -> String:
	return "%d:%d:%d" % [shaft_id, floor_number, direction]


func join_queue(person: Dictionary, shaft_id: int, floor_number: int, dest_floor: int) -> void:
	release_reservation(person)
	var shaft: Dictionary = sim.shafts.get(shaft_id, {})
	if shaft.is_empty() or bool(shaft.get("powerRestricted", false)):
		sim.agents.replan(person)
		return
	var direction := signi(sim.floor_index(dest_floor) - sim.floor_index(floor_number))
	var key := queue_key(shaft_id, floor_number, direction)
	if not sim.queues.has(key):
		sim.queues[key] = []
	person["state"] = "Waiting"
	person["queueKey"] = key
	person["queueEnterMs"] = sim.time_ms
	person["lastAlternativeCheckMs"] = sim.time_ms
	person["longWaitWarned"] = false
	var queue: Array = sim.queues[key]
	if not queue.has(int(person.id)):
		queue.append(int(person.id))
	queue.sort_custom(_queue_entry_before)
	if str(shaft.state) == "Idle":
		_schedule(shaft, sim.time_ms)


func leave_queue(person: Dictionary) -> void:
	var key := str(person.get("queueKey", ""))
	if sim.queues.has(key):
		sim.queues[key].erase(int(person.id))
		if sim.queues[key].is_empty():
			sim.queues.erase(key)
	person["queueKey"] = ""


func has_pending_calls(shaft: Dictionary) -> bool:
	return not _hall_calls(shaft).is_empty()


func _schedule(shaft: Dictionary, at_ms: int) -> void:
	shaft["gen"] = int(shaft.gen) + 1
	sim.schedule(at_ms, sim.PRIORITY_CAR, int(shaft.id), "car", int(shaft.gen))


func on_car_event(shaft_id: int, generation: int, at_ms: int) -> void:
	if not sim.shafts.has(shaft_id):
		return
	var shaft: Dictionary = sim.shafts[shaft_id]
	if int(shaft.gen) != generation:
		return
	match str(shaft.state):
		"Moving":
			shaft["floor"] = int(shaft.target)
			shaft["fromFloor"] = int(shaft.target)
			shaft["state"] = "Opening"
			_schedule(shaft, at_ms + DOOR_OPEN_MS)
		"Opening":
			_plan_boarding(shaft, at_ms)
		"Boarding":
			_finish_boarding(shaft, at_ms)
		"Closing":
			shaft["departMs"] = at_ms
			if not shaft.pendingStops.is_empty() and shaft.passengers.is_empty():
				apply_stops(shaft, shaft.pendingStops)
				shaft["pendingStops"] = []
			_dispatch(shaft, at_ms)
		"Idle":
			_dispatch(shaft, at_ms)


func _dest_of(person_id: int) -> int:
	var person: Dictionary = sim.persons[person_id]
	return int(person.legs[int(person.legIndex)].to)


func _plan_boarding(shaft: Dictionary, at_ms: int) -> void:
	var floor_number := int(shaft.floor)
	var alight: Array = []
	var remaining: Array = []
	for person_id in shaft.passengers:
		if _dest_of(int(person_id)) == floor_number:
			alight.append(int(person_id))
		else:
			remaining.append(int(person_id))
	var direction := _decide_direction(shaft, remaining)
	shaft["dir"] = direction
	var board: Array = []
	var room := int(shaft.capacity) - remaining.size()
	if direction != 0 and shaft.stops.has(floor_number):
		var key := queue_key(int(shaft.id), floor_number, direction)
		var queue: Array = sim.queues.get(key, [])
		while room > 0 and not queue.is_empty():
			var person_id: int = queue.pop_front()
			board.append(person_id)
			sim.persons[person_id]["state"] = "Boarding"
			sim.persons[person_id]["lastQueueKey"] = key
			sim.persons[person_id]["queueKey"] = ""
			room -= 1
		if queue.is_empty():
			sim.queues.erase(key)
	shaft["passengers"] = remaining
	shaft["alighting"] = alight
	shaft["boarding"] = board
	shaft["state"] = "Boarding"
	_schedule(shaft, at_ms + maxi(MIN_DWELL_MS, PER_PERSON_MS * (alight.size() + board.size())))


func _finish_boarding(shaft: Dictionary, at_ms: int) -> void:
	for person_id in shaft.alighting:
		var passenger: Dictionary = sim.persons[int(person_id)]
		var queue_parts := str(passenger.get("lastQueueKey", "0:0:0")).split(":")
		var board_floor := int(queue_parts[1]) if queue_parts.size() == 3 else int(shaft.floor)
		var board_direction := int(queue_parts[2]) if queue_parts.size() == 3 else 0
		var trip_id := int(passenger.get("trafficTripId", 0))
		sim.agents.on_alight(int(person_id), shaft, at_ms)
		var transport_events: Array = sim.stats.get("transportEvents", [])
		transport_events.append([at_ms, int(shaft.id), int(person_id), trip_id, board_floor, board_direction])
		sim.stats["transportEvents"] = transport_events
	shaft["transported"] = int(shaft.transported) + shaft.alighting.size()
	sim.stats["transported"] = int(sim.stats.get("transported", 0)) + shaft.alighting.size()
	var events: Array = sim.stats.get("transportEvents", [])
	var cutoff := at_ms - SAMPLE_RETENTION_MS
	for index in range(events.size() - 1, -1, -1):
		if int(events[index][0]) < cutoff:
			events.remove_at(index)
		else:
			break
	sim.stats["transportEvents"] = events
	for person_id in shaft.boarding:
		shaft.passengers.append(int(person_id))
		sim.agents.on_board(int(person_id), shaft, at_ms)
	shaft["alighting"] = []
	shaft["boarding"] = []
	shaft["state"] = "Closing"
	shaft["departMs"] = at_ms
	_schedule(shaft, at_ms + DOOR_CLOSE_MS)


func record_wait(shaft: Dictionary, person: Dictionary, at_ms: int) -> void:
	var waited := at_ms - int(person.get("queueEnterMs", at_ms)) + int(person.get("queueWaitCarryMs", 0))
	var key_parts := str(person.get("lastQueueKey", "0:0:0")).split(":")
	var samples: Array = sim.stats.waitSamples
	samples.append([at_ms, int(shaft.id), int(key_parts[2]) if key_parts.size() == 3 else 0, int(shaft.floor), waited])
	while not samples.is_empty() and at_ms - int(samples[0][0]) > SAMPLE_RETENTION_MS:
		samples.pop_front()
	sim.stats.dayWaits.append(waited)
	sim.economy.on_wait(waited)
	person["queueWaitCarryMs"] = 0


func record_censored_wait(shaft_id: int, person: Dictionary, at_ms: int, reason: String) -> void:
	var waited := maxi(0, at_ms - int(person.get("queueEnterMs", at_ms)))
	var key_parts := str(person.get("queueKey", person.get("lastQueueKey", "0:0:0"))).split(":")
	var direction := int(key_parts[2]) if key_parts.size() == 3 else 0
	var samples: Array = sim.stats.get("censoredWaits", [])
	samples.append([at_ms, shaft_id, direction, int(person.get("floor", 0)), waited, reason])
	while not samples.is_empty() and at_ms - int(samples[0][0]) > SAMPLE_RETENTION_MS:
		samples.pop_front()
	sim.stats["censoredWaits"] = samples


func _decide_direction(shaft: Dictionary, remaining: Array) -> int:
	var floor_number := int(shaft.floor)
	var current: int = sim.floor_index(floor_number)
	var direction := int(shaft.dir)
	if not remaining.is_empty():
		var toward := 0
		for person_id in remaining:
			var d := signi(sim.floor_index(_dest_of(int(person_id))) - current)
			if d == direction:
				return direction
			toward = d
		return toward
	var up_waiting: bool = sim.queues.has(queue_key(int(shaft.id), floor_number, 1))
	var down_waiting: bool = sim.queues.has(queue_key(int(shaft.id), floor_number, -1))
	if direction != 0:
		if sim.queues.has(queue_key(int(shaft.id), floor_number, direction)):
			return direction
		if _hall_ahead(shaft, current, direction):
			return direction
		if sim.queues.has(queue_key(int(shaft.id), floor_number, -direction)):
			return -direction
		return -direction if _hall_ahead(shaft, current, -direction) else 0
	if up_waiting:
		return 1
	if down_waiting:
		return -1
	return 0


func _hall_calls(shaft: Dictionary) -> Array:
	var list: Array = []
	var prefix := "%d:" % int(shaft.id)
	var keys: Array = sim.queues.keys()
	keys.sort()
	for key in keys:
		if not str(key).begins_with(prefix) or sim.queues[key].is_empty():
			continue
		var parts := str(key).split(":")
		var floor_number := int(parts[1])
		if not shaft.stops.has(floor_number):
			continue
		var head: Dictionary = sim.persons[int(sim.queues[key][0])]
		list.append({"floor": floor_number, "index": sim.floor_index(floor_number), "dir": int(parts[2]), "since": int(head.get("queueEnterMs", 0))})
	return list


func _hall_ahead(shaft: Dictionary, current: int, direction: int) -> bool:
	for call in _hall_calls(shaft):
		if (int(call.index) - current) * direction > 0:
			return true
	return false


func _dispatch(shaft: Dictionary, at_ms: int) -> void:
	if bool(shaft.get("powerRestricted", false)) and shaft.passengers.is_empty() and not has_pending_calls(shaft):
		shaft["state"] = "Suspended"
		shaft["dir"] = 0
		return
	var target := _choose_target(shaft)
	if target.is_empty():
		shaft["state"] = "Idle"
		if shaft.passengers.is_empty():
			shaft["dir"] = 0
		return
	shaft["dir"] = int(target.dir)
	if int(target.floor) == int(shaft.floor):
		shaft["state"] = "Opening"
		shaft["arriveMs"] = at_ms
		_schedule(shaft, at_ms + DOOR_OPEN_MS)
		return
	shaft["state"] = "Moving"
	shaft["fromFloor"] = int(shaft.floor)
	shaft["target"] = int(target.floor)
	shaft["departMs"] = at_ms
	shaft["arriveMs"] = at_ms + travel_ms(shaft, int(shaft.floor), int(target.floor))
	var load_segments: Array = sim.stats.get("rideLoadSegments", [])
	load_segments.append([at_ms, int(shaft.arriveMs), int(shaft.id), shaft.passengers.size(), int(shaft.capacity)])
	var load_cutoff := at_ms - SAMPLE_RETENTION_MS
	for index in range(load_segments.size() - 1, -1, -1):
		if int(load_segments[index][1]) < load_cutoff:
			load_segments.remove_at(index)
		else:
			break
	sim.stats["rideLoadSegments"] = load_segments
	_schedule(shaft, int(shaft.arriveMs))


func _choose_target(shaft: Dictionary) -> Dictionary:
	var current: int = sim.floor_index(int(shaft.floor))
	var room: int = int(shaft.capacity) - shaft.passengers.size()
	var car_calls: Array = []
	for person_id in shaft.passengers:
		var dest := _dest_of(int(person_id))
		if not car_calls.has(dest):
			car_calls.append(dest)
	var hall := _hall_calls(shaft)
	var direction := int(shaft.dir)
	if direction == 0:
		if not car_calls.is_empty():
			direction = signi(sim.floor_index(int(car_calls[0])) - current)
		else:
			if hall.is_empty():
				return {}
			var earliest: Dictionary = {}
			for call in hall:
				if earliest.is_empty() or _call_before(call, earliest, current):
					earliest = call
			if int(earliest.index) == current:
				return {"floor": int(earliest.floor), "dir": int(earliest.dir)}
			return {"floor": int(earliest.floor), "dir": signi(int(earliest.index) - current)}
	for attempt in 2:
		var nearest: Dictionary = {}
		var nearest_distance := 1 << 30
		for dest in car_calls:
			var delta: int = (sim.floor_index(int(dest)) - current) * direction
			if delta > 0 and delta < nearest_distance:
				nearest_distance = delta
				nearest = {"floor": int(dest), "dir": direction}
		if room > 0:
			for call in hall:
				var delta: int = (int(call.index) - current) * direction
				if int(call.dir) == direction and delta > 0 and delta < nearest_distance:
					nearest_distance = delta
					nearest = {"floor": int(call.floor), "dir": direction}
		if not nearest.is_empty():
			return nearest
		if car_calls.is_empty():
			var farthest: Dictionary = {}
			var farthest_distance := 0
			for call in hall:
				var delta: int = (int(call.index) - current) * direction
				if int(call.dir) == -direction and delta > farthest_distance:
					farthest_distance = delta
					farthest = {"floor": int(call.floor), "dir": direction}
			if not farthest.is_empty():
				return farthest
			if room > 0:
				for call in hall:
					if int(call.index) == current and int(call.dir) == direction:
						return {"floor": int(call.floor), "dir": direction}
		direction = -direction
	return {}


func _call_before(a: Dictionary, b: Dictionary, current: int) -> bool:
	if int(a.since) != int(b.since):
		return int(a.since) < int(b.since)
	var da := absi(int(a.index) - current)
	var db := absi(int(b.index) - current)
	if da != db:
		return da < db
	return int(a.index) < int(b.index)


func apply_stops(shaft: Dictionary, stops: Array) -> void:
	shaft["stops"] = stops.duplicate()
	var stranded: Array = []
	var prefix := "%d:" % int(shaft.id)
	for key in sim.queues.keys():
		if not str(key).begins_with(prefix):
			continue
		var floor_number := int(str(key).split(":")[1])
		if not stops.has(floor_number):
			for person_id in sim.queues[key]:
				stranded.append(int(person_id))
			sim.queues.erase(key)
	mark_dirty()
	for person_id in stranded:
		var person: Dictionary = sim.persons[person_id]
		person["queueKey"] = ""
		sim.agents.replan(person)


# ---------------------------------------------------------------- analysis

func shaft_stats(shaft_id: int) -> Dictionary:
	# waitSamples are appended in time order (record_wait also trims from the front on that basis), so read
	# backwards only as far as the window plus a safety margin, then restore the original order so averages
	# are summed exactly as before.
	var waits: Array = []
	var samples: Array = sim.stats.get("waitSamples", [])
	var index := samples.size() - 1
	while index >= 0:
		var sample: Array = samples[index]
		var age: int = sim.time_ms - int(sample[0])
		if age > WINDOW_MS + WINDOW_SCAN_MARGIN_MS:
			break
		if int(sample[1]) == shaft_id and age <= WINDOW_MS:
			waits.append(int(sample[4]))
		index -= 1
	waits.reverse()
	var current_max := 0
	var waiting := 0
	var per_floor := {}
	var prefix := "%d:" % shaft_id
	for key in sim.queues:
		if not str(key).begins_with(prefix):
			continue
		var parts := str(key).split(":")
		var floor_number := int(parts[1])
		var entry: Dictionary = per_floor.get(floor_number, {"up": 0, "down": 0})
		entry["up" if int(parts[2]) > 0 else "down"] = sim.queues[key].size()
		per_floor[floor_number] = entry
		for person_id in sim.queues[key]:
			waiting += 1
			current_max = maxi(current_max, sim.time_ms - int(sim.persons[int(person_id)].get("queueEnterMs", sim.time_ms)))
	return {"samples": waits.size(), "averageSec": average_sec(waits), "p95Sec": p95_sec(waits), "waiting": waiting, "currentMaxSec": current_max / 1000.0, "perFloor": per_floor}


## Cheap subset of shaft_stats for the per-step congestion-recovery check: the same averageSec and
## currentMaxSec values (integer sums, so identical results) without the p95 sort, per-floor table or key splits.
func shaft_recovery_stats(shaft_id: int) -> Dictionary:
	var total := 0
	var count := 0
	var samples: Array = sim.stats.get("waitSamples", [])
	var index := samples.size() - 1
	while index >= 0:
		var sample: Array = samples[index]
		var age: int = sim.time_ms - int(sample[0])
		if age > WINDOW_MS + WINDOW_SCAN_MARGIN_MS:
			break
		if int(sample[1]) == shaft_id and age <= WINDOW_MS:
			total += int(sample[4])
			count += 1
		index -= 1
	var current_max := 0
	var prefix := "%d:" % shaft_id
	for key in sim.queues:
		if not str(key).begins_with(prefix):
			continue
		for person_id in sim.queues[key]:
			current_max = maxi(current_max, sim.time_ms - int(sim.persons[int(person_id)].get("queueEnterMs", sim.time_ms)))
	return {"averageSec": -1.0 if count == 0 else float(total) / count / 1000.0, "currentMaxSec": current_max / 1000.0}


static func average_sec(waits: Array) -> float:
	if waits.is_empty():
		return -1.0
	var total := 0
	for value in waits:
		total += int(value)
	return float(total) / waits.size() / 1000.0


static func max_sec(waits: Array) -> float:
	if waits.is_empty():
		return -1.0
	var maximum := 0
	for value in waits:
		maximum = maxi(maximum, int(value))
	return float(maximum) / 1000.0


## Nearest-rank P95. Returns -1 when there are no samples.
static func p95_sec(waits: Array) -> float:
	if waits.is_empty():
		return -1.0
	var sorted := waits.duplicate()
	sorted.sort()
	var rank := int(ceil(0.95 * sorted.size()))
	return float(sorted[clampi(rank - 1, 0, sorted.size() - 1)]) / 1000.0
