extends RefCounted
## VC-16 hotel operation (HOTEL_OPERATION_SPEC v0.3): 7-day bookings, lobby check-in queue, nightly billing,
## no-shows, cleaning jobs with linen, ADR / occupancy / RevPAR.
##
## Scope decisions (docs/VC16_HOTEL_OPERATION.md):
## - One implicit HotelGroup per building: every hotel room, every operating hotel lobby and every cleaning
##   facility belong to it (manual association UI is not implemented).
## - Cleaning capacity: MVP "cleaning" room 1 room at a time / 12 a day; "hotel_laundry" (VC-15 candidate, only
##   when its definition is loaded) 4 at a time / 40 a day. Cleaning staff are not simulated as walkers.
## - Linen (provisional, SPEC_REVIEW_V05): each cleaning facility supplies its daily room cap in clean sets at
##   00:00 (12 or 40); sets are consumed when a job starts and dirty sets are discarded at 00:00.
## - Guests do not go out for breakfast / sightseeing / dinner yet: they stay in the room between check-in and
##   check-out.
##
## State lives in sim.hotel (saved under the optional "hotel" key, absent while no hotel exists) and in the room
## facilities' "roomState" field (absent = Ready). With no hotel room in the building this system draws no
## random numbers and changes no state, so hotel-free worlds keep their hashes.

const ROOM_IDS := ["hotel_room", "hotel_twin", "hotel_suite"]
const CLEANING_MINUTES := {"hotel_room": 30, "hotel_twin": 45, "hotel_suite": 60}
const LINEN_SETS := {"hotel_room": 1, "hotel_twin": 1, "hotel_suite": 2}
const CLEANERS := {"cleaning": {"parallel": 1, "daily": 12}, "hotel_laundry": {"parallel": 4, "daily": 40}}
const LOBBY_PARALLEL := 4
const CHECKIN_MS := 90_000
const QUEUE_WARN_MS := 600_000
const QUEUE_CANCEL_MS := 1_800_000
const ROOM_WAIT_WARN_MS := 600_000
const ROOM_WAIT_CANCEL_MS := 3_600_000
const BOOKING_HOUR_MS := 9 * 3_600_000
const NOSHOW_HOUR_MS := 23 * 3_600_000
const HORIZON_DAYS := 7
const NOSHOW_RATE := 0.2
const COMPENSATION_RATE := 0.2
const TICK_MS := 10_000

var sim
## Tests switch the 09:00 demand roll off to drive bookings by hand. Not saved; the game always books.
var auto_booking := true
var _rooms_epoch := -1
var _rooms: Array = []
var _lobbies: Array = []
var _cleaners: Array = []


func _init(simulation) -> void:
	sim = simulation


# ---------------------------------------------------------------- state helpers

func state() -> Dictionary:
	if sim.hotel.is_empty():
		sim.hotel = {"bookings": {}, "rolled": {}, "sameDay": {}, "queues": {}, "serving": {}, "jobs": {}, "dirty": [],
			"cleanedToday": {}, "linen": {"clean": 0, "dirty": 0, "day": -1}, "kpi": {}, "nextBookingId": 1}
	return sim.hotel


func _refresh_indexes() -> void:
	if _rooms_epoch == int(sim.facility_epoch):
		return
	_rooms_epoch = int(sim.facility_epoch)
	_rooms.clear()
	_lobbies.clear()
	_cleaners.clear()
	var ids: Array = sim.facilities.keys()
	ids.sort()
	for id in ids:
		var definition_id := str(sim.facilities[id].definitionId)
		if ROOM_IDS.has(definition_id):
			_rooms.append(int(id))
		elif definition_id == "hotel_lobby":
			_lobbies.append(int(id))
		elif CLEANERS.has(definition_id):
			_cleaners.append(int(id))


func has_hotel() -> bool:
	_refresh_indexes()
	return not _rooms.is_empty() or not sim.hotel.is_empty()


static func room_state(facility: Dictionary) -> String:
	return str(facility.get("roomState", "Ready"))


func _set_room_state(room_id: int, value: String) -> void:
	var facility: Dictionary = sim.facilities.get(room_id, {})
	if facility.is_empty() or room_state(facility) == value:
		return
	facility["roomState"] = value
	sim.touch_facilities()


func _operating(facility_id: int) -> bool:
	var facility: Dictionary = sim.facilities.get(facility_id, {})
	return not facility.is_empty() and str(facility.state) == "Operating"


func _open_lobbies() -> Array:
	var open: Array = []
	for lobby_id in _lobbies:
		if _operating(lobby_id) and float(sim.facilities[lobby_id].get("utilityRate", 1.0)) >= 0.9:
			open.append(lobby_id)
	return open


func bookings_sorted() -> Array:
	var list: Array = state().bookings.values()
	list.sort_custom(func(a, b): return int(a.id) < int(b.id))
	return list


func _booking(booking_id: int) -> Dictionary:
	return state().bookings.get(str(booking_id), {})


static func _active_status(status: String) -> bool:
	return status in ["Confirmed", "CheckedIn"]


## Day numbers start at 1 (Simulation.day_number), so day d begins at (d - 1) days.
func day_start_ms(day: int) -> int:
	return (day - 1) * int(sim.DAY_MS)


func _room_free(room_id: int, first_day: int, nights: int) -> bool:
	for booking in state().bookings.values():
		if int(booking.roomId) != room_id or not _active_status(str(booking.status)):
			continue
		if first_day < int(booking.departureDay) and first_day + nights > int(booking.arrivalDay):
			return false
	return true


## Room-and-day random series (spec: 部屋ごと・日ごとの乱数系列), reproducible after load without saving it.
func _room_rng(room_id: int, day: int, salt: int) -> RandomNumberGenerator:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash([int(sim.seed), room_id, day, salt])
	return generator


# ---------------------------------------------------------------- main loop

## Called by Simulation.step_second every TICK_MS. Returns quickly when the building has no hotel.
func tick() -> void:
	if not has_hotel():
		return
	var minute_ms: int = int(sim.time_ms) % int(sim.DAY_MS)
	if minute_ms < TICK_MS:
		_start_of_day()
	if auto_booking and minute_ms >= BOOKING_HOUR_MS and minute_ms < BOOKING_HOUR_MS + TICK_MS:
		generate_bookings()
	if minute_ms >= NOSHOW_HOUR_MS and minute_ms < NOSHOW_HOUR_MS + TICK_MS:
		_mark_no_shows()
	_spawn_arrivals()
	_advance_lobbies()
	_advance_room_waits()
	_advance_cleaning()
	if int(sim.time_ms) % 60_000 == 0:
		_cancel_orphaned_parties()


## A spawned party that never reached the lobby (all members gave up / were removed) frees its room.
func _cancel_orphaned_parties() -> void:
	var pending: Array = []
	for booking in bookings_sorted():
		if str(booking.status) == "Confirmed" and bool(booking.spawned):
			pending.append(booking)
	if pending.is_empty():
		return
	var alive := {}
	for person in sim.persons.values():
		alive[int(person.get("bookingId", 0))] = true
	for booking in pending:
		if not alive.has(int(booking.id)):
			_cancel(booking, "party_lost", false)


func _start_of_day() -> void:
	var hotel := state()
	var today: int = sim.day_number()
	if int(hotel.linen.day) == today:
		return
	bill_nights()
	_record_kpi_day(today - 1)
	var clean := 0
	for cleaner_id in _cleaners:
		if _operating(cleaner_id):
			clean += int(CLEANERS[str(sim.facilities[cleaner_id].definitionId)].daily)
	hotel["linen"] = {"clean": clean, "dirty": 0, "day": today}
	hotel["cleanedToday"] = {}
	for key in hotel.bookings.keys():
		var booking: Dictionary = hotel.bookings[key]
		if not _active_status(str(booking.status)) and int(booking.departureDay) < today - HORIZON_DAYS:
			hotel.bookings.erase(key)


## 00:00: every checked-in booking pays the night that just ended, once (paidNights). A night whose check-in
## came after midnight is paid at check-out (actual stay day, spec 実泊日に再割当).
func bill_nights() -> void:
	var night: int = sim.day_number() - 1
	for booking in bookings_sorted():
		if str(booking.status) != "CheckedIn":
			continue
		if night >= int(booking.arrivalDay) and night < int(booking.departureDay):
			_charge_night(booking, night)


func _charge_night(booking: Dictionary, night: int) -> void:
	var paid: Array = booking.paidNights
	for value in paid:
		if int(value) == night:
			return
	paid.append(night)
	var room: Dictionary = sim.facilities.get(int(booking.roomId), {})
	var rate := float(sim.definitions[str(booking.definitionId)].variableCostRate) if sim.definitions.has(str(booking.definitionId)) else 0.18
	sim.add_ledger("sales", int(booking.ratePerNight), int(booking.roomId), "hotel night %d booking %d" % [night, int(booking.id)])
	sim.add_ledger("variable_cost", -int(round(float(booking.ratePerNight) * rate)), int(booking.roomId))
	var kpi := _kpi_day(night)
	kpi["soldNights"] = int(kpi.soldNights) + 1
	kpi["roomRevenue"] = int(kpi.roomRevenue) + int(booking.ratePerNight)
	if not room.is_empty():
		room["customersToday"] = int(room.get("customersToday", 0)) + 1


# ---------------------------------------------------------------- bookings

func _hotel_attraction(room: Dictionary) -> float:
	return float(sim.economy.attraction(room))


## 09:00: book up to 7 days ahead. Each (room, day) is rolled once; today also gets one same-day roll.
func generate_bookings() -> void:
	var hotel := state()
	var today: int = sim.day_number()
	var lobbies := _open_lobbies()
	if lobbies.is_empty():
		return
	var legacy_rooms := _legacy_guest_rooms()
	for room_id in _rooms:
		var room: Dictionary = sim.facilities[room_id]
		if legacy_rooms.has(room_id) or str(room.state) != "Operating" or float(room.get("utilityRate", 1.0)) < 0.9:
			continue
		var route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), sim.building.facility_entrance_floor(room), sim.building.facility_entrance_x(room))
		if not bool(route.get("ok", false)):
			continue
		room["accessSec"] = float(route.cost)
		var attraction := _hotel_attraction(room)
		var key := str(room_id)
		var rolled_to := int(hotel.rolled.get(key, today))
		var days: Array = []
		if int(hotel.sameDay.get(key, -1)) != today:
			hotel.sameDay[key] = today
			days.append([today, 1])
		for day in range(maxi(rolled_to + 1, today + 1), today + HORIZON_DAYS + 1):
			days.append([day, 0])
		hotel.rolled[key] = today + HORIZON_DAYS
		for entry in days:
			_roll_booking(room, int(entry[0]), int(entry[1]), attraction)


## Rooms still holding guests from saves made before VC-16 (no bookingId): they settle the old way at check-out
## and the room takes no new booking until they leave.
func _legacy_guest_rooms() -> Dictionary:
	var rooms := {}
	for person in sim.persons.values():
		if str(person.kind) == "guest" and int(person.get("bookingId", 0)) == 0 and int(person.homeId) != 0:
			rooms[int(person.homeId)] = true
	return rooms


func _roll_booking(room: Dictionary, day: int, salt: int, attraction: float) -> void:
	var room_id := int(room.id)
	var generator := _room_rng(room_id, day, salt)
	var p := clampf(0.10 + 0.007 * attraction, 0.0, 0.85)
	if not sim.is_weekday(day):
		p = minf(p * 1.15, 0.95)
	var roll := generator.randf()
	var nights_roll := generator.randf()
	var arrive_minute := generator.randi_range(900, 1320)
	var depart_minute := generator.randi_range(420, 660)
	if roll >= p:
		return
	var nights := 1 if nights_roll < 0.6 else (2 if nights_roll < 0.9 else 3)
	while nights > 0 and not _room_free(room_id, day, nights):
		nights -= 1
	if nights == 0:
		return
	var arrive_ms: int = day_start_ms(day) + arrive_minute * 60_000
	if arrive_ms < int(sim.time_ms):
		arrive_ms = int(sim.time_ms) + 60_000
	create_booking(room_id, day, nights, arrive_ms, day_start_ms(day + nights) + depart_minute * 60_000)


## Creates a Confirmed booking (price fixed at booking time). Returns {} when the nights overlap another booking
## (HOT-01) or the room is not a hotel room.
func create_booking(room_id: int, arrival_day: int, nights: int, arrive_ms: int, checkout_ms: int) -> Dictionary:
	var room: Dictionary = sim.facilities.get(room_id, {})
	if room.is_empty() or not ROOM_IDS.has(str(room.definitionId)) or nights < 1 or not _room_free(room_id, arrival_day, nights):
		return {}
	var definition: Dictionary = sim.definitions[str(room.definitionId)]
	var rate := clampf(float(room.get("priceRate", 1.0)), 0.5, 1.5)
	var hotel := state()
	var id := int(hotel.get("nextBookingId", 1))
	hotel["nextBookingId"] = id + 1
	var booking := {
		"id": id, "roomId": room_id, "definitionId": str(room.definitionId),
		"partySize": maxi(1, int(definition.visitorCapacity)),
		"arrivalDay": arrival_day, "departureDay": arrival_day + nights,
		"ratePerNight": int(round(float(definition.ticketPriceYen) * rate)),
		"status": "Confirmed", "paidNights": [], "arriveMs": arrive_ms, "checkoutMs": checkout_ms,
		"spawned": false, "lobbyId": 0, "queuedMs": -1, "deskDone": false, "deskDoneMs": -1, "warned": false,
	}
	hotel.bookings[str(id)] = booking
	return booking


func _spawn_arrivals() -> void:
	for booking in bookings_sorted():
		if str(booking.status) != "Confirmed" or bool(booking.spawned) or int(booking.arriveMs) > int(sim.time_ms):
			continue
		var lobby_id := _choose_lobby()
		if lobby_id == 0:
			continue  # no open lobby yet: they may still come before 23:00, else NoShow
		booking["spawned"] = true
		booking["lobbyId"] = lobby_id
		for i in int(booking.partySize):
			var guest: Dictionary = sim.agents.spawn("guest", {"homeId": int(booking.roomId), "bookingId": int(booking.id)})
			guest["checkoutMs"] = int(booking.checkoutMs) + i * 60_000
			guest["payer"] = i == 0
			sim.agents.send_to_facility(guest, lobby_id, "checkin")


func _choose_lobby() -> int:
	var best := 0
	var best_load := 1 << 30
	for lobby_id in _open_lobbies():
		var load := int(state().queues.get(str(lobby_id), []).size()) + int(state().serving.get(str(lobby_id), []).size())
		if load < best_load:
			best = lobby_id
			best_load = load
	return best


func _mark_no_shows() -> void:
	var today: int = sim.day_number()
	for booking in bookings_sorted():
		if str(booking.status) == "Confirmed" and not bool(booking.spawned) and int(booking.arrivalDay) <= today:
			booking["status"] = "NoShow"
			var fee := int(round(float(booking.ratePerNight) * NOSHOW_RATE))
			sim.add_ledger("hotel_noshow", fee, int(booking.roomId), "no-show booking %d" % int(booking.id))
			_kpi_day(today)["noShows"] = int(_kpi_day(today).noShows) + 1


# ---------------------------------------------------------------- lobby / check-in

## A guest reached the lobby. The party joins the check-in queue with its first member; members arriving after
## the party checked in go straight to the room.
func on_guest_at_lobby(person: Dictionary) -> void:
	var booking := _booking(int(person.get("bookingId", 0)))
	person["state"] = "Lobby"
	person["restSinceMs"] = sim.time_ms
	if booking.is_empty() or str(booking.status) != "Confirmed" and str(booking.status) != "CheckedIn":
		sim.agents.go_exit(person)
		return
	if str(booking.status) == "CheckedIn":
		sim.agents.send_to_facility(person, int(booking.roomId), "home")
		return
	if int(booking.queuedMs) < 0:
		booking["queuedMs"] = sim.time_ms
		var queue: Array = state().queues.get(str(booking.lobbyId), [])
		queue.append(int(booking.id))
		state().queues[str(booking.lobbyId)] = queue


func _advance_lobbies() -> void:
	var hotel := state()
	var lobby_keys: Array = hotel.queues.keys() + hotel.serving.keys()
	var seen := {}
	lobby_keys.sort()
	for key in lobby_keys:
		if seen.has(key):
			continue
		seen[key] = true
		var serving: Array = hotel.serving.get(key, [])
		var still: Array = []
		for entry in serving:
			var booking := _booking(int(entry[0]))
			if booking.is_empty() or str(booking.status) != "Confirmed":
				continue
			if int(entry[1]) <= int(sim.time_ms):
				booking["deskDone"] = true
				booking["deskDoneMs"] = sim.time_ms
				_try_check_in(booking)
			else:
				still.append(entry)
		var queue: Array = hotel.queues.get(key, [])
		var waiting: Array = []
		for booking_id in queue:
			var booking := _booking(int(booking_id))
			if booking.is_empty() or str(booking.status) != "Confirmed":
				continue
			var waited := int(sim.time_ms) - int(booking.queuedMs)
			if still.size() < LOBBY_PARALLEL and _operating(int(key)):
				still.append([int(booking_id), int(sim.time_ms) + CHECKIN_MS])
				_kpi_day(sim.day_number())["maxCheckinWaitMs"] = maxi(int(_kpi_day(sim.day_number()).maxCheckinWaitMs), waited)
				continue
			if waited > QUEUE_CANCEL_MS:
				_cancel(booking, "checkin_queue", false)
				continue
			if waited > QUEUE_WARN_MS and not bool(booking.warned):
				booking["warned"] = true
				sim.notify("warning", "HOTEL_CHECKIN_WAIT", "ホテルロビーのチェックイン待ちが10分を超えました。ロビーを増設してください。", {"facilityId": int(key)})
			waiting.append(int(booking_id))
		hotel.serving[key] = still
		hotel.queues[key] = waiting
		if still.is_empty():
			hotel.serving.erase(key)
		if waiting.is_empty():
			hotel.queues.erase(key)


func _try_check_in(booking: Dictionary) -> bool:
	var room_id := int(booking.roomId)
	var room: Dictionary = sim.facilities.get(room_id, {})
	if room.is_empty() or str(room.state) in ["Closing", "Closed"]:
		_cancel(booking, "room_removed", true)
		return false
	if room_state(room) != "Ready":
		return false
	booking["status"] = "CheckedIn"
	_set_room_state(room_id, "Occupied")
	for person in _party(booking):
		if str(person.state) == "Lobby":
			sim.agents.send_to_facility(person, room_id, "home")
	return true


## Desk done but the room is still dirty / being cleaned: wait in the lobby, warn after 10 min, cancel with 20 %
## compensation after 60 min (spec 清掃遅延).
func _advance_room_waits() -> void:
	for booking in bookings_sorted():
		if str(booking.status) != "Confirmed" or not bool(booking.deskDone):
			continue
		if _try_check_in(booking):
			continue
		if str(booking.status) != "Confirmed":
			continue
		var waited := int(sim.time_ms) - int(booking.deskDoneMs)
		if waited > ROOM_WAIT_CANCEL_MS:
			_cancel(booking, "room_not_ready", true)
		elif waited > ROOM_WAIT_WARN_MS and not bool(booking.get("roomWarned", false)):
			booking["roomWarned"] = true
			sim.notify("warning", "HOTEL_ROOM_NOT_READY", "清掃が間に合わず、宿泊客がロビーで待っています。清掃室を増やしてください。", {"facilityId": int(booking.roomId)})


func _party(booking: Dictionary) -> Array:
	var party: Array = []
	var ids: Array = sim.persons.keys()
	ids.sort()
	for id in ids:
		var person: Dictionary = sim.persons[id]
		if int(person.get("bookingId", 0)) == int(booking.id):
			party.append(person)
	return party


func _cancel(booking: Dictionary, reason: String, compensate: bool) -> void:
	if not _active_status(str(booking.status)):
		return
	booking["status"] = "Cancelled"
	booking["cancelReason"] = reason
	if compensate:
		var amount := int(round(float(booking.ratePerNight) * COMPENSATION_RATE))
		sim.add_ledger("hotel_compensation", -amount, int(booking.roomId), "booking %d %s" % [int(booking.id), reason])
	var kpi := _kpi_day(sim.day_number())
	kpi["cancelled"] = int(kpi.cancelled) + 1
	for person in _party(booking):
		person["bookingId"] = 0
		person["homeId"] = 0
		person["evicted"] = true
		if str(person.state) == "Outside":
			sim.agents.delete_person(person)
		elif str(person.state) == "Lobby":
			sim.agents.go_exit(person)
		else:
			person["after"] = "exit"


# ---------------------------------------------------------------- check-out / removal

## First party member to wake for check-out closes the booking: unpaid nights are charged (once), the room
## becomes Dirty and joins the cleaning queue.
func on_guest_checkout(person: Dictionary) -> void:
	var booking := _booking(int(person.get("bookingId", 0)))
	if booking.is_empty() or str(booking.status) != "CheckedIn":
		return
	for night in range(int(booking.arrivalDay), int(booking.departureDay)):
		if night < int(sim.day_number()):
			_charge_night(booking, night)
	_check_out(booking)


func _check_out(booking: Dictionary) -> void:
	booking["status"] = "CheckedOut"
	var room_id := int(booking.roomId)
	if not sim.facilities.has(room_id):
		return
	_set_room_state(room_id, "Dirty")
	var dirty: Array = state().dirty
	if not dirty.has(room_id):
		dirty.append(room_id)


## Room removal / closure: future bookings are cancelled with compensation, a checked-in stay ends (nights
## already slept were billed at 00:00), the room leaves the cleaning queue.
func on_room_closing(room_id: int) -> void:
	if sim.hotel.is_empty() or not ROOM_IDS.has(str(sim.facilities.get(room_id, {}).get("definitionId", ""))):
		return
	for booking in bookings_sorted():
		if int(booking.roomId) != room_id:
			continue
		if str(booking.status) == "CheckedIn":
			booking["status"] = "CheckedOut"
			booking["cancelReason"] = "room_removed"
		elif str(booking.status) == "Confirmed":
			_cancel(booking, "room_removed", true)
	state().dirty.erase(room_id)
	state().jobs.erase(str(room_id))
	_set_room_state(room_id, "Offline")


func on_facility_erased(facility_id: int) -> void:
	if sim.hotel.is_empty():
		return
	on_room_closing(facility_id)
	var hotel := state()
	for booking in bookings_sorted():
		if int(booking.lobbyId) == facility_id and str(booking.status) == "Confirmed" and not bool(booking.deskDone):
			_cancel(booking, "lobby_removed", true)
	hotel.queues.erase(str(facility_id))
	hotel.serving.erase(str(facility_id))
	hotel.rolled.erase(str(facility_id))
	hotel.sameDay.erase(str(facility_id))


# ---------------------------------------------------------------- cleaning

func _advance_cleaning() -> void:
	var hotel := state()
	var job_keys: Array = hotel.jobs.keys()
	job_keys.sort()
	for key in job_keys:
		var job: Dictionary = hotel.jobs[key]
		if int(job.endMs) <= int(sim.time_ms):
			hotel.jobs.erase(key)
			hotel.linen["dirty"] = int(hotel.linen.dirty) + int(job.linen)
			_set_room_state(int(job.roomId), "Ready")
			_kpi_day(sim.day_number())["cleaned"] = int(_kpi_day(sim.day_number()).cleaned) + 1
	if hotel.dirty.is_empty():
		return
	for cleaner_id in _cleaners:
		if not _operating(cleaner_id) or float(sim.facilities[cleaner_id].get("utilityRate", 1.0)) < 0.9:
			continue
		var spec: Dictionary = CLEANERS[str(sim.facilities[cleaner_id].definitionId)]
		while not hotel.dirty.is_empty():
			var active := 0
			for job in hotel.jobs.values():
				if int(job.cleanerId) == cleaner_id:
					active += 1
			var done_today := int(hotel.cleanedToday.get(str(cleaner_id), 0))
			if active >= int(spec.parallel) or done_today >= int(spec.daily):
				break
			var room_id := int(hotel.dirty[0])
			var room: Dictionary = sim.facilities.get(room_id, {})
			if room.is_empty():
				hotel.dirty.pop_front()
				continue
			var sets := int(LINEN_SETS.get(str(room.definitionId), 1))
			if int(hotel.linen.clean) < sets:
				return
			hotel.dirty.pop_front()
			hotel.linen["clean"] = int(hotel.linen.clean) - sets
			hotel.cleanedToday[str(cleaner_id)] = done_today + 1
			hotel.jobs[str(room_id)] = {"roomId": room_id, "cleanerId": cleaner_id, "startMs": sim.time_ms,
				"endMs": int(sim.time_ms) + int(CLEANING_MINUTES.get(str(room.definitionId), 30)) * 60_000, "linen": sets}
			_set_room_state(room_id, "Cleaning")


# ---------------------------------------------------------------- KPIs

func _kpi_day(day: int) -> Dictionary:
	var kpi: Dictionary = state().kpi
	var key := str(day)
	if not kpi.has(key):
		kpi[key] = {"soldNights": 0, "roomRevenue": 0, "sellableNights": 0, "noShows": 0, "cancelled": 0, "cleaned": 0, "maxCheckinWaitMs": 0}
		var keys: Array = kpi.keys()
		keys.sort_custom(func(a, b): return int(a) < int(b))
		while keys.size() > 14:
			kpi.erase(keys.pop_front())
	return kpi[key]


func _record_kpi_day(day: int) -> void:
	var sellable := 0
	for room_id in _rooms:
		if str(sim.facilities[room_id].state) == "Operating":
			sellable += 1
	_kpi_day(day)["sellableNights"] = sellable


## ADR = room revenue / paid room nights, occupancy = sold / sellable, RevPAR = revenue / sellable;
## a zero denominator gives null (missing), never 0.
func kpis(day: int) -> Dictionary:
	var k: Dictionary = state().kpi.get(str(day), {})
	var sold := int(k.get("soldNights", 0))
	var sellable := int(k.get("sellableNights", 0))
	var revenue := int(k.get("roomRevenue", 0))
	return {"day": day, "soldNights": sold, "sellableNights": sellable, "roomRevenue": revenue,
		"adr": null if sold == 0 else float(revenue) / sold,
		"occupancy": null if sellable == 0 else float(sold) / sellable,
		"revpar": null if sellable == 0 else float(revenue) / sellable,
		"noShows": int(k.get("noShows", 0)), "cancelled": int(k.get("cancelled", 0)), "cleaned": int(k.get("cleaned", 0))}


# ---------------------------------------------------------------- invariants

func validate() -> String:
	if sim.hotel.is_empty():
		return ""
	var nights := {}
	var checked_in_rooms := {}
	for booking in state().bookings.values():
		var status := str(booking.status)
		if _active_status(status):
			for night in range(int(booking.arrivalDay), int(booking.departureDay)):
				var key := "%d:%d" % [int(booking.roomId), night]
				if nights.has(key):
					return "HOTEL_DOUBLE_BOOKING:%s" % key
				nights[key] = true
		if status == "CheckedIn":
			checked_in_rooms[int(booking.roomId)] = true
		for night in booking.paidNights:
			if int(night) < int(booking.arrivalDay) or int(night) >= int(booking.departureDay):
				return "HOTEL_PAID_NIGHT_OUT_OF_STAY:%d" % int(booking.id)
		if (booking.paidNights as Array).size() != _unique_count(booking.paidNights):
			return "HOTEL_NIGHT_PAID_TWICE:%d" % int(booking.id)
	for room_id in _rooms:
		if room_state(sim.facilities[room_id]) == "Occupied" and not checked_in_rooms.has(room_id):
			return "HOTEL_OCCUPIED_WITHOUT_BOOKING:%d" % room_id
	return ""


static func _unique_count(values: Array) -> int:
	var seen := {}
	for value in values:
		seen[int(value)] = true
	return seen.size()
