extends RefCounted
## Deterministic, data-driven event triggers and temporary effects.

var sim


func _init(simulation) -> void:
	sim = simulation


func on_day_started(day: int) -> void:
	_roll_independent(day)
	var candidates: Array[Dictionary] = []
	var total_weight := 0.0
	var ids: Array = sim.event_definitions.keys()
	ids.sort()
	for event_id in ids:
		var definition: Dictionary = sim.event_definitions[event_id]
		if str(definition.get("trigger", "")) != "daily_weighted" or not _eligible(definition):
			continue
		if not _cooldown_ready(str(event_id), "{}", int(definition.get("cooldownMs", 0))):
			continue
		var weight := float(definition.get("weight", 0.0))
		if weight <= 0.0:
			continue
		candidates.append(definition)
		total_weight += weight
	if candidates.is_empty() or total_weight <= 0.0:
		return
	var selection: float = sim.rng("events").randf() * total_weight
	for definition in candidates:
		selection -= float(definition.get("weight", 0.0))
		if selection <= 0.0:
			if sim.rng("events").randf() >= float(definition.get("activationProbability", 0.0)):
				return
			_start(str(definition.id), {}, str(definition.get("message", definition.get("title", "イベントが発生しました。"))), day)
			return
	var last: Dictionary = candidates[-1]
	if sim.rng("events").randf() >= float(last.get("activationProbability", 0.0)):
		return
	_start(str(last.id), {}, str(last.get("message", last.get("title", "イベントが発生しました。"))), day)


var _active_epoch := -1
var _active: Array = []


func advance() -> void:
	# Only active events can expire; the list (in history order) is rebuilt when sim.event_epoch changes.
	if _active_epoch != sim.event_epoch:
		_active.clear()
		for candidate in sim.event_history:
			if str(candidate.get("state", "")) == "active":
				_active.append(candidate)
		_active_epoch = sim.event_epoch
	for event in _active.duplicate():
		if str(event.get("state", "")) != "active":
			continue
		var definition: Dictionary = sim.event_definitions.get(str(event.get("definitionId", "")), {})
		if int(definition.get("durationMs", 0)) <= 0:
			continue
		var end_time := int(event.get("endTimeMs", 0))
		if end_time <= 0 or sim.time_ms < end_time:
			continue
		event["state"] = "completed"
		sim.touch_events()
		event["lastMs"] = sim.time_ms
		event["summary"] = str(event.get("summary", "")) + "（期間終了）"
		if not bool(definition.get("quiet", false)):
			sim.notify("info", "EVENT_ENDED", "%sが終了しました。" % str(sim.event_definitions.get(str(event.definitionId), {}).get("title", "期間イベント")), {"eventId": int(event.id)})


func demand_multiplier(category: String) -> float:
	var multiplier := 1.0
	for event in sim.event_history:
		if str(event.get("state", "")) != "active":
			continue
		var definition: Dictionary = sim.event_definitions.get(str(event.get("definitionId", "")), {})
		var effect: Variant = event.get("effect", definition.get("effect", "none"))
		if not effect is Dictionary or str(effect.get("type", "")) != "demand_multiplier":
			continue
		var categories: Array = effect.get("categories", [])
		if categories.is_empty() or categories.has(category):
			multiplier *= maxf(0.0, float(effect.get("value", 1.0)))
	return multiplier


func resolve_choice(event_instance_id: int, choice_id: String) -> Dictionary:
	for event in sim.event_history:
		if int(event.get("id", 0)) != event_instance_id or str(event.get("state", "")) != "choice_pending":
			continue
		var definition: Dictionary = sim.event_definitions.get(str(event.get("definitionId", "")), {})
		for choice in definition.get("choices", []):
			if str(choice.get("id", "")) != choice_id:
				continue
			var cost_yen := int(choice.get("costYen", 0))
			if cost_yen < 0:
				return {"success": false, "reasonCode": "EVENT_CHOICE_INVALID"}
			if not sim.has_unlimited_cash() and sim.cash < cost_yen:
				return {"success": false, "reasonCode": "INSUFFICIENT_FUNDS"}
			var effect: Variant = choice.get("effect", definition.get("effect", "none"))
			if effect is Dictionary:
				var validation: String = sim.validate_event_effect(effect)
				if not validation.is_empty():
					return {"success": false, "reasonCode": validation}
			if cost_yen > 0:
				sim.add_ledger("event_choice", -cost_yen, 0, "%s: %s" % [str(definition.get("title", "イベント")), str(choice.get("label", choice_id))])
			event["effect"] = effect.duplicate(true) if effect is Dictionary else str(effect)
			event["appliedEffectIds"] = [str(choice.get("effectId", choice_id))] if effect is Dictionary else []
			event["choice"] = choice_id
			event["state"] = "active" if int(definition.get("durationMs", 0)) > 0 else "completed"
			sim.touch_events()
			event["endTimeMs"] = sim.time_ms + int(definition.get("durationMs", 0))
			event["lastMs"] = sim.time_ms
			event["summary"] = "%s（%s）" % [str(event.get("summary", "")), str(choice.get("label", choice_id))]
			sim.notify("info", "EVENT_CHOICE_MADE", "%sを選択しました。" % str(choice.get("label", choice_id)), {"eventId": event_instance_id})
			return {"success": true, "reasonCode": "", "costYen": cost_yen}
		return {"success": false, "reasonCode": "EVENT_CHOICE_INVALID"}
	return {"success": false, "reasonCode": "EVENT_CHOICE_UNAVAILABLE"}


func _eligible(definition: Dictionary) -> bool:
	var eligibility: Dictionary = definition.get("eligibility", {})
	if sim.rank < int(eligibility.get("minimumRank", 1)) or sim.rank > int(eligibility.get("maximumRank", 99)):
		return false
	var required_categories: Array = eligibility.get("anyOperatingCategory", [])
	if required_categories.is_empty():
		return true
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating":
			continue
		var facility_definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if required_categories.has(str(facility_definition.category)):
			return true
	return false


func _cooldown_ready(definition_id: String, target_key: String, cooldown_ms: int) -> bool:
	for index in range(sim.event_history.size() - 1, -1, -1):
		var previous: Dictionary = sim.event_history[index]
		if str(previous.get("definitionId", "")) != definition_id or str(previous.get("targetKey", "{}")) != target_key:
			continue
		return sim.time_ms - int(previous.get("lastMs", previous.get("startTimeMs", 0))) >= cooldown_ms
	return true


func _start(definition_id: String, target: Dictionary, summary: String, day: int) -> void:
	var definition: Dictionary = sim.event_definitions.get(definition_id, {})
	if definition.is_empty():
		return
	var target_key := JSON.stringify(target)
	if not _cooldown_ready(definition_id, target_key, int(definition.get("cooldownMs", 0))):
		return
	var duration_ms := int(definition.get("durationMs", 0))
	var choices: Array = definition.get("choices", [])
	var event_id: int = sim.take_id("event")
	var effect: Variant = definition.get("effect", "none")
	var applied_effects: Array = []
	if choices.is_empty() and effect is Dictionary and not str(effect.get("type", "")).is_empty():
		applied_effects.append(str(effect.type))
	var event_state := "choice_pending" if not choices.is_empty() else ("active" if duration_ms > 0 else "completed")
	sim.touch_events()
	sim.event_history.append({
		"id": event_id,
		"definitionId": definition_id,
		"startTimeMs": sim.time_ms,
		"endTimeMs": sim.time_ms + duration_ms if duration_ms > 0 and choices.is_empty() else sim.time_ms,
		"lastMs": sim.time_ms,
		"targets": target.duplicate(true),
		"targetKey": target_key,
		"state": event_state,
		"choice": "",
		"appliedEffectIds": applied_effects,
		"occurrences": 1,
		"summary": summary,
		"day": day,
	})
	sim.prune_event_history()
	# "quiet" events (everyday weather) change only the scenery, so they add no notice.
	if not bool(definition.get("quiet", false)):
		sim.notify("info", "EVENT_STARTED", summary, {"eventId": event_id})



## "daily_independent" events (weather): rolled separately from the weighted daily pick so they do not change
## how often the existing events occur, and without an RNG stream (a hash of world seed, day and event id),
## so existing streams and the save format stay unchanged. eligibility.months limits them to calendar months;
## eligibility.noSandbox keeps them out of sandbox worlds.
func _roll_independent(day: int) -> void:
	var ids: Array = sim.event_definitions.keys()
	ids.sort()
	for event_id in ids:
		var definition: Dictionary = sim.event_definitions[event_id]
		if str(definition.get("trigger", "")) != "daily_independent" or not _eligible(definition):
			continue
		var eligibility: Dictionary = definition.get("eligibility", {})
		if bool(eligibility.get("noSandbox", false)) and bool(sim.sandbox):
			continue
		if str(definition.get("category", "")) == "disaster" and not bool(sim.flags.get("disastersEnabled", true)):
			continue
		var months: Array = eligibility.get("months", [])
		if not months.is_empty() and not months.has(int(sim.calendar(day).month)):
			continue
		if not _cooldown_ready(str(event_id), "{}", int(definition.get("cooldownMs", 0))):
			continue
		if independent_roll(sim.seed, day, str(event_id)) >= float(definition.get("activationProbability", 0.0)):
			continue
		_start(str(event_id), {}, str(definition.get("message", definition.get("title", "イベントが発生しました。"))), day)


static func independent_roll(world_seed: int, day: int, event_id: String) -> float:
	var h := (world_seed * 73856093) ^ (day * 19349663) ^ (event_id.hash() * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(posmod(h, 1_000_000)) / 1_000_000.0



## Current weather from active weather/disaster events: "typhoon", "snow", "rain" or "" (clear).
func weather() -> String:
	var found := ""
	for event in sim.event_history:
		if str(event.get("state", "")) != "active":
			continue
		var id := str(event.get("definitionId", ""))
		if id == "typhoon":
			return "typhoon"
		if id == "snow" or (id == "rain" and found.is_empty()):
			found = id
	return found
