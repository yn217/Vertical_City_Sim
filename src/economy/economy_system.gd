extends RefCounted

## Minimum attraction (0-100, see attraction()) before a graded office signs a tenant. Design defaults, spec review.
const GRADE_MIN_ATTRACTION := {"office_b": 50.0, "office_a": 58.0, "office_s": 66.0}
## Ledger reporting, recruitment/contracts, demand, utilities, satisfaction and rank.

const CONTRACT_DAYS: int = 7
const SEVERE_WAIT_MS: int = 100_000
const HOUR_WEIGHTS := [0.02, 0.02, 0.02, 0.02, 0.02, 0.02, 0.4, 0.4, 0.4, 0.8, 0.8, 1.4, 1.4, 1.4, 1.0, 1.0, 1.0, 1.5, 1.5, 1.5, 0.6, 0.6, 0.6, 0.05]
const POWER_PER_PLANT_KW: int = 200
const WATER_PER_PLANT: int = 100
const BASE_POWER_KW: int = 50
const BASE_WATER: int = 20
const ELEVATOR_POWER_KW: int = 10

var sim


func _init(simulation) -> void:
	sim = simulation


func empty_day_report(day: int) -> Dictionary:
	return {"day": day, "sales": 0, "rent": 0, "variableCost": 0, "fixedCost": 0, "construction": 0, "termination": 0, "customers": 0, "waits": 0, "severeWaits": 0}


func on_ledger(entry: Dictionary) -> void:
	var amount := int(entry.amountYen)
	match str(entry.category):
		"sales":
			sim.day_report["sales"] = int(sim.day_report.sales) + amount
			sim.day_report["customers"] = int(sim.day_report.customers) + 1
		"variable_cost":
			sim.day_report["variableCost"] = int(sim.day_report.variableCost) + amount
		"rent":
			sim.day_report["rent"] = int(sim.day_report.rent) + amount
		"fixed_cost":
			sim.day_report["fixedCost"] = int(sim.day_report.fixedCost) + amount
		"construction":
			sim.day_report["construction"] = int(sim.day_report.construction) + amount
		"termination":
			sim.day_report["termination"] = int(sim.day_report.termination) + amount


static func operating_profit(report: Dictionary) -> int:
	return int(report.sales) + int(report.rent) + int(report.variableCost) + int(report.fixedCost)


func on_wait(waited_ms: int) -> void:
	sim.day_report["waits"] = int(sim.day_report.get("waits", 0)) + 1
	if waited_ms >= SEVERE_WAIT_MS:
		sim.day_report["severeWaits"] = int(sim.day_report.get("severeWaits", 0)) + 1


var _eligible_epoch := -1
var _eligible: Array = []


func accrue_operable_time(step_ms: int) -> void:
	# Hot path (every simulated second): the eligible list is rebuilt only when sim.facility_epoch changes
	# (any add/remove or change of state / accessSec sign / completedAtMs), in facilities order.
	if _eligible_epoch != sim.facility_epoch:
		_eligible.clear()
		for facility in sim.facilities.values():
			var state: Variant = facility.get("state", "")
			if state != "Operating" and state != "Vacant":
				continue
			if facility.get("completedAtMs", -1) < 0:
				continue
			if facility.get("accessSec", -1.0) < 0.0:
				continue
			_eligible.append(facility)
		_eligible_epoch = sim.facility_epoch
	for facility in _eligible:
		facility["fixedCostEligibleMsToday"] = int(facility.get("fixedCostEligibleMsToday", 0)) + step_ms


# ---------------------------------------------------------------- facilities

func is_open(definition: Dictionary, minute: int) -> bool:
	# Typhoon closes rooftop facilities (INFRASTRUCTURE_RESILIENCE_SPEC).
	if bool(definition.get("roofOnly", false)) and sim.event_system.weather() == "typhoon":
		return false
	for interval in definition.openingIntervals:
		var days := str(interval.get("days", "all"))
		var weekdays: Array = interval.get("weekdays", [])
		var weekday_index: int = (sim.day_number() - 1) % 7
		if not weekdays.is_empty() and not weekdays.has(weekday_index):
			continue
		if days == "weekday" and not sim.is_weekday():
			continue
		if days == "weekend" and sim.is_weekday():
			continue
		if days == "listed" and weekdays.is_empty():
			continue
		if minute >= int(interval.startMinute) and minute < int(interval.endMinute):
			return true
	return false


func effective_capacity(facility: Dictionary) -> int:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	return int(floor(float(definition.visitorCapacity) * float(facility.get("utilityRate", sim.utility.get("ratio", 1.0)))))


func rating(facility: Dictionary) -> float:
	var total := 0.0
	var count := 0
	for sample in facility.samples:
		if sim.day_number() - int(sample[0]) < 3:
			total += float(sample[1])
			count += int(sample[2])
	var value := 70.0 if count == 0 else total / count
	var ratio := float(facility.get("utilityRate", sim.utility.get("ratio", 1.0)))
	if ratio < 1.0:
		value -= minf(30.0, (1.0 - ratio) * 100.0)
	return clampf(value, 0.0, 100.0)


func crowding_percent() -> float:
	var congestion_basis := 0
	for facility in sim.facilities.values():
		if str(facility.state) in ["Constructing", "BlockedAccess", "Closed", "Closing", "Removed"]:
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		congestion_basis += int(definition.get("visitorCapacity", 0)) + int(definition.get("contractCapacity", 0))
	if congestion_basis <= 0:
		return 0.0
	return clampf(100.0 * float(sim.people_in_building()) / float(congestion_basis), 0.0, 100.0)


func ambient_noise(floor_number: int, x: float) -> float:
	var total := 0.0
	var target_floor_index: int = sim.floor_index(floor_number)
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating":
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var emission := float(definition.get("noiseEmission", 0))
		if emission <= 0.0:
			continue
		var source_x := float(facility.x) + float(definition.widthCells) * 0.5
		var horizontal_distance := absf(x - source_x)
		var floor_distance := absf(float(target_floor_index - sim.floor_index(int(facility.floor))))
		if horizontal_distance > 4.0 or floor_distance > 2.0:
			continue
		var horizontal_factor := 1.0 - horizontal_distance / 4.0
		var vertical_factor := 1.0 - floor_distance / 2.0
		total += emission * horizontal_factor * vertical_factor
	return clampf(total, 0.0, 100.0)


func add_sample(facility: Dictionary, value: float) -> void:
	var day: int = sim.day_number()
	var samples: Array = facility.samples
	if samples.is_empty() or int(samples[-1][0]) != day:
		samples.append([day, 0.0, 0])
	samples[-1][1] = float(samples[-1][1]) + clampf(value, 0.0, 100.0)
	samples[-1][2] = int(samples[-1][2]) + 1
	while samples.size() > 3:
		samples.pop_front()


## A = 0.4P + 0.3S + 0.2C + 0.1R (ECONOMY_BALANCE_SPEC 2).
func attraction(facility: Dictionary) -> float:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var base := int(definition.baseRentYenPerDay)
	var price_ratio := 1.0
	if base > 0:
		price_ratio = float(facility.get("rentSetting", base)) / float(base)
	var p := clampf(150.0 - 100.0 * price_ratio, 0.0, 100.0)
	var s := rating(facility)
	var access := float(facility.get("accessSec", -1.0))
	var c := 0.0 if access < 0.0 else 100.0 * exp(-access / 300.0)
	return 0.4 * p + 0.3 * s + 0.2 * c + 0.1 * float(sim.region_demand)


func record_visit(facility: Dictionary, price: int) -> void:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if str(definition.lifecycleKind) == "directly_operated":
		sim.add_ledger("sales", price, int(facility.id))
		sim.add_ledger("variable_cost", -int(round(float(price) * float(definition.variableCostRate))), int(facility.id))
	else:
		# Rental shop sales are the tenant's reference figures, never owner income.
		facility["referenceSales"] = int(facility.get("referenceSales", 0)) + int(definition.ticketPriceYen)
	facility["customersToday"] = int(facility.get("customersToday", 0)) + 1


# ---------------------------------------------------------------- contracts

func recruit() -> void:
	var ids: Array = sim.facilities.keys()
	ids.sort()
	for id in ids:
		var facility: Dictionary = sim.facilities[id]
		if str(facility.state) != "Vacant":
			continue
		if float(facility.get("utilityRate", sim.utility.get("ratio", 1.0))) < 0.9:
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if str(definition.lifecycleKind) != "rental":
			continue
		var entrance_floor: int = sim.building.facility_entrance_floor(facility)
		var entrance_x: float = sim.building.facility_entrance_x(facility)
		if not sim.transport.is_reachable(entrance_floor, entrance_x):
			continue
		var route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), entrance_floor, entrance_x)
		if not bool(route.get("ok", false)):
			continue
		facility["accessSec"] = float(route.cost)
		sim.touch_facilities()
		var a := attraction(facility)
		# Graded offices only sign tenants when the space is attractive enough (rating, access, rent).
		if a < float(GRADE_MIN_ATTRACTION.get(str(definition.id), 0.0)):
			continue
		var probability := clampf(0.15 + 0.007 * a, 0.0, 0.9)
		if sim.rng("contracts").randf() < probability:
			start_contract(facility)


## Hotel stays (simplified HOTEL_OPERATION_SPEC, owner request 2026-11-27): once a day each free, reachable room
## with an operating hotel lobby in the building may get a booking, p = clamp(0.10 + 0.007 x attraction, 0, 0.85)
## (x1.15 on weekends, max 0.95). Not yet modelled: check-in queue, cleaning/linen, 7-day calendar, ADR/RevPAR.
func book_hotels() -> void:
	var lobby_open := false
	for facility in sim.facilities.values():
		if str(facility.definitionId) == "hotel_lobby" and str(facility.state) == "Operating":
			lobby_open = true
			break
	if not lobby_open:
		return
	var occupied := {}
	for person in sim.persons.values():
		if str(person.kind) == "guest":
			occupied[int(person.homeId)] = true
	var ids: Array = sim.facilities.keys()
	ids.sort()
	for id in ids:
		var facility: Dictionary = sim.facilities[id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if str(definition.lifecycleKind) != "hotel" or str(facility.state) != "Operating" or occupied.has(int(id)):
			continue
		if float(facility.get("utilityRate", sim.utility.get("ratio", 1.0))) < 0.9:
			continue
		var entrance_floor: int = sim.building.facility_entrance_floor(facility)
		var entrance_x: float = sim.building.facility_entrance_x(facility)
		var route: Dictionary = sim.transport.find_route(int(sim.entrance.floor), float(sim.entrance.x), entrance_floor, entrance_x)
		if not bool(route.get("ok", false)):
			continue
		facility["accessSec"] = float(route.cost)
		sim.touch_facilities()
		var p := clampf(0.10 + 0.007 * attraction(facility), 0.0, 0.85)
		if not sim.is_weekday():
			p = minf(p * 1.15, 0.95)
		if sim.rng("contracts").randf() < p:
			var roll: float = sim.rng("contracts").randf()
			var nights := 1 if roll < 0.6 else (2 if roll < 0.9 else 3)
			sim.agents.spawn_guests(facility, nights)


## Called by a guest party's first member at checkout: room price x nights as sales, 18 % variable cost.
func settle_hotel_stay(facility: Dictionary, nights: int) -> void:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var amount := int(definition.ticketPriceYen) * maxi(1, nights)
	sim.add_ledger("sales", amount, int(facility.id))
	sim.add_ledger("variable_cost", -int(round(float(amount) * float(definition.variableCostRate))), int(facility.id))
	facility["customersToday"] = int(facility.get("customersToday", 0)) + 1


func start_contract(facility: Dictionary) -> Dictionary:
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	if str(definition.lifecycleKind) != "rental" or str(facility.state) != "Vacant":
		return {}
	var id: int = sim.take_id("contract")
	var contract := {"id": id, "facilityId": int(facility.id), "rent": int(facility.get("rentSetting", definition.baseRentYenPerDay)), "startMs": sim.time_ms, "daysLeft": CONTRACT_DAYS, "lowDays": 0, "leaving": false, "people": 0}
	sim.contracts[id] = contract
	facility["contractId"] = id
	facility["state"] = "Operating"
	sim.touch_facilities()
	sim.agents.spawn_contract_people(contract, facility)
	if not bool(sim.flags.get("firstContract", false)):
		sim.flags["firstContract"] = true
		sim.notify("success", "FIRST_CONTRACT", "初めての入居契約が成立しました！ %s（%dF）の賃料収入が始まります。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})
	else:
		sim.notify("info", "NEW_TENANT", "%s（%dF）に新しいテナントが入居しました。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})
	return contract


func end_contract(contract_id: int, reason: String) -> void:
	if not sim.contracts.has(contract_id):
		return
	var contract: Dictionary = sim.contracts[contract_id]
	var facility: Dictionary = sim.facilities.get(int(contract.facilityId), {})
	sim.contracts.erase(contract_id)
	sim.agents.evict_contract(contract_id)
	if not facility.is_empty():
		facility["contractId"] = 0
		if str(facility.state) == "Operating":
			facility["state"] = "Vacant"
			sim.touch_facilities()
		if reason != "terminated":
			var definition: Dictionary = sim.definitions[str(facility.definitionId)]
			sim.notify("warning", "TENANT_LEFT", "%s（%dF）のテナントが退去しました。満足度・賃料・交通を確認してください。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})


# ---------------------------------------------------------------- daily close

func close_day() -> void:
	var day_start: int = sim.time_ms - sim.DAY_MS
	var closing_day: int = int(sim.day_report.get("day", sim.day_number() - 1))
	var ids: Array = sim.facilities.keys()
	ids.sort()
	for id in ids:
		var facility: Dictionary = sim.facilities[id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if int(facility.completedAtMs) >= 0:
			var eligible_ms := int(facility.get("fixedCostEligibleMsToday", -1))
			if eligible_ms < 0:
				# Legacy saves do not have the per-day accumulator. Keep their former
				# completion-time proration for the day they were first loaded.
				eligible_ms = sim.DAY_MS - clampi(int(facility.completedAtMs) - day_start, 0, sim.DAY_MS)
			_post(closing_day, "fixed_cost", -_prorate(int(definition.fixedCostYenPerDay), eligible_ms), int(id))
		facility["fixedCostEligibleMsToday"] = 0
		var contract_id := int(facility.get("contractId", 0))
		if contract_id != 0:
			var contract: Dictionary = sim.contracts[contract_id]
			var start := maxi(int(contract.startMs), maxi(day_start, int(facility.completedAtMs)))
			var operable_ms: int = sim.DAY_MS - clampi(start - day_start, 0, sim.DAY_MS)
			if str(facility.state) == "BlockedAccess":
				operable_ms = 0
			_post(closing_day, "rent", _prorate(int(contract.rent), operable_ms), int(id))
		facility["customersToday"] = 0
	var elevator_definition: Dictionary = sim.definitions.get("elevator_standard", {})
	var shaft_ids: Array = sim.shafts.keys()
	shaft_ids.sort()
	for id in shaft_ids:
		var shaft: Dictionary = sim.shafts[id]
		if int(shaft.completedAtMs) >= 0:
			var completed_ms: int = sim.DAY_MS - clampi(int(shaft.completedAtMs) - day_start, 0, sim.DAY_MS)
			_post(closing_day, "fixed_cost", -_prorate(int(elevator_definition.get("fixedCostYenPerDay", 20_000)), completed_ms), 0)
	var report: Dictionary = sim.day_report
	report["operatingProfit"] = operating_profit(report)
	var waits: Array = sim.stats.get("dayWaits", [])
	report["avgWaitSec"] = sim.transport.average_sec(waits)
	report["p95WaitSec"] = sim.transport.p95_sec(waits)
	report["population"] = sim.population()
	report["satisfaction"] = average_satisfaction()
	report["revenueCategories"] = revenue_categories()
	report["utilityRatio"] = float(sim.utility.get("ratio", 1.0))
	sim.reports.append(report)
	while sim.reports.size() > 30:
		sim.reports.pop_front()
	sim.stats["dayWaits"] = []
	sim.day_report = empty_day_report(sim.day_number())
	if int(report.operatingProfit) > 0 and not bool(sim.flags.get("firstProfit", false)):
		sim.flags["firstProfit"] = true
		sim.notify("success", "FIRST_PROFIT", "初めての黒字です！ Day %d の営業利益は ¥%s でした。" % [closing_day, _yen(int(report.operatingProfit))])
	_update_contracts()
	_update_cash_deficit_advice()
	_evaluate_rank(report)


func _update_cash_deficit_advice() -> void:
	if sim.has_unlimited_cash():
		sim.stats["cashDeficitDays"] = 0
		sim.stats["cashDeficitAdviceActive"] = false
		return
	if sim.cash >= 0:
		sim.stats["cashDeficitDays"] = 0
		sim.stats["cashDeficitAdviceActive"] = false
		return
	sim.stats["cashDeficitDays"] = int(sim.stats.get("cashDeficitDays", 0)) + 1
	if int(sim.stats.cashDeficitDays) < 3 or bool(sim.stats.get("cashDeficitAdviceActive", false)):
		return
	sim.stats["cashDeficitAdviceActive"] = true
	sim.notify("warning", "CASH_DEFICIT_ADVICE", "資金が3日連続でマイナスです。支出を抑え、賃料設定を見直し、必要なら施設を閉鎖してください。")


func _prorate(amount: int, ms: int) -> int:
	return int(round(float(amount) * float(ms) / float(sim.DAY_MS)))


func _post(day: int, category: String, amount: int, facility_id: int) -> void:
	if amount == 0:
		return
	sim.add_ledger(category, amount, facility_id)
	sim.ledger[-1]["day"] = day


func _update_contracts() -> void:
	var ids: Array = sim.contracts.keys()
	ids.sort()
	for id in ids:
		if not sim.contracts.has(id):
			continue
		var contract: Dictionary = sim.contracts[id]
		var facility: Dictionary = sim.facilities.get(int(contract.facilityId), {})
		if facility.is_empty():
			continue
		if bool(contract.leaving):
			end_contract(int(id), "left")
			continue
		var score := rating(facility)
		contract["lowDays"] = int(contract.lowDays) + 1 if score < 40.0 else 0
		contract["daysLeft"] = int(contract.daysLeft) - 1
		if int(contract.lowDays) >= 3:
			contract["leaving"] = true
			var definition: Dictionary = sim.definitions[str(facility.definitionId)]
			sim.notify("warning", "TENANT_NOTICE", "%s（%dF）から退去予告。満足度が3日連続で40未満です。" % [definition.name, int(facility.floor)], {"facilityId": int(facility.id)})
		elif int(contract.daysLeft) <= 0:
			var renew_probability := clampf(0.15 + 0.007 * attraction(facility) + 0.4, 0.0, 0.98)
			if score >= 40.0 and sim.rng("contracts").randf() < renew_probability:
				contract["daysLeft"] = CONTRACT_DAYS
				contract["rent"] = int(facility.get("rentSetting", contract.rent))
			else:
				contract["leaving"] = true


func average_satisfaction() -> float:
	var total := 0.0
	var count := 0
	for facility in sim.facilities.values():
		if str(facility.state) == "Operating" and not facility.samples.is_empty():
			total += rating(facility)
			count += 1
	return 70.0 if count == 0 else total / count


func revenue_categories() -> int:
	var categories := {}
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating":
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if str(definition.lifecycleKind) in ["rental", "directly_operated", "hotel"]:
			categories[str(definition.category)] = true
	return categories.size()


func _evaluate_rank(report: Dictionary) -> void:
	# Evaluates only the next rank, at most one step per day, three consecutive qualifying days (spec).
	if sim.rank >= sim.MAX_RANK or sim.sandbox:
		return
	var next_rank: int = int(sim.rank) + 1
	var waits := int(report.get("waits", 0))
	var severe_ratio := 0.0 if waits == 0 else float(report.get("severeWaits", 0)) / waits
	var categories_needed := 2 if next_rank <= 3 else 3
	var ok: bool = sim.population() >= int(sim.RANK_POPULATION[next_rank]) and float(report.satisfaction) >= 70.0 and int(report.operatingProfit) >= 0 and severe_ratio <= 0.15 and float(report.utilityRatio) >= 0.9 and int(report.revenueCategories) >= categories_needed
	sim.rank_streak = sim.rank_streak + 1 if ok else 0
	if sim.rank_streak >= 3:
		sim.rank = next_rank
		sim.rank_streak = 0
		var cap: int = mini(int(sim.RANK_FLOOR_LIMITS[next_rank]), int(sim.scenario.get("floorLimits", {}).get("maximum", 25)))
		sim.max_floor = cap
		sim.notify("celebrate", "RANK_UP", "ランク%dに昇格しました！ %dFまで建設でき、新しい施設が解放されました。" % [next_rank, cap])


# ---------------------------------------------------------------- utilities

## INFRASTRUCTURE_RESILIENCE_SPEC: solar = max 150 kW x sin(pi x (hour - 6) / 12) between 06:00 and 18:00,
## times a weather factor (clear 1, cloudy 0.5, rain 0.2). Typhoon uses 0.2 (spec: solar 20 %); snow is not
## in the spec and is treated as cloudy (0.5).
const SOLAR_MAX_KW := 150.0


func solar_output_kw() -> float:
	var hour := float(sim.minute_of_day()) / 60.0
	if hour < 6.0 or hour >= 18.0:
		return 0.0
	var factor := 1.0
	match sim.event_system.weather():
		"typhoon", "rain":
			factor = 0.2
		"snow":
			factor = 0.5
	return SOLAR_MAX_KW * sin(PI * (hour - 6.0) / 12.0) * factor


func evaluate_utilities() -> void:
	var power_plants := 0
	var solar_plants := 0
	var water_plants := 0
	var power_demand := 0
	var water_demand := 0
	var power_items: Array = []
	var water_items: Array = []
	for facility in sim.facilities.values():
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if str(facility.state) != "Operating":
			facility["powerRate"] = 1.0
			facility["waterRate"] = 1.0
			facility["utilityRate"] = 1.0
			continue
		if str(definition.id) == "power":
			power_plants += 1
		elif str(definition.id) == "solar":
			solar_plants += 1
		elif str(definition.id) == "water":
			water_plants += 1
		var power_use := int(definition.powerKw)
		var water_use := int(definition.waterUnitsPerDay)
		power_demand += power_use
		water_demand += water_use
		power_items.append({"key": int(facility.id), "priority": _utility_priority(definition), "demand": power_use})
		water_items.append({"key": int(facility.id), "priority": _utility_priority(definition), "demand": water_use})
	for shaft in sim.shafts.values():
		if str(shaft.lifecycle) == "Operating":
			var elevator_definition: Dictionary = sim.definitions.get(str(shaft.get("typeId", "elevator_standard")), {})
			var elevator_power := int(elevator_definition.get("powerKw", ELEVATOR_POWER_KW))
			power_demand += elevator_power
			power_items.append({"key": "shaft_%d" % int(shaft.id), "priority": 0, "demand": elevator_power})
	var initial_utilities: Dictionary = sim.scenario.get("initialUtilities", {})
	var base_power := float(initial_utilities.get("powerSupplyKw", BASE_POWER_KW))
	var base_water := float(initial_utilities.get("waterSupplyUnitsPerDay", BASE_WATER))
	var power_supply := base_power + float(POWER_PER_PLANT_KW * power_plants) + solar_output_kw() * float(solar_plants)
	var power_rates := _allocate_utility(power_items, float(power_supply))
	var power_ratio := 1.0
	# Water production uses the allocated power rate of water plants, avoiding a circular solve (UTL-02).
	var water_plant_rate := 1.0
	if water_plants > 0:
		var water_plant_power := 0.0
		var water_plant_count := 0
		for facility in sim.facilities.values():
			if str(facility.state) == "Operating" and str(facility.definitionId) == "water":
				water_plant_power += float(power_rates.get(int(facility.id), 1.0))
				water_plant_count += 1
		water_plant_rate = water_plant_power / water_plant_count
	var water_supply := float(base_water) + float(WATER_PER_PLANT * water_plants) * water_plant_rate
	var water_rates := _allocate_utility(water_items, water_supply)
	var water_ratio := 1.0
	var ratio := 1.0
	var power_allocated := 0.0
	var water_allocated := 0.0
	for item in power_items:
		power_allocated += float(item.demand) * float(power_rates.get(item.key, 1.0))
	for item in water_items:
		water_allocated += float(item.demand) * float(water_rates.get(item.key, 1.0))
	power_ratio = 1.0 if power_demand == 0 else power_allocated / power_demand
	water_ratio = 1.0 if water_demand == 0 else water_allocated / water_demand
	ratio = minf(power_ratio, water_ratio)
	for facility in sim.facilities.values():
		var facility_id := int(facility.id)
		var power_rate := float(power_rates.get(facility_id, 1.0))
		var water_rate := float(water_rates.get(facility_id, 1.0))
		facility["powerRate"] = power_rate
		facility["waterRate"] = water_rate
		facility["utilityRate"] = minf(power_rate, water_rate)
	var shortage_detected := false
	var recovered := true
	var lowest_rate := 1.0
	var elevator_power_restricted := false
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating":
			continue
		var facility_rate := float(facility.get("utilityRate", 1.0))
		shortage_detected = shortage_detected or facility_rate < 0.9
		recovered = recovered and facility_rate >= 0.95
		lowest_rate = minf(lowest_rate, facility_rate)
	for shaft in sim.shafts.values():
		if str(shaft.lifecycle) != "Operating":
			continue
		var shaft_rate := float(power_rates.get("shaft_%d" % int(shaft.id), 1.0))
		shortage_detected = shortage_detected or shaft_rate < 0.9
		recovered = recovered and shaft_rate >= 0.95
		lowest_rate = minf(lowest_rate, shaft_rate)
		elevator_power_restricted = elevator_power_restricted or shaft_rate < 0.999
	sim.utility = {"powerSupply": power_supply, "powerDemand": power_demand, "waterSupply": water_supply, "waterDemand": water_demand, "powerRatio": power_ratio, "waterRatio": water_ratio, "ratio": ratio, "powerRates": power_rates, "waterRates": water_rates}
	var changed_shafts: Array = []
	for shaft in sim.shafts.values():
		if str(shaft.lifecycle) != "Operating":
			continue
		var power_restricted := float(power_rates.get("shaft_%d" % int(shaft.id), 1.0)) < 0.999
		if bool(shaft.get("powerRestricted", false)) == power_restricted:
			continue
		shaft["powerRestricted"] = power_restricted
		changed_shafts.append(int(shaft.id))
		if not power_restricted and str(shaft.state) == "Suspended" and not shaft.get("pendingStops", []).is_empty():
			shaft["stops"] = shaft.pendingStops.duplicate()
			shaft["pendingStops"] = []
	if not changed_shafts.is_empty():
		sim.transport.mark_dirty()
		for shaft_id in changed_shafts:
			var shaft: Dictionary = sim.shafts[shaft_id]
			if bool(shaft.get("powerRestricted", false)):
				sim.agents.replan_users_of_transport(shaft_id, false)
				if str(shaft.state) == "Idle" and shaft.passengers.is_empty():
					if sim.transport.has_pending_calls(shaft):
						sim.transport._schedule(shaft, sim.time_ms)
					else:
						shaft["gen"] = int(shaft.gen) + 1
						shaft["state"] = "Suspended"
						shaft["dir"] = 0
				sim.notify("warning", "ELEVATOR_POWER_RESTRICTED", "電力不足のためEV #%dは新規呼びを停止しました。既存の待ち列と乗客を解消してから運休します。" % shaft_id, {"shaftId": shaft_id})
			else:
				if str(shaft.state) == "Suspended":
					shaft["gen"] = int(shaft.gen) + 1
					shaft["state"] = "Idle"
					shaft["dir"] = 0
				sim.notify("info", "ELEVATOR_POWER_RESTORED", "電力が回復し、EV #%dは通常運行に戻ります。" % shaft_id, {"shaftId": shaft_id})
	if shortage_detected and not bool(sim.flags.get("utilityWarning", false)):
		sim.flags["utilityWarning"] = true
		var which := "電力" if power_ratio <= water_ratio else "給水"
		var transport_advice := " EVは既存の待ち列と乗客を運んでから運休します。" if elevator_power_restricted else ""
		sim.notify("warning", "UTILITY_SHORTAGE", "%sが不足しています（最低稼働率 %d%%）。不足した施設は稼働率が下がります。設備を増設してください。%s" % [which, int(lowest_rate * 100.0), transport_advice])
	elif recovered and bool(sim.flags.get("utilityWarning", false)):
		sim.flags["utilityWarning"] = false
		sim.notify("info", "UTILITY_RECOVERED", "設備の供給が回復しました。")


func _utility_priority(definition: Dictionary) -> int:
	var category := str(definition.get("category", ""))
	if category in ["public", "transport", "management", "utility"]:
		return 0
	if category == "residential":
		return 1
	return 2


func _allocate_utility(items: Array, supply: float) -> Dictionary:
	var allocations := {}
	var grouped := {}
	for item in items:
		allocations[item.key] = 1.0
		var demand := float(item.demand)
		if demand <= 0.0:
			continue
		var priority := int(item.priority)
		if not grouped.has(priority):
			grouped[priority] = []
		grouped[priority].append(item)
	var priorities: Array = grouped.keys()
	priorities.sort()
	var remaining := maxf(0.0, supply)
	for priority in priorities:
		var group: Array = grouped[priority]
		var demand := 0.0
		for item in group:
			demand += float(item.demand)
		var rate := minf(1.0, remaining / demand) if demand > 0.0 else 1.0
		for item in group:
			allocations[item.key] = rate
		remaining = maxf(0.0, remaining - demand * rate)
	return allocations


# ---------------------------------------------------------------- demand

func spawn_demand() -> void:
	var minute: int = sim.minute_of_day()
	var total_attraction := 0.0
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating":
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if not str(definition.category) in ["food", "retail"]:
			continue
		if int(definition.visitorCapacity) <= 0 or not is_open(definition, minute):
			continue
		total_attraction += attraction(facility) / 100.0 * sim.event_system.demand_multiplier(str(definition.category))
	if total_attraction <= 0.0:
		return
	var weight: float = HOUR_WEIGHTS[int(minute / 60)]
	if not sim.is_weekday():
		weight *= 1.3
	var requested_lambda: float = 1.0 * weight * total_attraction * sim.demand_coefficient
	var lambda := minf(requested_lambda, 200.0)
	if requested_lambda > lambda:
		sim.stats["demandLambdaOverflow"] = float(sim.stats.get("demandLambdaOverflow", 0.0)) + requested_lambda - lambda
	var count := poisson(lambda)
	if count > 200:
		sim.stats["demandOverflow"] = int(sim.stats.get("demandOverflow", 0)) + count - 200
		count = 200
	for i in count:
		if not sim.agents.spawn_visitor():
			break


func poisson(lambda: float) -> int:
	if lambda <= 0.0:
		return 0
	# Knuth's product method: the initial product is 1 and the draw count is offset by one.
	var limit := exp(-minf(lambda, 200.0))
	var k := 0
	var product := 1.0
	while product > limit:
		k += 1
		product *= minf(sim.rng("demand").randf(), 0.999999999)
	return k - 1


func check_congestion() -> void:
	for shaft in sim.shafts.values():
		var info: Dictionary = sim.transport.shaft_stats(int(shaft.id))
		if (int(info.samples) >= 5 and float(info.averageSec) >= 60.0) or float(info.currentMaxSec) > 120.0:
			sim.notify("warning", "CONGESTION", "EV #%d が混雑しています（直近の平均待ち %s秒 / いま待っている人の最長 %d秒）。停止階の見直しかEVの増設を検討してください。" % [int(shaft.id), "—" if float(info.averageSec) < 0.0 else str(int(info.averageSec)), int(info.currentMaxSec)], {"shaftId": int(shaft.id)})


static func _yen(value: int) -> String:
	var negative := value < 0
	var source := str(absi(value))
	var result := ""
	while source.length() > 3:
		result = "," + source.substr(source.length() - 3) + result
		source = source.substr(0, source.length() - 3)
	return ("-" if negative else "") + source + result
