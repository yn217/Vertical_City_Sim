extends RefCounted
## People: schedules, trips along routes, facility visits.
## States: Outside, Walking, StairQueue, Stairs, Waiting, Boarding, Riding, Using, ShopQueue, AtWork, Home, Stranded.

const SHOP_QUEUE_GIVE_UP_MS: int = 180_000
const EV_ALTERNATE_ROUTE_MS: int = 180_000
const EV_REQUIRED_WARNING_MS: int = 600_000
const EV_REPLAN_INTERVAL_MS: int = 30_000
const STRESS_RECOVERY_PER_MIN: float = 0.5

var sim
## Walking/stair queue/stair people updated every base step (rebuilt from states on load).
var active: Dictionary = {}
## Start timestamp for each active state inside the current fixed step.
var active_since_ms: Dictionary = {}
var active_ids_in_order: Array[int] = []
var active_order_dirty: bool = true


func _init(simulation) -> void:
	sim = simulation


func rebuild_indexes() -> void:
	active.clear()
	active_since_ms.clear()
	for person in sim.persons.values():
		if str(person.state) in ["Walking", "StairQueue", "Stairs"]:
			var person_id := int(person.id)
			active[person_id] = true
			active_since_ms[person_id] = int(sim.time_ms)
	active_order_dirty = true


func _set_active(person_id: int, value: bool) -> void:
	if value:
		active_since_ms[person_id] = int(sim.time_ms)
		if active.has(person_id):
			return
		active[person_id] = true
		active_order_dirty = true
	elif active.has(person_id):
		active.erase(person_id)
		active_since_ms.erase(person_id)
		active_order_dirty = true


func _active_ids_sorted() -> Array[int]:
	if active_order_dirty:
		active_ids_in_order.clear()
		for person_id in active:
			active_ids_in_order.append(int(person_id))
		active_ids_in_order.sort()
		active_order_dirty = false
	return active_ids_in_order


func _minute_ms(minute: int) -> int:
	return minute * 60_000


func _rand_minute(a: int, b: int) -> int:
	return sim.rng("agents").randi_range(a, b)


# ---------------------------------------------------------------- lifecycle

func spawn(kind: String, extra: Dictionary = {}) -> Dictionary:
	var id: int = sim.take_id("person")
	var person := {
		"id": id, "kind": kind, "state": "Outside",
		"floor": int(sim.entrance.floor), "x": float(sim.entrance.x),
		"legs": [], "legIndex": 0, "legRef": 0, "legTimerMs": 0,
		"purpose": "", "targetFacility": 0, "itinerary": [], "after": "exit",
		"destFloor": 0, "destX": 0.0,
		"homeId": 0, "workId": 0, "contractId": 0,
		"stress": 0.0, "restSinceMs": sim.time_ms, "tripWaitMs": 0, "tripStairs": 0, "tripCrowdMs": 0.0, "tripNoiseMs": 0.0, "tripExposureMs": 0, "queueWaitCarryMs": 0,
		"queueKey": "", "lastQueueKey": "", "queueEnterMs": 0, "lastAlternativeCheckMs": 0, "longWaitWarned": false,
		"legStartMs": sim.time_ms,
		"gen": 0, "wakeAction": "", "lunchMs": -1, "leaveMs": -1, "returnMs": -1,
		"price": 0, "evicted": false,
	}
	for key in extra:
		person[key] = extra[key]
	sim.persons[id] = person
	return person


func delete_person(person: Dictionary) -> void:
	_settle_parking(person, false)
	var id := int(person.id)
	_finish_trip_record(person, "cancelled")
	_set_active(id, false)
	_leave_stair_queue(person)
	sim.transport.release_reservation(person)
	if not str(person.get("queueKey", "")).is_empty():
		sim.transport.leave_queue(person)
	for facility in sim.facilities.values():
		facility.queue.erase(id)
	person["gen"] = int(person.gen) + 1
	sim.persons.erase(id)


func wake(person: Dictionary, at_ms: int, action: String) -> void:
	person["gen"] = int(person.gen) + 1
	person["wakeAction"] = action
	sim.schedule(maxi(at_ms, sim.time_ms), sim.PRIORITY_PERSON, int(person.id), "person", int(person.gen))


func on_wake(person_id: int, generation: int, _at_ms: int) -> void:
	if not sim.persons.has(person_id):
		return
	var person: Dictionary = sim.persons[person_id]
	if int(person.gen) != generation:
		return
	var action := str(person.wakeAction)
	person["wakeAction"] = ""
	match action:
		"go_work":
			_go_to_facility(person, int(person.workId), "work")
		"lunch":
			_leave_rest(person)
			var target := choose_facility(["food"], true)
			if target == 0:
				person["state"] = "AtWork"
				_rest_at(person, int(person.workId))
				_schedule_after_work_arrival(person, true)
			else:
				person["itinerary"] = [target]
				person["after"] = "work"
				person["lunchMs"] = -1
				_go_to_facility(person, target, "visit")
		"leave":
			_leave_rest(person)
			go_exit(person)
		"go_out":
			_leave_rest(person)
			go_exit(person)
		"return_home", "shop":
			_leave_rest(person)
			var shop := 0
			if action == "shop" or sim.rng("agents").randf() < 0.6:
				shop = choose_facility(["retail"], false)
			if shop != 0:
				person["itinerary"] = [shop]
				person["after"] = "home"
				_go_to_facility(person, shop, "visit")
			else:
				_go_to_facility(person, int(person.homeId), "home")
		"check_in":
			_go_to_facility(person, int(person.homeId), "home")
		"checkout":
			var room: Dictionary = sim.facilities.get(int(person.homeId), {})
			if int(person.get("bookingId", 0)) != 0:
				sim.hotel_system.on_guest_checkout(person)
			elif bool(person.get("payer", false)) and not room.is_empty() and not bool(person.get("evicted", false)):
				sim.economy.settle_hotel_stay(room, int(person.get("stayNights", 1)))
			_leave_rest(person)
			go_exit(person)
		"use_done":
			_finish_use(person)
		"give_up":
			_give_up_shop(person)


# ---------------------------------------------------------------- daily plans

func plan_day() -> void:
	var ids: Array = sim.persons.keys()
	ids.sort()
	for id in ids:
		var person: Dictionary = sim.persons[id]
		match str(person.kind):
			"worker":
				plan_worker(person)
			"resident":
				plan_resident(person)


func plan_worker(person: Dictionary) -> void:
	person["lunchMs"] = -1
	person["leaveMs"] = -1
	if not sim.is_weekday():
		return
	var start: int = sim.day_start_ms()
	var arrive := start + _minute_ms(_rand_minute(450, 570))
	if sim.rng("agents").randf() < 0.8:
		person["lunchMs"] = start + _minute_ms(_rand_minute(690, 810))
	person["leaveMs"] = start + _minute_ms(_rand_minute(1020, 1170))
	if sim.time_ms >= int(person.leaveMs):
		return
	if arrive < sim.time_ms:
		arrive = sim.time_ms + _minute_ms(_rand_minute(0, 10))
	if str(person.state) == "Outside":
		wake(person, arrive, "go_work")


func plan_resident(person: Dictionary) -> void:
	if str(person.state) != "Home":
		return
	var start: int = sim.day_start_ms()
	var chance := 0.7 if sim.is_weekday() else 0.4
	if sim.rng("agents").randf() < chance:
		person["returnMs"] = start + _minute_ms(_rand_minute(1020, 1260))
		wake(person, start + _minute_ms(_rand_minute(420, 540)), "go_out")
	elif sim.rng("agents").randf() < 0.6:
		wake(person, start + _minute_ms(_rand_minute(1080, 1200)), "shop")


func spawn_contract_people(contract: Dictionary, facility: Dictionary) -> void:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var count := int(definition.contractCapacity)
	if str(definition.category) == "office":
		for i in count:
			var worker := spawn("worker", {"workId": int(facility.id), "contractId": int(contract.id)})
			plan_worker(worker)
	elif str(definition.category) == "residential":
		for i in count:
			var resident := spawn("resident", {"homeId": int(facility.id), "contractId": int(contract.id)})
			_go_to_facility(resident, int(facility.id), "home")
	else:
		count = 0
	contract["people"] = count


## Hotel guest party: arrives 15:00-22:00 today, stays in the room ("home") and checks out 07:00-11:00 after
## `nights` nights. Guests are not population (no contract). The first member settles the bill at checkout.
func spawn_guests(room: Dictionary, nights: int) -> void:
	var definition: Dictionary = sim.definitions[str(room.definitionId)]
	var start: int = sim.day_start_ms()
	var arrive: int = maxi(sim.time_ms + 60_000, start + _minute_ms(_rand_minute(900, 1320)))
	var checkout: int = start + nights * sim.DAY_MS + _minute_ms(_rand_minute(420, 660))
	for i in maxi(1, int(definition.visitorCapacity)):
		var guest := spawn("guest", {"homeId": int(room.id)})
		guest["checkoutMs"] = checkout + i * 60_000
		guest["stayNights"] = nights
		guest["payer"] = i == 0
		wake(guest, arrive + i * 30_000, "check_in")


func spawn_visitor() -> bool:
	var first := choose_facility(["food", "retail"], false)
	if first == 0:
		return false
	var person := spawn("visitor")
	var itinerary: Array = [first]
	while itinerary.size() < 3 and sim.rng("agents").randf() < 0.35:
		var extra := choose_facility(["food", "retail"], false)
		if extra == 0 or itinerary.has(extra):
			break
		itinerary.append(extra)
	person["itinerary"] = itinerary
	person["after"] = "exit"
	sim.stats["visitorsSpawned"] = int(sim.stats.get("visitorsSpawned", 0)) + 1
	_go_to_facility(person, int(itinerary[0]), "visit")
	return true


## Weighted choice by attraction x access x vacancy. Returns 0 when nothing qualifies.
var _choice_cache_epoch := -1
var _choice_cache := {}


## Facility ids (sorted) whose definition passes the static category / lifecycle filter of choose_facility;
## rebuilt only when the facility set changes (runtime-only facility_epoch). Same order and members as before.
func _choice_ids(categories: Array, direct_only: bool) -> Array:
	if _choice_cache_epoch != int(sim.facility_epoch):
		_choice_cache_epoch = int(sim.facility_epoch)
		_choice_cache.clear()
	var key := "%s|%s" % [",".join(PackedStringArray(categories)), str(direct_only)]
	if _choice_cache.has(key):
		return _choice_cache[key]
	var ids: Array = sim.facilities.keys()
	ids.sort()
	var kept: Array = []
	for id in ids:
		var definition: Dictionary = sim.definitions[str(sim.facilities[id].definitionId)]
		if not categories.has(str(definition.category)):
			continue
		var kind := str(definition.lifecycleKind)
		if kind != "directly_operated" and not (kind == "rental" and not direct_only and int(definition.visitorCapacity) > 0 and int(definition.contractCapacity) == 0):
			continue
		kept.append(id)
	_choice_cache[key] = kept
	return kept


func choose_facility(categories: Array, direct_only: bool) -> int:
	var minute: int = sim.minute_of_day()
	var candidates: Array = []
	var weights: Array = []
	var total := 0.0
	for id in _choice_ids(categories, direct_only):
		if not sim.facilities.has(id):
			continue
		var facility: Dictionary = sim.facilities[id]
		if str(facility.state) != "Operating":
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if not sim.economy.is_open(definition, minute):
			continue
		var access := float(facility.get("accessSec", -1.0))
		if access < 0.0:
			if not sim.transport.is_reachable(sim.building.facility_entrance_floor(facility), sim.building.facility_entrance_x(facility)):
				continue
			access = 60.0
		var capacity: int = sim.economy.effective_capacity(facility)
		var vacancy := 1.0 if int(facility.inUse) < capacity else 0.1
		var weight: float = sim.economy.attraction(facility) / 100.0 * exp(-access / 180.0) * vacancy
		if weight <= 0.0:
			continue
		candidates.append(int(id))
		weights.append(weight)
		total += weight
	if candidates.is_empty():
		return 0
	var roll: float = sim.rng("agents").randf() * total
	for i in candidates.size():
		roll -= float(weights[i])
		if roll <= 0.0:
			return int(candidates[i])
	return int(candidates[-1])


# ---------------------------------------------------------------- trips

func _go_to_facility(person: Dictionary, facility_id: int, purpose: String) -> void:
	if not sim.facilities.has(facility_id):
		if purpose in ["work", "home"]:
			person["evicted"] = true
		go_exit(person)
		return
	var facility: Dictionary = sim.facilities[facility_id]
	person["targetFacility"] = facility_id
	go(person, sim.building.facility_entrance_floor(facility), sim.building.facility_entrance_x(facility), purpose)


## Public entry for other systems (hotel): walk to a facility's entrance with the given purpose.
func send_to_facility(person: Dictionary, facility_id: int, purpose: String) -> void:
	_go_to_facility(person, facility_id, purpose)


func go_exit(person: Dictionary, excluded_shaft_id: int = 0) -> void:
	person["targetFacility"] = 0
	if str(person.state) == "Outside":
		_arrive_exit(person)
		return
	var exit_point := _exit_point(person)
	go(person, int(exit_point[0]), float(exit_point[1]), "exit", excluded_shaft_id)


# ---------------------------------------------------------------- arrival points (parking / subway gate)
# 2026-11-28 owner-approved draft (data/spec/parking_subway_runtime_draft_v10.json): visitors may arrive by car
# through an operating parking facility with a free space (20% of visitors), and anyone may arrive through an
# operating subway gate (weight 1F 1.0 : gate 0.6). The choice is a deterministic hash (no RNG draw), and with
# no such facility nothing changes, so existing worlds replay identically. The same person is reused, never
# duplicated.

static func _mix(a: int, b: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x3FFFFFFFFFFFFFFF


var _arrival_cache_epoch := -1
var _arrival_cache := {}


func _arrival_facilities(point: String) -> Array:
	# Candidate ids per arrival point, rebuilt only when facilities change (facility_epoch, runtime-only).
	if _arrival_cache_epoch != int(sim.facility_epoch):
		_arrival_cache_epoch = int(sim.facility_epoch)
		_arrival_cache = {"parking": [], "subway": []}
		var all_ids: Array = sim.facilities.keys()
		all_ids.sort()
		for id in all_ids:
			var kind := str(sim.definitions[str(sim.facilities[id].definitionId)].get("arrivalPoint", ""))
			if _arrival_cache.has(kind):
				_arrival_cache[kind].append(id)
	var found: Array = []
	var ids: Array = _arrival_cache.get(point, [])
	if ids.is_empty():
		return found
	var minute: int = sim.minute_of_day()
	for id in ids:
		if not sim.facilities.has(id):
			continue
		var facility: Dictionary = sim.facilities[id]
		if str(facility.state) != "Operating":
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if str(definition.get("arrivalPoint", "")) != point or not sim.economy.is_open(definition, minute):
			continue
		if not sim.transport.is_reachable(sim.building.facility_entrance_floor(facility), sim.building.facility_entrance_x(facility)):
			continue
		found.append(facility)
	return found


## Where a person who is Outside enters the building: [floor, x, via, facility id].
func _arrival_point(person: Dictionary) -> Array:
	var entrance := [int(sim.entrance.floor), float(sim.entrance.x), "entrance", 0]
	if str(person.kind) == "challenge":
		return entrance
	var roll := _mix(int(person.id), int(sim.time_ms / 1000))
	if str(person.kind) == "visitor" and roll % 1000 < 200:
		for facility in _arrival_facilities("parking"):
			var car_id := _board_car(facility, roll)
			if car_id > 0:
				person["parkingId"] = int(facility.id)
				person["parkingCar"] = car_id
				return [sim.building.facility_entrance_floor(facility), sim.building.facility_entrance_x(facility), "parking", int(facility.id)]
	var gates := _arrival_facilities("subway")
	if not gates.is_empty() and (roll / 1000) % 1600 < 600:
		var gate: Dictionary = gates[(roll / 1600000) % gates.size()]
		return [sim.building.facility_entrance_floor(gate), sim.building.facility_entrance_x(gate), "subway", int(gate.id)]
	return entrance


## HIGH_RISE_TRANSPORT_SPEC: one car carries 1-3 people and uses one space. Car visitors arriving at the same
## parking in the same game minute share the open car until its seats are taken; otherwise a new car takes a
## free space. Returns the car id (0 = parking full). Fee is charged once per car, when its last rider leaves.
func _board_car(facility: Dictionary, roll: int) -> int:
	var minute := int(sim.time_ms / 60_000)
	var riders: Dictionary = facility.get("carRiders", {})
	var open_car: Dictionary = facility.get("openCar", {})
	if not open_car.is_empty() and int(open_car.get("minute", -1)) == minute and int(open_car.get("seatsLeft", 0)) > 0 and riders.has(str(int(open_car.carId))):
		open_car["seatsLeft"] = int(open_car.seatsLeft) - 1
		riders[str(int(open_car.carId))] = int(riders[str(int(open_car.carId))]) + 1
		return int(open_car.carId)
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if int(facility.get("parked", 0)) >= int(definition.visitorCapacity):
		return 0
	var car_id := int(facility.get("nextCarId", 0)) + 1
	facility["nextCarId"] = car_id
	facility["parked"] = int(facility.get("parked", 0)) + 1
	riders[str(car_id)] = 1
	facility["carRiders"] = riders
	facility["openCar"] = {"minute": minute, "seatsLeft": (roll / 7) % 3, "carId": car_id}
	return car_id


## Where a person leaves: the parking they came by, else the gate they came through (if still usable), else 1F.
func _exit_point(person: Dictionary) -> Array:
	for key in ["parkingId", "arrivalFacilityId"]:
		var facility_id := int(person.get(key, 0))
		if facility_id == 0 or not sim.facilities.has(facility_id):
			continue
		if key == "arrivalFacilityId" and str(person.get("arrivalVia", "")) != "subway":
			continue
		var facility: Dictionary = sim.facilities[facility_id]
		if str(facility.state) != "Operating":
			continue
		var floor_number: int = sim.building.facility_entrance_floor(facility)
		var x: float = sim.building.facility_entrance_x(facility)
		if sim.transport.is_reachable(floor_number, x):
			return [floor_number, x]
	return [int(sim.entrance.floor), float(sim.entrance.x)]


## Frees the parking space; charges the parking fee when the visitor actually leaves by car.
func _settle_parking(person: Dictionary, charge: bool) -> void:
	var facility_id := int(person.get("parkingId", 0))
	if facility_id == 0:
		return
	person["parkingId"] = 0
	var car_key := str(int(person.get("parkingCar", 0)))
	person["parkingCar"] = 0
	var facility: Dictionary = sim.facilities.get(facility_id, {})
	if facility.is_empty():
		return
	var riders: Dictionary = facility.get("carRiders", {})
	if riders.has(car_key) and int(riders[car_key]) > 1:
		# Other riders of this car are still in the building: the car stays parked.
		riders[car_key] = int(riders[car_key]) - 1
		return
	riders.erase(car_key)
	facility["parked"] = maxi(0, int(facility.get("parked", 0)) - 1)
	if not charge:
		return
	var at_parking: bool = int(person.floor) == sim.building.facility_entrance_floor(facility) and absf(float(person.x) - sim.building.facility_entrance_x(facility)) < 0.01
	if not at_parking:
		return
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var price := int(definition.ticketPriceYen)
	sim.add_ledger("sales", price, facility_id)
	sim.add_ledger("variable_cost", -int(round(float(price) * float(definition.variableCostRate))), facility_id)
	facility["customersToday"] = int(facility.get("customersToday", 0)) + 1


func go(person: Dictionary, floor_number: int, x: float, purpose: String, excluded_shaft_id: int = 0) -> void:
	_leave_stair_queue(person)
	if str(person.state) == "Outside":
		var arrival := _arrival_point(person) if purpose != "exit" else [int(sim.entrance.floor), float(sim.entrance.x), "entrance", 0]
		person["floor"] = int(arrival[0])
		person["x"] = float(arrival[1])
		if str(arrival[2]) != "entrance" or person.has("arrivalVia"):
			person["arrivalVia"] = str(arrival[2])
			person["arrivalFacilityId"] = int(arrival[3])
		_leave_rest(person)
	_finish_trip_record(person, "cancelled")
	person["purpose"] = purpose
	person["destFloor"] = floor_number
	person["destX"] = x
	person["tripWaitMs"] = 0
	person["tripStairs"] = 0
	person["tripCrowdMs"] = 0.0
	person["tripNoiseMs"] = 0.0
	person["tripExposureMs"] = 0
	person["queueWaitCarryMs"] = 0
	sim.transport.release_reservation(person)
	var trip_id: int = sim.take_id("trip")
	person["trafficTripId"] = trip_id
	var trip := {
		"id": trip_id, "personId": int(person.id), "startMs": sim.time_ms, "endMs": -1,
		"fromFloor": int(person.floor), "toFloor": floor_number, "status": "pending", "shafts": [],
	}
	var trips: Array = sim.stats.get("tripSamples", [])
	trips.append(trip)
	_prune_trip_samples(trips)
	sim.stats["tripSamples"] = trips
	var route: Dictionary = sim.transport.find_route(int(person.floor), float(person.x), floor_number, x, excluded_shaft_id)
	if not route.ok:
		_route_failed(person, str(route.reason))
		return
	var shaft_ids: Array = []
	for leg in route.legs:
		if str(leg.type) == "ev" and not shaft_ids.has(int(leg.ref)):
			shaft_ids.append(int(leg.ref))
	var trip_index := _trip_index(trips, trip_id)
	if trip_index >= 0:
		trips[trip_index]["shafts"] = shaft_ids
	person["legs"] = route.legs
	person["legIndex"] = -1
	person["state"] = "Walking"
	sim.transport.reserve(person)
	_next_leg(person)


func _finish_trip_record(person: Dictionary, status: String) -> void:
	var trip_id := int(person.get("trafficTripId", 0))
	if trip_id <= 0:
		return
	var trips: Array = sim.stats.get("tripSamples", [])
	var index := _trip_index(trips, trip_id)
	if index < 0:
		return
	var trip: Dictionary = trips[index]
	if str(trip.status) == "pending":
		trip["status"] = status
		trip["endMs"] = sim.time_ms


## tripSamples is only appended in go() with startMs = the current time and ids from take_id, so the list is
## ordered by both startMs and id. Entries older than the cutoff are therefore a prefix: scan just that prefix
## (same removals as a full scan) and find trips by binary search on id instead of a linear scan.
func _prune_trip_samples(trips: Array) -> void:
	var cutoff: int = sim.time_ms - sim.DAY_MS
	var end := 0
	while end < trips.size() and int(trips[end].startMs) < cutoff:
		end += 1
	for index in range(end - 1, -1, -1):
		if str(trips[index].status) != "pending":
			trips.remove_at(index)


func _trip_index(trips: Array, trip_id: int) -> int:
	var lo := 0
	var hi := trips.size() - 1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		var mid_id := int(trips[mid].id)
		if mid_id == trip_id:
			return mid
		if mid_id < trip_id:
			lo = mid + 1
		else:
			hi = mid - 1
	return -1


func replan(person: Dictionary, excluded_shaft_id: int = 0, censored_reason: String = "replan") -> void:
	if str(person.state) in ["Riding", "Boarding", "Outside"]:
		return
	var wait_so_far := int(person.tripWaitMs)
	var queue_wait_carry := int(person.get("queueWaitCarryMs", 0))
	_record_trip_exposure(person, maxi(0, sim.time_ms - int(person.get("legStartMs", sim.time_ms))))
	var crowd_so_far := float(person.get("tripCrowdMs", 0.0))
	var noise_so_far := float(person.get("tripNoiseMs", 0.0))
	var exposure_so_far := int(person.get("tripExposureMs", 0))
	if not str(person.get("queueKey", "")).is_empty():
		if str(person.state) == "Waiting":
			var waited := maxi(0, sim.time_ms - int(person.get("queueEnterMs", sim.time_ms)))
			wait_so_far += waited
			queue_wait_carry += waited
			sim.transport.record_censored_wait(int(person.get("legRef", 0)), person, sim.time_ms, censored_reason)
		sim.transport.leave_queue(person)
	_leave_stair_queue(person)
	var stairs_so_far := int(person.tripStairs)
	go(person, int(person.destFloor), float(person.destX), str(person.purpose), excluded_shaft_id)
	person["tripWaitMs"] = wait_so_far
	person["tripStairs"] = stairs_so_far
	person["tripCrowdMs"] = crowd_so_far
	person["tripNoiseMs"] = noise_so_far
	person["tripExposureMs"] = exposure_so_far
	person["queueWaitCarryMs"] = queue_wait_carry
	person["longWaitWarned"] = false


func advance_waiters() -> void:
	var ids: Array = []
	var queue_keys: Array = sim.queues.keys()
	queue_keys.sort()
	for queue_key in queue_keys:
		for waiting_id in sim.queues[queue_key]:
			ids.append(int(waiting_id))
	ids.sort()
	for id in ids:
		if not sim.persons.has(id):
			continue
		var person: Dictionary = sim.persons[id]
		if str(person.state) != "Waiting" or str(person.get("queueKey", "")).is_empty():
			continue
		var waited := maxi(0, sim.time_ms - int(person.get("queueEnterMs", sim.time_ms)))
		var queue_parts := str(person.queueKey).split(":")
		if queue_parts.size() != 3:
			continue
		var shaft_id := int(queue_parts[0])
		if waited >= EV_REQUIRED_WARNING_MS:
			if str(person.kind) == "visitor" and str(person.purpose) == "visit" and _abandon_visit_wait(person, shaft_id):
				continue
			if not bool(person.get("longWaitWarned", false)):
				person["longWaitWarned"] = true
				sim.notify("serious", "LONG_EV_WAIT", "EV待ちが10分を超えています。代替交通の有無を確認してください。", {"shaftId": shaft_id, "floor": int(person.floor)})
		if waited < EV_ALTERNATE_ROUTE_MS:
			continue
		if sim.time_ms - int(person.get("lastAlternativeCheckMs", 0)) < EV_REPLAN_INTERVAL_MS:
			continue
		person["lastAlternativeCheckMs"] = sim.time_ms
		var alternative: Dictionary = sim.transport.find_route(int(person.floor), float(person.x), int(person.destFloor), float(person.destX), shaft_id)
		if not bool(alternative.get("ok", false)):
			continue
		var shaft: Dictionary = sim.shafts.get(shaft_id, {})
		if shaft.is_empty():
			replan(person, shaft_id, "shaft_removed")
			continue
		var direction := signi(sim.floor_index(int(person.destFloor)) - sim.floor_index(int(person.floor)))
		var remaining_ride_sec: float = sim.transport.travel_ms(shaft, int(person.floor), int(person.destFloor)) / 1000.0
		var remaining_wait_sec: float = sim.transport.predicted_wait(shaft, int(person.floor), direction) + remaining_ride_sec
		if float(alternative.get("cost", INF)) < remaining_wait_sec:
			replan(person, shaft_id, "alternate_route")


func _abandon_visit_wait(person: Dictionary, shaft_id: int) -> bool:
	var exit_route: Dictionary = sim.transport.find_route(int(person.floor), float(person.x), int(sim.entrance.floor), float(sim.entrance.x))
	if not bool(exit_route.get("ok", false)):
		return false
	var waited := maxi(0, sim.time_ms - int(person.get("queueEnterMs", sim.time_ms)))
	var accumulated_wait := int(person.tripWaitMs) + waited
	sim.transport.record_censored_wait(shaft_id, person, sim.time_ms, "visitor_abandoned")
	sim.transport.leave_queue(person)
	_finish_trip_record(person, "cancelled")
	sim.stats["visitorsLost"] = int(sim.stats.get("visitorsLost", 0)) + 1
	go_exit(person)
	person["tripWaitMs"] = accumulated_wait
	return true


func replan_users_of_transport(transport_id: int, include_waiting: bool = true) -> void:
	var ids: Array = sim.persons.keys()
	ids.sort()
	for id in ids:
		var person: Dictionary = sim.persons[id]
		if str(person.state) in ["Walking", "StairQueue"] or (include_waiting and str(person.state) == "Waiting"):
			for i in range(maxi(0, int(person.legIndex)), person.legs.size()):
				if int(person.legs[i].get("ref", 0)) == transport_id:
					replan(person)
					break


func _route_failed(person: Dictionary, reason: String) -> void:
	# AGENT_TRANSPORT_SPEC: no route -> record reason -> leave if possible -> otherwise Stranded + notify + rescue.
	_finish_trip_record(person, "failed")
	sim.stats["routeFailures"] = int(sim.stats.get("routeFailures", 0)) + 1
	var reasons: Dictionary = sim.stats.get("routeFailureReasons", {})
	reasons[reason] = int(reasons.get(reason, 0)) + 1
	sim.stats["routeFailureReasons"] = reasons
	person["lastRouteFailure"] = reason
	_set_active(int(person.id), false)
	if str(person.kind) == "challenge":
		_set_challenge_participant_state(person, "failed")
	var at_entrance_floor := int(person.floor) == int(sim.entrance.floor) and absf(float(person.x) - float(sim.entrance.x)) < 0.01
	if at_entrance_floor:
		if str(person.kind) in ["visitor", "challenge", "guest"] or bool(person.evicted):
			delete_person(person)
		else:
			person["state"] = "Outside"
			person["restSinceMs"] = sim.time_ms
		return
	if str(person.purpose) != "exit" and _exit_route_available(person):
		go_exit(person)
		return
	person["state"] = "Stranded"
	person["strandedSinceMs"] = sim.time_ms
	sim.notify("serious", "PERSON_STRANDED", "利用者が退出経路を失いました（%s）。接続を復旧してください。" % reason, {"floor": int(person.floor)})


func _exit_route_available(person: Dictionary) -> bool:
	var route: Dictionary = sim.transport.find_route(int(person.floor), float(person.x), int(sim.entrance.floor), float(sim.entrance.x))
	return bool(route.get("ok", false))


## Rescue pass: stranded people leave as soon as an exit route exists again. Checks the route
## first so an unchanged disconnection does not re-notify or record extra failed trips.
func retry_stranded() -> int:
	var ids: Array = []
	for person in sim.persons.values():
		if str(person.state) == "Stranded":
			ids.append(int(person.id))
	if ids.is_empty():
		return 0
	ids.sort()
	var rescued := 0
	for id in ids:
		var person: Dictionary = sim.persons[id]
		if not _exit_route_available(person):
			continue
		person.erase("strandedSinceMs")
		go_exit(person)
		rescued += 1
	if rescued > 0:
		sim.stats["strandedRescued"] = int(sim.stats.get("strandedRescued", 0)) + rescued
	return rescued


func _next_leg(person: Dictionary) -> void:
	var previous_leg_index := int(person.get("legIndex", -1))
	if previous_leg_index >= 0 and previous_leg_index < person.legs.size():
		var elapsed_ms := maxi(0, sim.time_ms - int(person.get("legStartMs", sim.time_ms)))
		_record_trip_exposure(person, elapsed_ms)
	person["legIndex"] = int(person.legIndex) + 1
	if int(person.legIndex) >= person.legs.size():
		_set_active(int(person.id), false)
		_finish_trip_record(person, "completed")
		_arrive(person)
		return
	var leg: Dictionary = person.legs[int(person.legIndex)]
	person["legStartMs"] = sim.time_ms
	match str(leg.type):
		"walk":
			person["state"] = "Walking"
			_set_active(int(person.id), true)
		"stair":
			if not sim.stairs.has(int(leg.ref)):
				replan(person)
				return
			var stair: Dictionary = sim.stairs[int(leg.ref)]
			if not stair.has("queue"):
				stair["queue"] = []
			if not stair.queue.has(int(person.id)):
				stair.queue.append(int(person.id))
			person["state"] = "StairQueue"
			person["legRef"] = int(leg.ref)
			_set_active(int(person.id), true)
		"ev":
			var shaft: Dictionary = sim.shafts.get(int(leg.ref), {})
			if shaft.is_empty() or str(shaft.lifecycle) != "Operating" or not shaft.stops.has(int(leg.from)) or not shaft.stops.has(int(leg.to)):
				replan(person)
				return
			_set_active(int(person.id), false)
			person["legRef"] = int(leg.ref)
			sim.transport.join_queue(person, int(leg.ref), int(leg.from), int(leg.to))


func advance_walkers(dt_ms: int, interval_start_ms: int = -1) -> void:
	if active.is_empty():
		return
	# Membership changes are infrequent compared with movement steps. Keep the
	# deterministic person-ID order cached instead of sorting the same walkers
	# again on every simulated second.
	var ids := _active_ids_sorted()
	var interval_end_ms := int(sim.time_ms)
	var interval_start := interval_start_ms if interval_start_ms >= 0 else interval_end_ms - dt_ms
	for id in ids:
		if not sim.persons.has(id) or not active.has(id):
			continue
		var person: Dictionary = sim.persons[id]
		var active_start_ms := maxi(interval_start, int(active_since_ms.get(id, interval_start)))
		var person_dt_ms := mini(dt_ms, maxi(0, interval_end_ms - active_start_ms))
		if person_dt_ms <= 0:
			continue
		var step: float = sim.transport.WALK_CELLS_PER_SEC * float(person_dt_ms) / 1000.0
		var leg: Dictionary = person.legs[int(person.legIndex)]
		if str(person.state) == "Walking":
			var dx := float(leg.x) - float(person.x)
			if absf(dx) <= step:
				person["x"] = float(leg.x)
				_next_leg(person)
			else:
				person["x"] = float(person.x) + signf(dx) * step
		elif str(person.state) == "Stairs":
			person["legTimerMs"] = int(person.legTimerMs) - person_dt_ms
			if int(person.legTimerMs) <= 0:
				person["floor"] = int(leg.to)
				person["x"] = float(leg.x)
				_next_leg(person)
	_advance_stair_queues(dt_ms)


func _advance_stair_queues(dt_ms: int) -> void:
	var stair_ids: Array = sim.stairs.keys()
	stair_ids.sort()
	for stair_id in stair_ids:
		var stair: Dictionary = sim.stairs[stair_id]
		var queue: Array = stair.get("queue", [])
		if queue.is_empty():
			continue
		var stairs_definition: Dictionary = sim.definitions.get("stairs", {})
		var credit := float(stair.get("admissionCredit", 0.0)) + float(stairs_definition.get("capacity", 6)) * float(dt_ms) / 1000.0
		var admissions := int(floor(credit))
		stair["admissionCredit"] = credit - float(admissions)
		for _i in admissions:
			if queue.is_empty():
				break
			var person_id := int(queue.pop_front())
			if not sim.persons.has(person_id):
				continue
			var person: Dictionary = sim.persons[person_id]
			if str(person.state) != "StairQueue" or int(person.get("legRef", 0)) != int(stair_id):
				continue
			var leg_index := int(person.get("legIndex", -1))
			if leg_index < 0 or leg_index >= person.get("legs", []).size():
				continue
			var leg: Dictionary = person.legs[leg_index]
			if str(leg.get("type", "")) != "stair" or int(leg.get("ref", 0)) != int(stair_id):
				continue
			person["state"] = "Stairs"
			person["legTimerMs"] = int(sim.transport.stair_travel_sec() * 1000.0)
			person["tripStairs"] = int(person.tripStairs) + absi(sim.floor_index(int(leg.to)) - sim.floor_index(int(leg.from)))
		for person_id in queue:
			if sim.persons.has(int(person_id)):
				var person: Dictionary = sim.persons[int(person_id)]
				person["tripWaitMs"] = int(person.tripWaitMs) + dt_ms


func _leave_stair_queue(person: Dictionary) -> void:
	var person_id := int(person.id)
	for stair in sim.stairs.values():
		var queue: Array = stair.get("queue", [])
		queue.erase(person_id)


func on_board(person_id: int, shaft: Dictionary, at_ms: int) -> void:
	var person: Dictionary = sim.persons[person_id]
	person["state"] = "Riding"
	person["tripWaitMs"] = int(person.tripWaitMs) + at_ms - int(person.queueEnterMs)
	sim.transport.record_wait(shaft, person, at_ms)


func on_alight(person_id: int, shaft: Dictionary, _at_ms: int) -> void:
	var person: Dictionary = sim.persons[person_id]
	var leg: Dictionary = person.legs[int(person.legIndex)]
	person["floor"] = int(shaft.floor)
	person["x"] = float(leg.x)
	person["state"] = "Walking"
	_next_leg(person)


# ---------------------------------------------------------------- arrival and visits

func _apply_trip_stress(person: Dictionary) -> void:
	var exposure_ms := int(person.get("tripExposureMs", 0))
	var crowding: float = 0.0 if exposure_ms <= 0 else float(person.get("tripCrowdMs", 0.0)) / float(exposure_ms)
	var noise: float = 0.0 if exposure_ms <= 0 else float(person.get("tripNoiseMs", 0.0)) / float(exposure_ms)
	var delta := 0.25 * float(person.tripWaitMs) / 1000.0 + 3.0 * float(person.tripStairs) + 0.25 * crowding + 0.2 * noise
	person["stress"] = clampf(float(person.stress) + delta, 0.0, 100.0)
	person["tripWaitMs"] = 0
	person["tripStairs"] = 0
	person["tripCrowdMs"] = 0.0
	person["tripNoiseMs"] = 0.0
	person["tripExposureMs"] = 0


func _record_trip_exposure(person: Dictionary, elapsed_ms: int) -> void:
	if elapsed_ms <= 0:
		return
	var crowding: float = sim.economy.crowding_percent()
	var noise: float = sim.economy.ambient_noise(int(person.floor), float(person.x))
	var target_facility_id := int(person.get("targetFacility", 0))
	if sim.facilities.has(target_facility_id):
		var target_facility: Dictionary = sim.facilities[target_facility_id]
		var target_definition: Dictionary = sim.definitions[str(target_facility.definitionId)]
		noise = maxf(0.0, noise - float(target_definition.get("noiseTolerance", 0)))
	person["tripCrowdMs"] = float(person.get("tripCrowdMs", 0.0)) + crowding * float(elapsed_ms)
	person["tripNoiseMs"] = float(person.get("tripNoiseMs", 0.0)) + noise * float(elapsed_ms)
	person["tripExposureMs"] = int(person.get("tripExposureMs", 0)) + elapsed_ms


func _rest_at(person: Dictionary, facility_id: int) -> void:
	person["restSinceMs"] = sim.time_ms
	if sim.facilities.has(facility_id):
		sim.facilities[facility_id]["present"] = int(sim.facilities[facility_id].present) + 1
	person["targetFacility"] = facility_id


func _leave_rest(person: Dictionary) -> void:
	var minutes := float(sim.time_ms - int(person.get("restSinceMs", sim.time_ms))) / 60_000.0
	var recovery_rate := STRESS_RECOVERY_PER_MIN
	# Utility shortages only stop recovery while resting inside the short facility. An Outside person's
	# targetFacility is already the next destination (set before go()), which must not gate the night off-site.
	var resting_facility_id := 0 if str(person.state) == "Outside" else int(person.get("targetFacility", 0))
	if sim.facilities.has(resting_facility_id) and float(sim.facilities[resting_facility_id].get("utilityRate", 1.0)) < 0.999:
		recovery_rate = 0.0
	person["stress"] = clampf(float(person.stress) - recovery_rate * minutes, 0.0, 100.0)
	person["restSinceMs"] = sim.time_ms
	var state := str(person.state)
	if state in ["AtWork", "Home"]:
		var facility_id := int(person.targetFacility)
		if sim.facilities.has(facility_id):
			sim.facilities[facility_id]["present"] = maxi(0, int(sim.facilities[facility_id].present) - 1)
		person["state"] = "Walking"


func _arrive(person: Dictionary) -> void:
	_apply_trip_stress(person)
	match str(person.purpose):
		"challenge_outbound":
			_start_challenge_return(person)
		"work":
			var work: Dictionary = sim.facilities.get(int(person.workId), {})
			if work.is_empty() or str(work.state) == "Closing" or bool(person.evicted):
				go_exit(person)
				return
			person["state"] = "AtWork"
			_rest_at(person, int(person.workId))
			sim.economy.add_sample(work, 100.0 - float(person.stress))
			_schedule_after_work_arrival(person, false)
		"home":
			var home: Dictionary = sim.facilities.get(int(person.homeId), {})
			if home.is_empty() or str(home.state) == "Closing" or bool(person.evicted):
				go_exit(person)
				return
			person["state"] = "Home"
			_rest_at(person, int(person.homeId))
			sim.economy.add_sample(home, 100.0 - float(person.stress))
			if str(person.kind) == "guest":
				wake(person, maxi(int(person.get("checkoutMs", sim.time_ms)), sim.time_ms + 60_000), "checkout")
		"visit":
			_start_use(person)
		"checkin":
			sim.hotel_system.on_guest_at_lobby(person)
		"exit":
			_arrive_exit(person)
		_:
			# "hold": test/trace trips that end at a point and stay there.
			person["state"] = "Arrived"


func _arrive_exit(person: Dictionary) -> void:
	_settle_parking(person, true)
	person["state"] = "Outside"
	person["targetFacility"] = 0
	person["restSinceMs"] = sim.time_ms
	if str(person.kind) == "challenge":
		_set_challenge_participant_state(person, "completed")
		delete_person(person)
		return
	if str(person.kind) in ["visitor", "guest"] or bool(person.evicted):
		delete_person(person)
		return
	if str(person.kind) == "resident" and int(person.returnMs) > sim.time_ms:
		wake(person, int(person.returnMs), "return_home")
		person["returnMs"] = -1


func _start_challenge_return(person: Dictionary) -> void:
	_set_challenge_participant_state(person, "returning")
	go_exit(person)
	var challenge: Dictionary = sim.flags.get("trafficChallenge", {})
	var trip_ids: Array = challenge.get("tripIds", [])
	trip_ids.append(int(person.get("trafficTripId", 0)))
	challenge["tripIds"] = trip_ids
	sim.flags["trafficChallenge"] = challenge


func _set_challenge_participant_state(person: Dictionary, state: String) -> void:
	if str(person.kind) != "challenge":
		return
	var challenge: Dictionary = sim.flags.get("trafficChallenge", {})
	var participant_states: Dictionary = challenge.get("participantStates", {})
	var person_key := str(person.id)
	if participant_states.has(person_key) and str(participant_states[person_key]) in ["completed", "failed"]:
		return
	participant_states[person_key] = state
	challenge["participantStates"] = participant_states
	sim.flags["trafficChallenge"] = challenge


func _schedule_after_work_arrival(person: Dictionary, lunch_skipped: bool) -> void:
	if not lunch_skipped and int(person.lunchMs) > sim.time_ms:
		wake(person, int(person.lunchMs), "lunch")
	elif int(person.leaveMs) > 0:
		wake(person, maxi(int(person.leaveMs), sim.time_ms + 1_000), "leave")


func _start_use(person: Dictionary) -> void:
	var facility_id := int(person.targetFacility)
	var facility: Dictionary = sim.facilities.get(facility_id, {})
	if facility.is_empty() or str(facility.state) != "Operating":
		_continue_itinerary(person)
		return
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if not sim.economy.is_open(definition, sim.minute_of_day()):
		_continue_itinerary(person)
		return
	if int(facility.inUse) < sim.economy.effective_capacity(facility):
		_begin_use(person, facility)
	else:
		facility.queue.append(int(person.id))
		person["state"] = "ShopQueue"
		wake(person, sim.time_ms + SHOP_QUEUE_GIVE_UP_MS, "give_up")


func _begin_use(person: Dictionary, facility: Dictionary) -> void:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	facility["inUse"] = int(facility.inUse) + 1
	facility["present"] = int(facility.present) + 1
	person["state"] = "Using"
	person["targetFacility"] = int(facility.id)
	person["price"] = int(definition.ticketPriceYen)
	person["restSinceMs"] = sim.time_ms
	wake(person, sim.time_ms + maxi(60_000, int(definition.serviceDurationMs)), "use_done")


func _finish_use(person: Dictionary) -> void:
	var facility: Dictionary = sim.facilities.get(int(person.targetFacility), {})
	_leave_rest(person)
	if not facility.is_empty():
		facility["inUse"] = maxi(0, int(facility.inUse) - 1)
		facility["present"] = maxi(0, int(facility.present) - 1)
		sim.economy.record_visit(facility, int(person.price))
		sim.economy.add_sample(facility, 100.0 - float(person.stress))
		_pull_shop_queue(facility)
	_continue_itinerary(person)


func _pull_shop_queue(facility: Dictionary) -> void:
	while not facility.queue.is_empty() and int(facility.inUse) < sim.economy.effective_capacity(facility) and str(facility.state) == "Operating":
		var next_id: int = facility.queue.pop_front()
		if sim.persons.has(next_id):
			_begin_use(sim.persons[next_id], facility)


func _give_up_shop(person: Dictionary) -> void:
	var facility: Dictionary = sim.facilities.get(int(person.targetFacility), {})
	if not facility.is_empty():
		facility.queue.erase(int(person.id))
	sim.stats["visitorsLost"] = int(sim.stats.get("visitorsLost", 0)) + 1
	_continue_itinerary(person)


func _continue_itinerary(person: Dictionary) -> void:
	person["state"] = "Walking"
	var itinerary: Array = person.itinerary
	if not itinerary.is_empty():
		itinerary.pop_front()
	if not itinerary.is_empty():
		_go_to_facility(person, int(itinerary[0]), "visit")
		return
	match str(person.after):
		"work":
			_go_to_facility(person, int(person.workId), "work")
		"home":
			_go_to_facility(person, int(person.homeId), "home")
		_:
			go_exit(person)


func on_facility_closing(facility_id: int) -> void:
	var facility: Dictionary = sim.facilities[facility_id]
	for waiting_id in facility.queue.duplicate():
		if sim.persons.has(waiting_id):
			var waiting: Dictionary = sim.persons[waiting_id]
			facility.queue.erase(waiting_id)
			_continue_itinerary(waiting)
	evict_where(func(person: Dictionary) -> bool: return int(person.workId) == facility_id or int(person.homeId) == facility_id)


func evict_contract(contract_id: int) -> void:
	evict_where(func(person: Dictionary) -> bool: return int(person.contractId) == contract_id)


func evict_where(predicate: Callable) -> void:
	var ids: Array = sim.persons.keys()
	ids.sort()
	for id in ids:
		if not sim.persons.has(id):
			continue
		var person: Dictionary = sim.persons[id]
		if str(person.kind) == "visitor" or not predicate.call(person):
			continue
		person["evicted"] = true
		person["contractId"] = 0
		person["gen"] = int(person.gen) + 1
		var state := str(person.state)
		if state in ["AtWork", "Home"]:
			_leave_rest(person)
			state = "AtFacility"
		person["workId"] = 0
		person["homeId"] = 0
		match state:
			"Outside":
				delete_person(person)
			"AtFacility":
				go_exit(person)
			_:
				person["after"] = "exit"
