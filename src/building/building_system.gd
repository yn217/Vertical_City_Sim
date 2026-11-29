extends RefCounted
## Structure/occupancy validation and commits. validate() never mutates state.

const FLOOR_COST_YEN: int = 100_000
const BASEMENT_FLOOR_COST_YEN: int = 200_000
const STAIRS_COST_YEN: int = 300_000
const ELEVATOR_BASE_COST_YEN: int = 3_500_000
const ELEVATOR_PER_FLOOR_YEN: int = 200_000
const ELEVATOR_BASE_BUILD_MS: int = 3_600_000
const ELEVATOR_PER_FLOOR_BUILD_MS: int = 600_000
const ELEVATOR_CAPACITY: int = 12
const ELEVATOR_MAX_STOPS: int = 25
const TERMINATION_RENT_DAYS: int = 2

var sim


func _init(simulation) -> void:
	sim = simulation


func _fail(reason: String, affected: Array = []) -> Dictionary:
	return {"ok": false, "reason": reason, "affected": affected, "cost": 0, "warnings": []}


func _ok(cost: int, extra: Dictionary = {}) -> Dictionary:
	var result := {"ok": true, "reason": "", "cost": cost, "warnings": [], "affected": []}
	for key in extra:
		result[key] = extra[key]
	return result


func validate(kind: String, p: Dictionary) -> Dictionary:
	match kind:
		"BuildFloor":
			return _validate_build_floor(p)
		"RemoveFloor":
			return _validate_remove_floor(p)
		"PlaceFacility":
			return _validate_place_facility(p)
		"CloseFacility":
			return _validate_close_facility(p)
		"OpenFacility":
			return _validate_open_facility(p)
		"RemoveFacility":
			return _validate_remove_facility(p)
		"BuildStairs":
			return _validate_build_stairs(p)
		"BuildElevator":
			return _validate_build_elevator(p)
		"ExtendShaft":
			return _validate_extend_shaft(p)
		"SetStops":
			return _validate_set_stops(p)
		"RemoveTransport":
			return _validate_remove_transport(p)
		"SetRent":
			return _validate_set_rent(p)
	return _fail("UNKNOWN_COMMAND")


func commit(kind: String, p: Dictionary, v: Dictionary) -> Dictionary:
	match kind:
		"BuildFloor":
			return _commit_build_floor(p, v)
		"RemoveFloor":
			return _commit_remove_floor(p, v)
		"PlaceFacility":
			return _commit_place_facility(p, v)
		"CloseFacility":
			return _commit_close_facility(p, v)
		"OpenFacility":
			return _commit_open_facility(p, v)
		"RemoveFacility":
			return _commit_remove_facility(p, v)
		"BuildStairs":
			return _commit_build_stairs(p, v)
		"BuildElevator":
			return _commit_build_elevator(p, v)
		"ExtendShaft":
			return _commit_extend_shaft(p, v)
		"SetStops":
			return _commit_set_stops(p, v)
		"RemoveTransport":
			return _commit_remove_transport(p, v)
		"SetRent":
			var facility: Dictionary = sim.facilities[int(p.facilityId)]
			facility["rentSetting"] = int(p.rentYenPerDay)
			return {"affectedIds": [int(p.facilityId)]}
	return {"affectedIds": []}


func _can_afford(cost: int) -> bool:
	return sim.has_unlimited_cash() or sim.cash >= cost


func _scaled_cost(base_cost: int) -> int:
	return int(round(float(base_cost) * float(sim.scenario.get("constructionCostMultiplier", 1.0))))


func floor_in_limits(floor_number: int) -> bool:
	return floor_number != 0 and floor_number >= sim.min_floor and floor_number <= sim.max_floor


func support_floor(floor_number: int) -> int:
	if floor_number == 1:
		return 0
	if floor_number == -1:
		return 1
	return floor_number - 1 if floor_number > 1 else floor_number + 1


func facility_floors(facility: Dictionary) -> Array:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var list: Array = []
	var base: int = sim.floor_index(int(facility.floor))
	for k in int(definition.heightFloors):
		list.append(sim.floor_from_index(base + k))
	return list


func facility_width(facility: Dictionary) -> int:
	return int(sim.definitions[str(facility.definitionId)].widthCells)


## Returns the stable id of whatever structure occupies the cell, or 0.
func structure_at(floor_number: int, cell: int, include_stairs: bool = true) -> int:
	for facility in sim.facilities.values():
		if cell >= int(facility.x) and cell < int(facility.x) + facility_width(facility) and facility_floors(facility).has(floor_number):
			return int(facility.id)
	if include_stairs:
		for stair in sim.stairs.values():
			if int(stair.x) == cell and (int(stair.lower) == floor_number or int(stair.upper) == floor_number):
				return int(stair.id)
	for shaft in sim.shafts.values():
		if cell >= int(shaft.x) and cell < int(shaft.x) + 2 and shaft_spans(shaft, floor_number):
			return int(shaft.id)
	return 0


func shaft_spans(shaft: Dictionary, floor_number: int) -> bool:
	var bottom := int(shaft.get("pendingBottom", shaft.bottom)) if int(shaft.get("extensionRemainingMs", 0)) > 0 else int(shaft.bottom)
	var top := int(shaft.get("pendingTop", shaft.top)) if int(shaft.get("extensionRemainingMs", 0)) > 0 else int(shaft.top)
	return floor_number != 0 and bottom <= floor_number and floor_number <= top


func _cells_from(p: Dictionary) -> Array:
	var a := int(p.get("xStart", 0))
	var b := int(p.get("xEnd", a))
	var cells: Array = []
	for cell in range(mini(a, b), maxi(a, b) + 1):
		cells.append(cell)
	return cells


# ---------------------------------------------------------------- floors

func _validate_build_floor(p: Dictionary) -> Dictionary:
	var floor_number := int(p.get("floor", 1))
	if not floor_in_limits(floor_number):
		return _fail("OUT_OF_BOUNDS")
	var cells := _cells_from(p)
	var support := support_floor(floor_number)
	for cell in cells:
		if cell < 0 or cell >= sim.width:
			return _fail("OUT_OF_BOUNDS")
		if sim.has_floor(floor_number, cell):
			return _fail("OCCUPIED")
		if support != 0 and not sim.has_floor(support, cell):
			return _fail("NO_SUPPORT")
		# Rooftop-only facilities (solar, roof garden) must keep open sky above them.
		if floor_number > 1 and _roof_facility_at(floor_number - 1, cell):
			return _fail("ROOF_FACILITY_BELOW")
	var unit := BASEMENT_FLOOR_COST_YEN if floor_number < 0 else FLOOR_COST_YEN
	var cost: int = _scaled_cost(unit * cells.size())
	if not _can_afford(cost):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(cost, {"cells": cells})


func _commit_build_floor(p: Dictionary, v: Dictionary) -> Dictionary:
	var floor_number := int(p.floor)
	var row: Array = sim.floor_row(floor_number, true)
	var ids: Array = []
	for cell in v.cells:
		var id: int = sim.take_id("floor")
		row[cell] = id
		ids.append(id)
	sim.add_ledger("construction", -int(v.cost), 0, "floor %dF x%d" % [floor_number, v.cells.size()])
	sim.transport.mark_dirty()
	return {"affectedIds": ids}


func _validate_remove_floor(p: Dictionary) -> Dictionary:
	var floor_number := int(p.get("floor", 1))
	if not floor_in_limits(floor_number):
		return _fail("OUT_OF_BOUNDS")
	var cells := _cells_from(p)
	var removed := {}
	for cell in cells:
		if not sim.has_floor(floor_number, cell):
			return _fail("OUT_OF_BOUNDS")
		var occupant := structure_at(floor_number, cell)
		if occupant != 0:
			return _fail("DEPENDENT_STRUCTURE", [occupant])
		if sim.entrance.floor == floor_number and (cell == int(sim.entrance.x) or cell == int(sim.entrance.x) - 1):
			return _fail("DEPENDENT_STRUCTURE")
		for dependent in _dependent_floors(floor_number):
			if sim.has_floor(dependent, cell):
				return _fail("DEPENDENT_STRUCTURE")
		removed[cell] = true
	var isolation: Array = sim.transport.isolation_check({"removedCells": {floor_number: removed}})
	if not isolation.is_empty():
		return _fail("WOULD_ISOLATE", isolation)
	return _ok(0, {"cells": cells})


func _dependent_floors(floor_number: int) -> Array:
	if floor_number == 1:
		return [2, -1]
	return [floor_number + 1] if floor_number > 1 else [floor_number - 1]


func _commit_remove_floor(p: Dictionary, v: Dictionary) -> Dictionary:
	var row: Array = sim.floors[int(p.floor)]
	var ids: Array = []
	for cell in v.cells:
		ids.append(int(row[cell]))
		row[cell] = 0
	sim.transport.mark_dirty()
	return {"affectedIds": ids}


# ---------------------------------------------------------------- facilities

func _validate_place_facility(p: Dictionary) -> Dictionary:
	var definition_id := str(p.get("definitionId", ""))
	if not sim.definitions.has(definition_id):
		return _fail("UNKNOWN_FACILITY")
	var definition: Dictionary = sim.definitions[definition_id]
	if str(definition.lifecycleKind) == "transport":
		return _fail("USE_TRANSPORT_COMMAND")
	if sim.rank < int(definition.unlockRank) and not sim.all_unlocked:
		return _fail("RANK_LOCKED")
	var floor_number := int(p.get("floor", 1))
	var x := int(p.get("x", 0))
	var w := int(definition.widthCells)
	if x < 0 or x + w > sim.width:
		return _fail("OUT_OF_BOUNDS")
	var base: int = sim.floor_index(floor_number)
	for k in int(definition.heightFloors):
		var f: int = sim.floor_from_index(base + k)
		if not floor_in_limits(f):
			return _fail("OUT_OF_BOUNDS")
		for cell in range(x, x + w):
			if not sim.has_floor(f, cell):
				return _fail("NO_SUPPORT")
			var occupant := structure_at(f, cell)
			if occupant != 0:
				return _fail("OCCUPIED", [occupant])
	if bool(definition.get("roofOnly", false)):
		# FACILITY_EXPANSION_SPEC: roof garden / solar only on the roof (above ground, no storey above the span).
		var top_floor: int = sim.floor_from_index(base + int(definition.heightFloors) - 1)
		if floor_number < 1:
			return _fail("ROOF_ONLY")
		for cell in range(x, x + w):
			if sim.has_floor(top_floor + 1, cell):
				return _fail("ROOF_ONLY")
	if bool(definition.get("undergroundOnly", false)):
		# FACILITY_EXPANSION_SPEC: parking and subway connection are underground (B1..B5).
		var lowest: int = sim.floor_from_index(base)
		var highest: int = sim.floor_from_index(base + int(definition.heightFloors) - 1)
		if highest >= 1 or lowest < -5:
			return _fail("UNDERGROUND_ONLY")
	if bool(definition.get("lotEdge", false)):
		# Subway connection sits on the lot's external boundary (left or right edge cell).
		if x != 0 and x + w != int(sim.width):
			return _fail("LOT_EDGE_ONLY")
	var cost := _scaled_cost(int(definition.buildCostYen))
	if not _can_afford(cost):
		return _fail("INSUFFICIENT_FUNDS")
	var result := _ok(cost)
	var entry_x := float(x) + float(definition.entrances[0].xOffsetCells) if not definition.entrances.is_empty() else float(x) + w / 2.0
	if not sim.transport.is_reachable(floor_number, entry_x):
		result.warnings.append("WARN_ACCESS_MISSING")
	return result


func _commit_place_facility(p: Dictionary, v: Dictionary) -> Dictionary:
	var definition: Dictionary = sim.definitions[str(p.definitionId)]
	var id: int = sim.take_id("facility")
	var duration := int(definition.buildDurationMs)
	sim.touch_facilities()
	sim.facilities[id] = {
		"id": id,
		"definitionId": str(p.definitionId),
		"x": int(p.x),
		"floor": int(p.floor),
		"state": "Constructing",
		"remainingMs": duration,
		"completedAtMs": -1,
		"contractId": 0,
		"rentSetting": int(definition.baseRentYenPerDay),
		"inUse": 0,
		"present": 0,
		"queue": [],
		"samples": [],
		"accessSec": -1.0,
		"lowDays": 0,
	}
	sim.add_ledger("construction", -int(v.cost), id, str(p.definitionId))
	if duration == 0:
		_complete_facility(sim.facilities[id])
	return {"affectedIds": [id], "completesAtMs": sim.time_ms + duration}


func _validate_close_facility(p: Dictionary) -> Dictionary:
	var id := int(p.get("facilityId", 0))
	if not sim.facilities.has(id):
		return _fail("NOT_FOUND")
	var facility: Dictionary = sim.facilities[id]
	if str(facility.state) == "Closed":
		return _fail("ALREADY_CLOSED", [id])
	if str(facility.state) in ["Closing", "Constructing"]:
		return _fail("INVALID_FACILITY_STATE", [id])
	var fee := 0
	var contract_id := int(facility.get("contractId", 0))
	if contract_id != 0 and sim.contracts.has(contract_id):
		fee = int(sim.contracts[contract_id].rent) * TERMINATION_RENT_DAYS
		if not bool(p.get("confirmTermination", false)):
			return _fail("CONTRACT_ACTIVE", [id])
	if not _can_afford(fee):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(fee, {"terminationFee": fee})


func _commit_close_facility(p: Dictionary, v: Dictionary) -> Dictionary:
	var id := int(p.facilityId)
	var facility: Dictionary = sim.facilities[id]
	var contract_id := int(facility.get("contractId", 0))
	if contract_id != 0:
		if int(v.terminationFee) > 0:
			sim.add_ledger("termination", -int(v.terminationFee), id)
		sim.economy.end_contract(contract_id, "terminated")
	sim.hotel_system.on_room_closing(id)
	facility["state"] = "Closing"
	sim.touch_facilities()
	facility["closeOnEmpty"] = true
	sim.agents.on_facility_closing(id)
	if _facility_empty(id):
		facility["state"] = "Closed"
		sim.touch_facilities()
		facility["closeOnEmpty"] = false
		sim.notify("info", "FACILITY_CLOSED", "施設を閉鎖しました。", {"facilityId": id, "floor": int(facility.floor), "x": int(facility.x)})
	return {"affectedIds": [id], "closed": str(facility.state) == "Closed"}


func _validate_open_facility(p: Dictionary) -> Dictionary:
	var id := int(p.get("facilityId", 0))
	if not sim.facilities.has(id):
		return _fail("NOT_FOUND")
	var facility: Dictionary = sim.facilities[id]
	if str(facility.state) != "Closed":
		return _fail("INVALID_FACILITY_STATE", [id])
	if not sim.transport.is_reachable(facility_entrance_floor(facility), facility_entrance_x(facility)):
		return _fail("ACCESS_MISSING", [id])
	return _ok(0, {"facilityId": id})


func _commit_open_facility(_p: Dictionary, v: Dictionary) -> Dictionary:
	var id := int(v.facilityId)
	var facility: Dictionary = sim.facilities[id]
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	facility["state"] = "Vacant" if str(definition.lifecycleKind) == "rental" else "Operating"
	if str(facility.get("roomState", "")) == "Offline":
		facility.erase("roomState")
	sim.touch_facilities()
	var route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), facility_entrance_floor(facility), facility_entrance_x(facility))
	facility["accessSec"] = float(route.get("cost", -1.0)) if bool(route.get("ok", false)) else -1.0
	sim.touch_facilities()
	sim.notify("info", "FACILITY_OPENED", "%sを再開しました。" % definition.get("name", "施設"), {"facilityId": id, "floor": int(facility.floor), "x": int(facility.x)})
	return {"affectedIds": [id]}


func _validate_remove_facility(p: Dictionary) -> Dictionary:
	var id := int(p.get("facilityId", 0))
	if not sim.facilities.has(id):
		return _fail("NOT_FOUND")
	var facility: Dictionary = sim.facilities[id]
	if str(facility.state) == "Closing":
		return _fail("ALREADY_CLOSING", [id])
	var fee := 0
	var contract_id := int(facility.get("contractId", 0))
	if contract_id != 0:
		fee = int(sim.contracts[contract_id].rent) * TERMINATION_RENT_DAYS
		if not bool(p.get("confirmTermination", false)):
			return _fail("CONTRACT_ACTIVE", [id])
	if not _can_afford(fee):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(fee, {"terminationFee": fee})


func _commit_remove_facility(p: Dictionary, v: Dictionary) -> Dictionary:
	var id := int(p.facilityId)
	var facility: Dictionary = sim.facilities[id]
	if int(v.terminationFee) > 0:
		sim.add_ledger("termination", -int(v.terminationFee), id)
	if int(facility.get("contractId", 0)) != 0:
		sim.economy.end_contract(int(facility.contractId), "terminated")
	if str(facility.state) == "Constructing":
		_erase_facility(id)
		return {"affectedIds": [id], "removed": true}
	sim.hotel_system.on_room_closing(id)
	facility["state"] = "Closing"
	sim.touch_facilities()
	sim.agents.on_facility_closing(id)
	if _facility_empty(id):
		_erase_facility(id)
		return {"affectedIds": [id], "removed": true}
	return {"affectedIds": [id], "removed": false}


func _facility_empty(id: int) -> bool:
	var facility: Dictionary = sim.facilities[id]
	if int(facility.present) > 0 or not facility.queue.is_empty():
		return false
	for person in sim.persons.values():
		if int(person.get("targetFacility", 0)) == id and str(person.state) in ["Using", "ShopQueue", "AtWork", "Home"]:
			return false
	return true


func _erase_facility(id: int) -> void:
	sim.hotel_system.on_facility_erased(id)
	var facility: Dictionary = sim.facilities[id]
	var target := {"facilityId": id, "floor": int(facility.floor), "x": int(facility.x)}
	sim.facilities.erase(id)
	sim.touch_facilities()
	sim.notify("info", "FACILITY_REMOVED", "施設を撤去しました。", target)


func _complete_facility(facility: Dictionary) -> void:
	facility["remainingMs"] = 0
	facility["completedAtMs"] = sim.time_ms
	facility["state"] = "BlockedAccess"
	sim.touch_facilities()
	refresh_facility_access(facility)
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	sim.notify("info", "CONSTRUCTION_DONE", "%s（%dF）の工事が完了しました。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})


func facility_entrance_x(facility: Dictionary) -> float:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if definition.entrances.is_empty():
		return float(facility.x) + float(definition.widthCells) / 2.0
	return float(int(facility.x)) + float(definition.entrances[0].xOffsetCells)


func facility_entrance_floor(facility: Dictionary) -> int:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var offset := int(definition.entrances[0].floorOffset) if not definition.entrances.is_empty() else 0
	return sim.floor_from_index(sim.floor_index(int(facility.floor)) + offset)


## BlockedAccess <-> Vacant/Operating transitions after any topology change.
func refresh_facility_access(facility: Dictionary) -> void:
	var state := str(facility.state)
	if state in ["Constructing", "Closing", "Closed"]:
		return
	var reachable: bool = sim.transport.is_reachable(facility_entrance_floor(facility), facility_entrance_x(facility))
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if not reachable:
		if state != "BlockedAccess":
			facility["state"] = "BlockedAccess"
			sim.touch_facilities()
			sim.notify("warning", "ACCESS_LOST", "%s（%dF）へ到達できません。階段かEVで接続してください。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})
		return
	if state == "BlockedAccess":
		if str(definition.lifecycleKind) == "rental":
			facility["state"] = "Operating" if int(facility.contractId) != 0 else "Vacant"
			sim.touch_facilities()
		else:
			facility["state"] = "Operating"
			sim.touch_facilities()


var _transition_epoch := -1
var _transition_ids: Array = []


func advance() -> void:
	var finished: Array = []
	# Only Constructing / Closing facilities have work here. The id list is rebuilt (in facilities order)
	# whenever sim.facility_epoch changes, i.e. after any add/remove/state change.
	if _transition_epoch != sim.facility_epoch:
		_transition_ids.clear()
		for candidate in sim.facilities.values():
			var candidate_state: Variant = candidate.state
			if candidate_state == "Constructing" or candidate_state == "Closing":
				_transition_ids.append(candidate.id)
		_transition_epoch = sim.facility_epoch
	for facility_id in _transition_ids.duplicate():
		var facility: Dictionary = sim.facilities.get(facility_id, {})
		if facility.is_empty():
			continue
		var raw_state: Variant = facility.state
		if raw_state != "Constructing" and raw_state != "Closing":
			continue
		var state := str(raw_state)
		if state == "Constructing":
			facility["remainingMs"] = maxi(0, int(facility.remainingMs) - sim.STEP_MS)
			if int(facility.remainingMs) == 0:
				_complete_facility(facility)
		elif state == "Closing" and _facility_empty(int(facility.id)):
			finished.append(int(facility.id))
	for id in finished:
		var facility: Dictionary = sim.facilities[id]
		if bool(facility.get("closeOnEmpty", false)):
			facility["state"] = "Closed"
			sim.touch_facilities()
			facility["closeOnEmpty"] = false
			sim.notify("info", "FACILITY_CLOSED", "施設を閉鎖しました。", {"facilityId": id, "floor": int(facility.floor), "x": int(facility.x)})
		else:
			_erase_facility(id)
	for shaft in sim.shafts.values():
		if str(shaft.lifecycle) == "Constructing":
			shaft["remainingMs"] = maxi(0, int(shaft.remainingMs) - sim.STEP_MS)
			if int(shaft.remainingMs) == 0:
				shaft["lifecycle"] = "Operating"
				shaft["completedAtMs"] = sim.time_ms
				sim.transport.mark_dirty()
				sim.notify("info", "ELEVATOR_DONE", "一般EV #%d が運行を開始しました。" % int(shaft.id), {"shaftId": int(shaft.id)})
		elif int(shaft.get("extensionRemainingMs", 0)) > 0:
			shaft["extensionRemainingMs"] = maxi(0, int(shaft.extensionRemainingMs) - sim.STEP_MS)
			if int(shaft.extensionRemainingMs) == 0:
				shaft["bottom"] = int(shaft.pendingBottom)
				shaft["top"] = int(shaft.pendingTop)
				shaft["stops"] = shaft.extensionStops.duplicate()
				shaft.erase("pendingBottom")
				shaft.erase("pendingTop")
				shaft.erase("extensionStops")
				sim.transport.mark_dirty()
				sim.notify("info", "ELEVATOR_EXTENDED", "一般EV #%d のシャフト延長が完了しました。" % int(shaft.id), {"shaftId": int(shaft.id)})
	for stair in sim.stairs.values():
		if str(stair.get("lifecycle", "Operating")) != "Constructing":
			continue
		stair["remainingMs"] = maxi(0, int(stair.get("remainingMs", 0)) - sim.STEP_MS)
		if int(stair.remainingMs) == 0:
			stair["lifecycle"] = "Operating"
			sim.transport.mark_dirty()


# ---------------------------------------------------------------- transport

func _validate_build_stairs(p: Dictionary) -> Dictionary:
	var lower := int(p.get("lowerFloor", 1))
	var upper: int = sim.floor_from_index(sim.floor_index(lower) + 1)
	var x := int(p.get("x", 0))
	if not floor_in_limits(lower) or not floor_in_limits(upper) or x < 0 or x >= sim.width:
		return _fail("OUT_OF_BOUNDS")
	for f in [lower, upper]:
		if not sim.has_floor(f, x):
			return _fail("NO_SUPPORT")
		var occupant := structure_at(f, x)
		if occupant != 0:
			return _fail("OCCUPIED", [occupant])
	var stairs_definition: Dictionary = sim.definitions.get("stairs", {})
	var cost := _scaled_cost(int(stairs_definition.get("baseCostYen", STAIRS_COST_YEN)))
	if not _can_afford(cost):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(cost, {"upper": upper})


func _commit_build_stairs(p: Dictionary, v: Dictionary) -> Dictionary:
	var id: int = sim.take_id("transport")
	var stairs_definition: Dictionary = sim.definitions.get("stairs", {})
	sim.stairs[id] = {"id": id, "x": int(p.x), "lower": int(p.lowerFloor), "upper": int(v.upper), "queue": [], "admissionCredit": 0.0, "lifecycle": "Constructing", "remainingMs": int(stairs_definition.get("baseBuildDurationMs", 1_800_000))}
	sim.add_ledger("construction", -int(v.cost), 0, "stairs")
	sim.transport.mark_dirty()
	return {"affectedIds": [id]}


func _validate_build_elevator(p: Dictionary) -> Dictionary:
	var bottom := mini(int(p.get("minFloor", 1)), int(p.get("maxFloor", 2)))
	var top := maxi(int(p.get("minFloor", 1)), int(p.get("maxFloor", 2)))
	var x := int(p.get("x", 0))
	if not floor_in_limits(bottom) or not floor_in_limits(top) or bottom == top or x < 0 or x + 2 > sim.width:
		return _fail("OUT_OF_BOUNDS")
	var span: Array = []
	for index in range(sim.floor_index(bottom), sim.floor_index(top) + 1):
		span.append(sim.floor_from_index(index))
	for f in span:
		for cell in [x, x + 1]:
			if not sim.has_floor(f, cell):
				return _fail("NO_SUPPORT")
			var occupant := structure_at(f, cell)
			if occupant != 0:
				return _fail("OCCUPIED", [occupant])
	var stops := _normalize_stops(p.get("stops", span), bottom, top)
	if stops.is_empty():
		return _fail("INVALID_STOP")
	var elevator_definition: Dictionary = sim.definitions.get("elevator_standard", {})
	var cost := _scaled_cost(int(elevator_definition.get("baseCostYen", ELEVATOR_BASE_COST_YEN)) + int(elevator_definition.get("perFloorCostYen", ELEVATOR_PER_FLOOR_YEN)) * span.size())
	if not _can_afford(cost):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(cost, {"stops": stops, "span": span.size(), "bottom": bottom, "top": top})


func _normalize_stops(raw: Array, bottom: int, top: int) -> Array:
	var unique := {}
	for value in raw:
		var stop := int(value)
		if stop == 0 or stop < bottom or stop > top:
			return []
		unique[stop] = true
	var elevator_definition: Dictionary = sim.definitions.get("elevator_standard", {})
	if unique.size() < 2 or unique.size() > int(elevator_definition.get("maxStops", ELEVATOR_MAX_STOPS)):
		return []
	var list: Array = unique.keys()
	list.sort()
	return list


func _commit_build_elevator(p: Dictionary, v: Dictionary) -> Dictionary:
	var id: int = sim.take_id("transport")
	var elevator_definition: Dictionary = sim.definitions.get("elevator_standard", {})
	var first_stop := int(v.stops[0])
	sim.shafts[id] = {
		"id": id,
		"typeId": "elevator_standard",
		"x": int(p.x),
		"bottom": int(v.bottom),
		"top": int(v.top),
		"stops": v.stops.duplicate(),
		"pendingStops": [],
		"capacity": int(elevator_definition.get("capacity", ELEVATOR_CAPACITY)),
		"maxSpeed": float(elevator_definition.get("speedMps", 2.5)),
		"acceleration": float(elevator_definition.get("accelerationMps2", 1.0)),
		"lifecycle": "Constructing",
		"remainingMs": int(elevator_definition.get("baseBuildDurationMs", ELEVATOR_BASE_BUILD_MS)) + int(elevator_definition.get("perFloorBuildDurationMs", ELEVATOR_PER_FLOOR_BUILD_MS)) * int(v.span),
		"completedAtMs": -1,
		"state": "Idle",
		"floor": first_stop,
		"fromFloor": first_stop,
		"target": first_stop,
		"dir": 0,
		"departMs": 0,
		"arriveMs": 0,
		"passengers": [],
		"alighting": [],
		"boarding": [],
		"gen": 0,
		"transported": 0,
	}
	sim.add_ledger("construction", -int(v.cost), 0, "elevator")
	return {"affectedIds": [id]}


func _validate_extend_shaft(p: Dictionary) -> Dictionary:
	var id := int(p.get("shaftId", 0))
	if not sim.shafts.has(id):
		return _fail("NOT_FOUND")
	var shaft: Dictionary = sim.shafts[id]
	if str(shaft.lifecycle) != "Operating" or int(shaft.get("extensionRemainingMs", 0)) > 0 or not shaft.get("pendingStops", []).is_empty():
		return _fail("SHAFT_EXTENDING", [id])
	var old_bottom := int(shaft.bottom)
	var old_top := int(shaft.top)
	var new_bottom := int(p.get("minFloor", old_bottom))
	var new_top := int(p.get("maxFloor", old_top))
	if new_bottom > old_bottom or new_top < old_top or (new_bottom == old_bottom and new_top == old_top):
		return _fail("INVALID_EXTENSION", [id])
	if not floor_in_limits(new_bottom) or not floor_in_limits(new_top):
		return _fail("OUT_OF_BOUNDS")
	var added_floors: Array[int] = []
	var stops: Array = shaft.stops.duplicate()
	for floor_index in range(sim.floor_index(new_bottom), sim.floor_index(new_top) + 1):
		var floor_number: int = sim.floor_from_index(floor_index)
		if floor_number == 0 or shaft_spans(shaft, floor_number):
			continue
		added_floors.append(floor_number)
		for cell in [int(shaft.x), int(shaft.x) + 1]:
			if not sim.has_floor(floor_number, cell):
				return _fail("NO_SUPPORT")
			var occupant := structure_at(floor_number, cell)
			if occupant != 0:
				return _fail("OCCUPIED", [occupant])
		stops.append(floor_number)
	if added_floors.is_empty():
		return _fail("INVALID_EXTENSION", [id])
	var normalized_stops := _normalize_stops(stops, new_bottom, new_top)
	if normalized_stops.is_empty():
		return _fail("INVALID_STOP")
	var elevator_definition: Dictionary = sim.definitions.get("elevator_standard", {})
	var cost := _scaled_cost(int(elevator_definition.get("perFloorCostYen", ELEVATOR_PER_FLOOR_YEN)) * added_floors.size())
	if not _can_afford(cost):
		return _fail("INSUFFICIENT_FUNDS")
	return _ok(cost, {
		"newBottom": new_bottom,
		"newTop": new_top,
		"stops": normalized_stops,
		"addedFloors": added_floors,
		"buildDurationMs": int(elevator_definition.get("perFloorBuildDurationMs", ELEVATOR_PER_FLOOR_BUILD_MS)) * added_floors.size(),
	})


func _commit_extend_shaft(p: Dictionary, v: Dictionary) -> Dictionary:
	var id := int(p.shaftId)
	var shaft: Dictionary = sim.shafts[id]
	shaft["pendingBottom"] = int(v.newBottom)
	shaft["pendingTop"] = int(v.newTop)
	shaft["extensionStops"] = v.stops.duplicate()
	shaft["extensionRemainingMs"] = int(v.buildDurationMs)
	sim.add_ledger("construction", -int(v.cost), 0, "elevator shaft extension #%d" % id)
	return {"affectedIds": [id], "completesAtMs": sim.time_ms + int(v.buildDurationMs)}


func _validate_set_stops(p: Dictionary) -> Dictionary:
	var id := int(p.get("shaftId", 0))
	if not sim.shafts.has(id):
		return _fail("NOT_FOUND")
	var shaft: Dictionary = sim.shafts[id]
	if int(shaft.get("extensionRemainingMs", 0)) > 0:
		return _fail("SHAFT_EXTENDING", [id])
	var stops := _normalize_stops(p.get("stops", []), int(shaft.bottom), int(shaft.top))
	if stops.is_empty():
		return _fail("INVALID_STOP", [id])
	var isolation: Array = sim.transport.isolation_check({"shaftStops": {id: stops}})
	if not isolation.is_empty():
		return _fail("WOULD_ISOLATE", isolation)
	var pending: bool = not shaft.passengers.is_empty() or str(shaft.state) != "Idle"
	return _ok(0, {"stops": stops, "pending": pending})


func _commit_set_stops(p: Dictionary, v: Dictionary) -> Dictionary:
	var shaft: Dictionary = sim.shafts[int(p.shaftId)]
	if bool(v.pending):
		shaft["pendingStops"] = v.stops.duplicate()
	else:
		sim.transport.apply_stops(shaft, v.stops)
	return {"affectedIds": [int(p.shaftId)], "pending": bool(v.pending)}


func _validate_remove_transport(p: Dictionary) -> Dictionary:
	var id := int(p.get("transportId", 0))
	if sim.stairs.has(id):
		var isolation: Array = sim.transport.isolation_check({"excludeStair": id})
		if not isolation.is_empty():
			return _fail("WOULD_ISOLATE", isolation)
		for person in sim.persons.values():
			if str(person.state) in ["Stairs", "StairQueue"] and int(person.get("legRef", 0)) == id:
				return _fail("ACTIVE_PASSENGERS", [id])
		return _ok(0)
	if sim.shafts.has(id):
		var shaft: Dictionary = sim.shafts[id]
		if int(shaft.get("extensionRemainingMs", 0)) > 0:
			return _fail("SHAFT_EXTENDING", [id])
		if not shaft.passengers.is_empty() or not shaft.boarding.is_empty():
			return _fail("ACTIVE_PASSENGERS", [id])
		for key in sim.queues:
			if str(key).begins_with("%d:" % id) and not sim.queues[key].is_empty():
				return _fail("ACTIVE_PASSENGERS", [id])
		var isolation: Array = sim.transport.isolation_check({"excludeShaft": id})
		if not isolation.is_empty():
			return _fail("WOULD_ISOLATE", isolation)
		return _ok(0)
	return _fail("NOT_FOUND")


func _commit_remove_transport(p: Dictionary, _v: Dictionary) -> Dictionary:
	var id := int(p.transportId)
	sim.stairs.erase(id)
	if sim.shafts.has(id):
		sim.shafts[id]["gen"] = int(sim.shafts[id].gen) + 1
		sim.shafts.erase(id)
	sim.transport.mark_dirty()
	sim.agents.replan_users_of_transport(id)
	return {"affectedIds": [id]}


func _validate_set_rent(p: Dictionary) -> Dictionary:
	var id := int(p.get("facilityId", 0))
	if not sim.facilities.has(id):
		return _fail("NOT_FOUND")
	var definition: Dictionary = sim.definitions[str(sim.facilities[id].definitionId)]
	var base := int(definition.baseRentYenPerDay)
	var rent := int(p.get("rentYenPerDay", base))
	if base == 0 or rent < base / 2 or rent > base * 3 / 2:
		return _fail("RENT_OUT_OF_RANGE", [id])
	return _ok(0)



func _roof_facility_at(floor_number: int, cell: int) -> bool:
	for facility in sim.facilities.values():
		if int(facility.floor) != floor_number:
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if bool(definition.get("roofOnly", false)) and cell >= int(facility.x) and cell < int(facility.x) + int(definition.widthCells):
			return true
	return false
