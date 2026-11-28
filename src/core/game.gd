extends Node
## Autoload: owns the live Simulation, drives the clock and handles save/load.

signal world_replaced
signal ticked
signal speed_changed

const Simulation = preload("res://src/simulation/simulation.gd")
const SPEEDS: Array[int] = [0, 1, 2, 4, 8]
const GAME_SECONDS_PER_REAL_SECOND: float = 60.0
const MAX_STEPS_PER_FRAME: int = 600
const SCENARIO_PATH: String = "res://data/scenarios/freeplay_normal.json"
const TRAFFIC_CHALLENGE_PATH: String = "res://data/scenarios/traffic_challenge.json"
const EMPLOYMENT_TUTORIAL_PATH: String = "res://data/scenarios/employment_tutorial.json"
const SAVE_DIR: String = "user://saves/slot_1"
const AUTOSAVE_DIR: String = "user://saves/autosave"

var sim
var speed: int = 0
var pause_on_serious_notifications: bool = false
## Speed restored by "resume" after a load (loads always start paused).
var resume_speed: int = 1
var accumulator: float = 0.0
var last_step_usec: int = 0
var slowed: bool = false
## Real-time budget (µs) for simulation steps in one frame; 0 = off (deterministic tests). The running game
## sets this so a heavy tower slows the effective speed instead of the frame rate. Elapsed game time is
## never discarded: the remainder stays in the accumulator and is caught up later.
var frame_step_budget_usec: int = 0
## Total simulation time (µs) spent in the last frame (benchmark/diagnostics only).
var last_frame_sim_usec: int = 0
var last_saved_hash: String = ""
var command_history: Array = []
var next_command_id: int = 1


func _ready() -> void:
	pass


func new_game(overrides: Dictionary = {}) -> String:
	var candidate = Simulation.new()
	var setup_overrides := overrides.duplicate(true)
	var scenario_path := str(setup_overrides.get("scenarioPath", SCENARIO_PATH))
	setup_overrides.erase("scenarioPath")
	var error: String = candidate.setup_from_files(scenario_path, setup_overrides)
	if not error.is_empty():
		candidate.dispose()
		push_error("Failed to start game: %s" % error)
		return error
	_replace_simulation(candidate)
	_reset_command_history()
	last_saved_hash = ""
	set_speed(0)
	emit_signal("world_replaced")
	return ""


func set_speed(value: int) -> void:
	if not SPEEDS.has(value):
		return
	speed = value
	if value > 0:
		resume_speed = value
	if sim != null:
		sim.saved_speed = value
	emit_signal("speed_changed")


func toggle_pause() -> void:
	set_speed(resume_speed if speed == 0 else 0)


## Unified command entry point for UI and deterministic command playback.
func submit_command(kind: String, payload: Dictionary = {}) -> Dictionary:
	if sim == null:
		return _record_command(kind, payload, _command_failure("WORLD_NOT_READY"))
	var command_payload := payload.duplicate(true)
	if not command_payload.has("expectedRevision"):
		command_payload["expectedRevision"] = int(sim.revision)
	if kind == "RunTrafficChallengeTrial":
		for key in command_payload:
			if str(key) != "expectedRevision":
				return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_UNKNOWN:%s" % str(key)))
		var revision_value: Variant = command_payload.expectedRevision
		if not (revision_value is int or revision_value is float) or float(revision_value) != float(int(revision_value)) or int(revision_value) < 0:
			return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_INVALID:expectedRevision"))
		if int(revision_value) != sim.revision:
			return _record_command(kind, command_payload, _command_failure("STALE_REVISION"))
		var challenge_result := _begin_traffic_challenge_trial_impl()
		if bool(challenge_result.get("success", false)):
			sim.revision += 1
			challenge_result["affectedIds"] = []
			challenge_result["costYen"] = 0
			challenge_result["warnings"] = []
		return _record_command(kind, command_payload, challenge_result)
	if kind not in ["SetSpeed", "Pause", "TutorialProgress"]:
		return _record_command(kind, command_payload, sim.submit(kind, command_payload))
	var allowed := ["speed", "expectedRevision"] if kind == "SetSpeed" else (["paused", "expectedRevision"] if kind == "Pause" else ["action", "stepId", "expectedRevision"])
	for key in command_payload:
		if not allowed.has(str(key)):
			return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_UNKNOWN:%s" % str(key)))
	var required := "speed" if kind == "SetSpeed" else ("paused" if kind == "Pause" else "action")
	if not command_payload.has(required):
		return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_MISSING:%s" % required))
	if command_payload.has("expectedRevision"):
		var revision_value: Variant = command_payload.expectedRevision
		if not (revision_value is int or revision_value is float) or float(revision_value) != float(int(revision_value)) or int(revision_value) < 0:
			return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_INVALID:expectedRevision"))
		if int(revision_value) != sim.revision:
			return _record_command(kind, command_payload, _command_failure("STALE_REVISION"))
	if kind == "SetSpeed":
		var speed_value: Variant = command_payload.speed
		if not (speed_value is int or speed_value is float) or float(speed_value) != float(int(speed_value)) or not SPEEDS.has(int(speed_value)):
			return _record_command(kind, command_payload, _command_failure("SPEED_INVALID"))
		set_speed(int(speed_value))
	elif kind == "Pause":
		if not command_payload.paused is bool:
			return _record_command(kind, command_payload, _command_failure("PAYLOAD_FIELD_INVALID:paused"))
		set_speed(0 if bool(command_payload.paused) else resume_speed)
	else:
		var tutorial_result := _apply_tutorial_command(command_payload)
		if not bool(tutorial_result.get("success", false)):
			return _record_command(kind, command_payload, tutorial_result)
	return _record_command(kind, command_payload, {"success": true, "reasonCode": "", "affectedIds": [], "costYen": 0, "warnings": []})


func _command_failure(reason: String) -> Dictionary:
	return {"success": false, "reasonCode": reason, "affectedIds": [], "costYen": 0, "warnings": []}


func _replace_simulation(candidate) -> void:
	var previous = sim
	if previous != null and previous.notification_raised.is_connected(_on_simulation_notification_raised):
		previous.notification_raised.disconnect(_on_simulation_notification_raised)
	sim = candidate
	accumulator = 0.0
	slowed = false
	if previous != null and previous != candidate:
		previous.dispose()
	if sim != null:
		sim.notification_raised.connect(_on_simulation_notification_raised)


func _on_simulation_notification_raised(notification: Dictionary) -> void:
	if not pause_on_serious_notifications or speed == 0 or str(notification.get("severity", "")) != "serious":
		return
	submit_command("Pause", {"paused": true})


func _record_command(kind: String, payload: Dictionary, result: Dictionary) -> Dictionary:
	var expected_revision := int(sim.revision) if sim != null else 0
	var provided_revision: Variant = payload.get("expectedRevision", null)
	if (provided_revision is int or provided_revision is float) and float(provided_revision) == float(int(provided_revision)):
		expected_revision = int(provided_revision)
	var record := {
		"id": next_command_id,
		"submittedTickMs": int(sim.time_ms) if sim != null else 0,
		"expectedRevision": expected_revision,
		"kind": kind,
		"payload": payload.duplicate(true),
		"result": result.duplicate(true),
	}
	next_command_id += 1
	command_history.append(record)
	if command_history.size() > 5000:
		command_history.pop_front()
	return result


func _reset_command_history() -> void:
	command_history.clear()
	next_command_id = 1


func tutorial_progress() -> Dictionary:
	if sim == null:
		return {"enabled": false, "completed": [], "skipped": []}
	var progress: Variant = sim.flags.get("tutorial", {})
	if not progress is Dictionary:
		return {"enabled": false, "completed": [], "skipped": []}
	return progress.duplicate(true)


func _apply_tutorial_command(payload: Dictionary) -> Dictionary:
	var action := str(payload.get("action", ""))
	var step_id := str(payload.get("stepId", ""))
	var known_steps := ["T01", "T02", "T03", "T04", "T05", "T06", "T07", "T08", "T09"]
	if action not in ["start", "complete_step", "skip_step", "skip_all"]:
		return _command_failure("TUTORIAL_ACTION_INVALID")
	if action in ["complete_step", "skip_step"]:
		if step_id not in known_steps:
			return _command_failure("TUTORIAL_STEP_INVALID")
	elif payload.has("stepId"):
		return _command_failure("PAYLOAD_FIELD_UNKNOWN:stepId")
	var progress := tutorial_progress()
	var completed: Array = progress.get("completed", [])
	var skipped: Array = progress.get("skipped", [])
	match action:
		"start":
			progress["enabled"] = true
			progress["skippedAll"] = false
		"complete_step":
			if not bool(progress.get("enabled", false)):
				return _command_failure("TUTORIAL_NOT_ACTIVE")
			if not completed.has(step_id):
				completed.append(step_id)
		"skip_step":
			if not bool(progress.get("enabled", false)):
				return _command_failure("TUTORIAL_NOT_ACTIVE")
			if not skipped.has(step_id):
				skipped.append(step_id)
		"skip_all":
			progress["enabled"] = false
			progress["skippedAll"] = true
	progress["completed"] = completed
	progress["skipped"] = skipped
	sim.flags["tutorial"] = progress
	sim.revision += 1
	return {"success": true, "reasonCode": "", "affectedIds": [], "costYen": 0, "warnings": []}


func start_tutorial() -> void:
	if sim == null:
		return
	submit_command("TutorialProgress", {"action": "start"})


func mark_tutorial_step(step_id: String) -> void:
	if sim == null:
		return
	var progress := tutorial_progress()
	if not bool(progress.get("enabled", false)) or progress.get("completed", []).has(step_id):
		return
	submit_command("TutorialProgress", {"action": "complete_step", "stepId": step_id})


func skip_tutorial_step(step_id: String) -> void:
	if sim == null:
		return
	var progress := tutorial_progress()
	if not bool(progress.get("enabled", false)) or progress.get("skipped", []).has(step_id):
		return
	submit_command("TutorialProgress", {"action": "skip_step", "stepId": step_id})


func skip_tutorial() -> void:
	if sim == null:
		return
	submit_command("TutorialProgress", {"action": "skip_all"})


func start_traffic_challenge() -> String:
	if sim == null or str(sim.scenario.get("id", "")) == "traffic_challenge":
		return "CHALLENGE_UNAVAILABLE"
	var return_document: Dictionary = sim.to_dict()
	var return_clock: Dictionary = return_document.get("clock", {})
	return_clock["speed"] = speed if speed > 0 else resume_speed
	return_document["clock"] = return_clock
	var candidate = Simulation.new()
	var error: String = candidate.setup_from_files(TRAFFIC_CHALLENGE_PATH)
	if not error.is_empty():
		candidate.dispose()
		return error
	var lobby_result: Dictionary = candidate.submit("PlaceFacility", {"definitionId": "lobby", "floor": 1, "x": 29})
	if not lobby_result.success:
		candidate.dispose()
		return "CHALLENGE_SETUP_LOBBY:%s" % str(lobby_result.reasonCode)
	var setup_facility_ids: Array[int] = [int(lobby_result.affectedIds[0])]
	for floor_number in range(2, 7):
		var office_result: Dictionary = candidate.submit("PlaceFacility", {"definitionId": "office", "floor": floor_number, "x": 25})
		if not office_result.success:
			candidate.dispose()
			return "CHALLENGE_SETUP_OFFICE:%s" % str(office_result.reasonCode)
		setup_facility_ids.append(int(office_result.affectedIds[0]))
	var elevator_result: Dictionary = candidate.submit("BuildElevator", {"minFloor": 1, "maxFloor": 6, "x": 34, "stops": [1, 2, 3, 4, 5, 6]})
	if not elevator_result.success:
		candidate.dispose()
		return "CHALLENGE_SETUP_ELEVATOR:%s" % str(elevator_result.reasonCode)
	var shaft: Dictionary = candidate.shafts[int(elevator_result.affectedIds[0])]
	shaft["lifecycle"] = "Operating"
	shaft["remainingMs"] = 0
	shaft["completedAtMs"] = candidate.time_ms
	candidate.transport.rebuild()
	for facility_id in setup_facility_ids:
		candidate.building._complete_facility(candidate.facilities[facility_id])
	candidate.flags["trafficChallenge"] = {
		"stage": "ready",
		"trialId": 0,
		"destinations": [2, 6, 3, 5, 4, 6, 2, 5, 3, 4, 2, 5, 6, 3, 4, 5, 2, 6, 4, 3, 5, 6, 2, 4],
		"arrivalsProcessed": 0,
		"tripIds": [],
		"participantStates": {},
		"baselineLedgerIndex": candidate.ledger.size(),
		"baseline": {},
		"returnDocument": return_document,
	}
	var return_flags: Dictionary = return_document.get("flags", {})
	candidate.flags["tutorial"] = return_flags.get("tutorial", {"enabled": true, "completed": [], "skipped": []}).duplicate(true)
	_replace_simulation(candidate)
	_reset_command_history()
	last_saved_hash = ""
	set_speed(0)
	emit_signal("world_replaced")
	return ""


func begin_traffic_challenge_trial() -> Dictionary:
	return submit_command("RunTrafficChallengeTrial")


func _begin_traffic_challenge_trial_impl() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "traffic_challenge":
		return {"success": false, "reasonCode": "CHALLENGE_NOT_ACTIVE"}
	var challenge: Dictionary = sim.flags.get("trafficChallenge", {}).duplicate(true)
	var status := traffic_challenge_status()
	var stage := str(challenge.get("stage", ""))
	if stage == "ready":
		challenge["stage"] = "baseline_running"
		challenge["baselineLedgerIndex"] = sim.ledger.size()
	elif stage in ["baseline_running", "comparison_running"] and not bool(status.get("trialComplete", false)):
		return {"success": false, "reasonCode": "CHALLENGE_TRIAL_RUNNING"}
	elif stage == "baseline_running":
		challenge["baseline"] = status.get("metrics", {}).duplicate(true)
		challenge["stage"] = "comparison_running"
	else:
		if stage not in ["baseline_complete", "comparison_running", "comparison_complete"]:
			return {"success": false, "reasonCode": "CHALLENGE_TRIAL_NOT_READY"}
		if stage == "baseline_complete":
			challenge["baseline"] = status.get("metrics", {}).duplicate(true)
		challenge["stage"] = "comparison_running"
	for person in sim.persons.values().duplicate():
		if str(person.get("kind", "")) == "challenge":
			sim.agents.delete_person(person)
	sim.queues.clear()
	for shaft in sim.shafts.values():
		var bottom := int(shaft.bottom)
		shaft["gen"] = int(shaft.get("gen", 0)) + 1
		shaft["floor"] = bottom
		shaft["fromFloor"] = bottom
		shaft["target"] = bottom
		shaft["dir"] = 0
		shaft["state"] = "Idle"
		shaft["departMs"] = 0
		shaft["arriveMs"] = 0
		shaft["passengers"] = []
		shaft["alighting"] = []
		shaft["boarding"] = []
		shaft["reserved"] = {}
	sim.stats["waitSamples"] = []
	sim.stats["censoredWaits"] = []
	sim.stats["dayWaits"] = []
	sim.stats["tripSamples"] = []
	sim.stats["transportEvents"] = []
	sim.stats["rideLoadSegments"] = []
	sim.transport.wait_estimates.clear()
	challenge["trialId"] = int(challenge.get("trialId", 0)) + 1
	challenge["arrivalsProcessed"] = 0
	challenge["tripIds"] = []
	challenge["participantStates"] = {}
	for index in challenge.destinations.size():
		sim.schedule(sim.time_ms + (index + 1) * 1_000, sim.PRIORITY_PERSON, index, "challenge_arrival", int(challenge.trialId))
	if str(challenge.stage) == "comparison_running" and challenge.get("baseline", {}).is_empty():
		challenge["baseline"] = status.get("metrics", {}).duplicate(true)
	sim.flags["trafficChallenge"] = challenge
	return {"success": true, "reasonCode": ""}


func add_traffic_challenge_elevator() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "traffic_challenge":
		return {"success": false, "reasonCode": "CHALLENGE_NOT_ACTIVE"}
	var challenge_status := traffic_challenge_status()
	if str(challenge_status.get("stage", "")) != "baseline_running" or not bool(challenge_status.get("trialComplete", false)):
		return {"success": false, "reasonCode": "CHALLENGE_TRIAL_NOT_READY"}
	for shaft in sim.shafts.values():
		if int(shaft.x) == 37 and int(shaft.bottom) == 1 and int(shaft.top) == 6:
			return {"success": false, "reasonCode": "OCCUPIED"}
	return submit_command("BuildElevator", {"minFloor": 1, "maxFloor": 6, "x": 37, "stops": [1, 2, 3, 4, 5, 6]})


func traffic_challenge_status() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "traffic_challenge":
		return {}
	var challenge: Dictionary = sim.flags.get("trafficChallenge", {})
	var trip_ids: Array = challenge.get("tripIds", [])
	var completed := 0
	var failed := 0
	var pending := 0
	var participant_states: Dictionary = challenge.get("participantStates", {})
	for participant_state in participant_states.values():
		match str(participant_state):
			"completed":
				completed += 1
			"failed":
				failed += 1
			_:
				pending += 1
	var waits_sec: Array = []
	for sample in sim.stats.get("waitSamples", []):
		waits_sec.append(float(sample[4]) / 1000.0)
	var metrics := {
		"p95WaitSec": sim.transport.p95_sec(waits_sec),
		"completed": completed,
		"failed": failed,
		"pending": pending,
		"total": challenge.get("destinations", []).size(),
		"trackedLegs": trip_ids.size(),
		"failureRate": 0.0 if challenge.get("destinations", []).is_empty() else float(failed) / float(challenge.destinations.size()),
	}
	var trial_complete: bool = int(challenge.get("arrivalsProcessed", 0)) == challenge.get("destinations", []).size() and participant_states.size() == challenge.get("destinations", []).size() and pending == 0
	if str(challenge.get("stage", "")) == "comparison_running" and trial_complete:
		var investment := 0
		var baseline_index := int(challenge.get("baselineLedgerIndex", sim.ledger.size()))
		for entry in sim.ledger.slice(baseline_index):
			if str(entry.category) == "construction":
				investment += maxi(0, -int(entry.amountYen))
		metrics["additionalInvestmentYen"] = investment
	var baseline: Dictionary = challenge.get("baseline", {})
	var improved: bool = trial_complete and str(challenge.get("stage", "")) == "comparison_running" and float(baseline.get("p95WaitSec", -1.0)) > 0.0 and float(metrics.p95WaitSec) <= float(baseline.p95WaitSec) * 0.7 and float(metrics.failureRate) <= float(baseline.get("failureRate", 1.0)) and int(metrics.get("additionalInvestmentYen", 0)) <= 20_000_000
	return {
		"stage": str(challenge.get("stage", "")),
		"trialComplete": trial_complete,
		"metrics": metrics,
		"baseline": baseline.duplicate(true),
		"improved": improved,
		"arrivalsProcessed": int(challenge.get("arrivalsProcessed", 0)),
		"arrivalTotal": challenge.get("destinations", []).size(),
	}


func return_from_traffic_challenge() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "traffic_challenge":
		return {"success": false, "reasonCode": "CHALLENGE_NOT_ACTIVE"}
	var challenge: Dictionary = sim.flags.get("trafficChallenge", {})
	var return_document: Variant = challenge.get("returnDocument", null)
	if not return_document is Dictionary:
		return {"success": false, "reasonCode": "CHALLENGE_CHECKPOINT_MISSING"}
	var status := traffic_challenge_status()
	var document: Dictionary = return_document.duplicate(true)
	if bool(status.get("improved", false)):
		var flags_doc: Dictionary = document.get("flags", {})
		var tutorial: Dictionary = flags_doc.get("tutorial", {})
		var completed: Array = tutorial.get("completed", [])
		if not completed.has("T06"):
			completed.append("T06")
		tutorial["completed"] = completed
		tutorial["enabled"] = true
		flags_doc["tutorial"] = tutorial
		document["flags"] = flags_doc
	var result := load_document(document)
	if result.success:
		last_saved_hash = ""
	return result


func start_employment_tutorial() -> String:
	if sim == null or str(sim.scenario.get("id", "")) in ["traffic_challenge", "employment_tutorial"]:
		return "EMPLOYMENT_TUTORIAL_UNAVAILABLE"
	var return_document: Dictionary = sim.to_dict()
	var return_clock: Dictionary = return_document.get("clock", {})
	return_clock["speed"] = speed if speed > 0 else resume_speed
	return_document["clock"] = return_clock
	var candidate = Simulation.new()
	var error: String = candidate.setup_from_files(EMPLOYMENT_TUTORIAL_PATH)
	if not error.is_empty():
		candidate.dispose()
		return error
	var lobby_result: Dictionary = candidate.submit("PlaceFacility", {"definitionId": "lobby", "floor": 1, "x": 29})
	if not lobby_result.success:
		candidate.dispose()
		return "EMPLOYMENT_TUTORIAL_SETUP_LOBBY:%s" % str(lobby_result.reasonCode)
	var office_result: Dictionary = candidate.submit("PlaceFacility", {"definitionId": "office", "floor": 2, "x": 25})
	if not office_result.success:
		candidate.dispose()
		return "EMPLOYMENT_TUTORIAL_SETUP_OFFICE:%s" % str(office_result.reasonCode)
	var stairs_result: Dictionary = candidate.submit("BuildStairs", {"lowerFloor": 1, "x": 34})
	if not stairs_result.success:
		candidate.dispose()
		return "EMPLOYMENT_TUTORIAL_SETUP_STAIRS:%s" % str(stairs_result.reasonCode)
	candidate.transport.rebuild()
	var lobby: Dictionary = candidate.facilities[int(lobby_result.affectedIds[0])]
	var office: Dictionary = candidate.facilities[int(office_result.affectedIds[0])]
	candidate.building._complete_facility(lobby)
	candidate.building._complete_facility(office)
	var contract: Dictionary = candidate.economy.start_contract(office)
	if contract.is_empty():
		candidate.dispose()
		return "EMPLOYMENT_TUTORIAL_SETUP_CONTRACT_FAILED"
	candidate.flags["employmentTutorial"] = {
		"officeId": int(office.id),
		"contractId": int(contract.id),
		"returnDocument": return_document,
	}
	var return_flags: Dictionary = return_document.get("flags", {})
	candidate.flags["tutorial"] = return_flags.get("tutorial", {"enabled": true, "completed": [], "skipped": []}).duplicate(true)
	_replace_simulation(candidate)
	_reset_command_history()
	last_saved_hash = ""
	set_speed(0)
	emit_signal("world_replaced")
	return ""


func employment_tutorial_status() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "employment_tutorial":
		return {}
	var tutorial: Dictionary = sim.flags.get("employmentTutorial", {})
	var office_id := int(tutorial.get("officeId", 0))
	var contract_id := int(tutorial.get("contractId", 0))
	var contract_active: bool = sim.contracts.has(contract_id) and int(sim.contracts[contract_id].get("facilityId", 0)) == office_id
	var workers_at_work := 0
	for person in sim.persons.values():
		if str(person.get("kind", "")) == "worker" and int(person.get("workId", 0)) == office_id and str(person.get("state", "")) == "AtWork":
			workers_at_work += 1
	return {"contractActive": contract_active, "workersAtWork": workers_at_work, "complete": contract_active and workers_at_work > 0}


func return_from_employment_tutorial() -> Dictionary:
	if sim == null or str(sim.scenario.get("id", "")) != "employment_tutorial":
		return {"success": false, "reasonCode": "EMPLOYMENT_TUTORIAL_NOT_ACTIVE"}
	var tutorial: Dictionary = sim.flags.get("employmentTutorial", {})
	var return_document: Variant = tutorial.get("returnDocument", null)
	if not return_document is Dictionary:
		return {"success": false, "reasonCode": "CHALLENGE_CHECKPOINT_MISSING"}
	var document: Dictionary = return_document.duplicate(true)
	if bool(employment_tutorial_status().get("complete", false)):
		var flags_doc: Dictionary = document.get("flags", {})
		var tutorial_progress: Dictionary = flags_doc.get("tutorial", {})
		var completed: Array = tutorial_progress.get("completed", [])
		if not completed.has("T04"):
			completed.append("T04")
		tutorial_progress["completed"] = completed
		tutorial_progress["enabled"] = true
		flags_doc["tutorial"] = tutorial_progress
		document["flags"] = flags_doc
	var result := load_document(document)
	if result.success:
		last_saved_hash = ""
	return result


func _process(delta: float) -> void:
	if speed == 0 or sim == null:
		last_frame_sim_usec = 0
		return
	accumulator += delta * GAME_SECONDS_PER_REAL_SECOND * float(speed)
	var steps := 0
	var started := Time.get_ticks_usec()
	while accumulator >= 1.0 and steps < MAX_STEPS_PER_FRAME:
		accumulator -= 1.0
		sim.step_second()
		steps += 1
		if frame_step_budget_usec > 0 and Time.get_ticks_usec() - started >= frame_step_budget_usec:
			break
	slowed = accumulator >= 1.0
	last_frame_sim_usec = Time.get_ticks_usec() - started
	if steps > 0:
		last_step_usec = int((Time.get_ticks_usec() - started) / steps)
		emit_signal("ticked")


## Milliseconds of game time inside the current step, for render interpolation only.
func interpolation_ms() -> float:
	return clampf(accumulator, 0.0, 1.0) * 1000.0 if speed > 0 else 0.0


func save_game(automatic: bool = false) -> Dictionary:
	if sim == null:
		return {"success": false, "reasonCode": "NO_ACTIVE_GAME"}
	var save_dir := AUTOSAVE_DIR if automatic else SAVE_DIR
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir)) != OK:
		return {"success": false, "reasonCode": "SAVE_DIRECTORY_FAILED"}
	sim.saved_speed = speed if speed > 0 else resume_speed
	var text := JSON.stringify(sim.to_dict(), "", true, true)
	var temp_path := save_dir + "/save.json.tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return {"success": false, "reasonCode": "SAVE_OPEN_FAILED"}
	file.store_string(text)
	file.close()
	# Verify the temp file by building a full candidate world from it.
	var parsed_result := Simulation.load_json_checked(temp_path)
	if not str(parsed_result.get("error", "")).is_empty():
		return {"success": false, "reasonCode": str(parsed_result.error)}
	var parsed: Variant = parsed_result.value
	var definitions_result := Simulation.load_runtime_definitions()
	if not parsed is Dictionary:
		return {"success": false, "reasonCode": "SAVE_VERIFY_ROOT_INVALID:%s" % temp_path}
	if not str(definitions_result.get("error", "")).is_empty():
		return {"success": false, "reasonCode": str(definitions_result.error)}
	var verify = Simulation.new()
	var verify_error: String = verify.load_dict(parsed, definitions_result.document)
	if not verify_error.is_empty():
		verify.dispose()
		return {"success": false, "reasonCode": "SAVE_VERIFY_FAILED:%s" % verify_error}
	verify.dispose()
	var dir := DirAccess.open(save_dir)
	if FileAccess.file_exists(save_dir + "/save.json"):
		if FileAccess.file_exists(save_dir + "/save.json.bak"):
			dir.remove("save.json.bak")
		if dir.rename("save.json", "save.json.bak") != OK:
			return {"success": false, "reasonCode": "SAVE_BACKUP_FAILED"}
	if dir.rename("save.json.tmp", "save.json") != OK:
		if FileAccess.file_exists(save_dir + "/save.json.bak"):
			dir.rename("save.json.bak", "save.json")
		return {"success": false, "reasonCode": "SAVE_COMMIT_FAILED"}
	last_saved_hash = sim.save_hash()
	return {"success": true, "path": ProjectSettings.globalize_path(save_dir + "/save.json")}


func has_save() -> bool:
	return (
		FileAccess.file_exists(SAVE_DIR + "/save.json")
		or FileAccess.file_exists(AUTOSAVE_DIR + "/save.json")
		or FileAccess.file_exists(SAVE_DIR + "/save.json.bak")
		or FileAccess.file_exists(AUTOSAVE_DIR + "/save.json.bak")
	)


func has_unsaved_changes() -> bool:
	return sim != null and (last_saved_hash.is_empty() or sim.save_hash() != last_saved_hash)


func load_game() -> Dictionary:
	if not has_save():
		return {"success": false, "reasonCode": "SAVE_NOT_FOUND"}
	var candidates: Array[Dictionary] = []
	var last_error := "SAVE_PARSE_FAILED"
	for save_info in [
		{"path": SAVE_DIR + "/save.json", "priority": 4},
		{"path": AUTOSAVE_DIR + "/save.json", "priority": 3},
		{"path": SAVE_DIR + "/save.json.bak", "priority": 2},
		{"path": AUTOSAVE_DIR + "/save.json.bak", "priority": 1},
	]:
		var save_path := str(save_info.path)
		if not FileAccess.file_exists(save_path):
			continue
		var parsed_result := Simulation.load_json_checked(save_path)
		if not str(parsed_result.get("error", "")).is_empty():
			last_error = str(parsed_result.error)
			continue
		var parsed: Variant = parsed_result.value
		if not parsed is Dictionary:
			last_error = "SAVE_ROOT_INVALID:%s" % save_path
			continue
		var clock_value: Variant = parsed.get("clock", {})
		var save_time_ms := -1
		if clock_value is Dictionary:
			save_time_ms = int(clock_value.get("timeMs", -1))
		candidates.append({
			"document": parsed,
			"timeMs": save_time_ms,
			"priority": int(save_info.priority),
		})
	if candidates.is_empty():
		return {"success": false, "reasonCode": last_error}
	candidates.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if int(first.timeMs) == int(second.timeMs):
			return int(first.priority) > int(second.priority)
		return int(first.timeMs) > int(second.timeMs)
	)
	for candidate in candidates:
		var result: Dictionary = load_document(candidate.document)
		if result.success:
			return result
		last_error = str(result.reasonCode)
	return {"success": false, "reasonCode": last_error}


## Builds a candidate world; the live world is replaced only on success (SAV-02/03).
func load_document(document: Dictionary) -> Dictionary:
	var candidate = Simulation.new()
	var definitions_result := Simulation.load_runtime_definitions()
	if not str(definitions_result.get("error", "")).is_empty():
		candidate.dispose()
		return {"success": false, "reasonCode": str(definitions_result.error)}
	var error: String = candidate.load_dict(document, definitions_result.document)
	if not error.is_empty():
		candidate.dispose()
		return {"success": false, "reasonCode": error}
	_replace_simulation(candidate)
	_reset_command_history()
	resume_speed = maxi(1, int(sim.saved_speed))
	set_speed(0)
	resume_speed = maxi(1, int(candidate.saved_speed))
	last_saved_hash = sim.save_hash()
	emit_signal("world_replaced")
	return {"success": true}
