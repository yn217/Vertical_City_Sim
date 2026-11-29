extends RefCounted
## Canonical game state and deterministic update loop.
## UI reads this object and mutates it only through submit().

signal notification_raised(notification: Dictionary)

const EventHeap = preload("res://src/core/event_heap.gd")
const BuildingSystem = preload("res://src/building/building_system.gd")
const TransportSystemScript = preload("res://src/transport/transport_system.gd")
const AgentSystem = preload("res://src/agents/agent_system.gd")
const EconomySystem = preload("res://src/economy/economy_system.gd")
const EventSystemScript = preload("res://src/events/event_system.gd")
const HotelSystemScript = preload("res://src/hotel/hotel_system.gd")

const SCHEMA_VERSION: int = 1
const HOTEL_TICK_MS: int = 10_000
const GAME_VERSION: String = "0.4.0"
const EVENT_DEFINITIONS_PATH: String = "res://data/events/definitions.json"
const FACILITIES_DIR: String = "res://data/facilities"
const TRANSPORT_DIR: String = "res://data/transport"
const FACILITY_ASSETS_DIR: String = "res://assets/facilities"
const SCHEMA_DIR: String = "res://data/schemas"
const FACILITY_RUNTIME_IDS := ["apartment", "cafe", "cleaning", "convenience", "lobby", "office", "power", "restaurant", "restroom", "retail", "security", "water", "ramen", "izakaya", "bakery", "sweets_shop", "bookstore", "apparel", "drugstore", "florist", "office_b", "office_a", "office_s", "hotel_lobby", "hotel_room", "hotel_twin", "hotel_suite", "solar", "roof_garden", "parking", "subway_gate"]
const TRANSPORT_RUNTIME_IDS := ["elevator_standard", "stairs"]
const COMMAND_PAYLOAD_FIELDS := {
	"BuildFloor": {"required": ["floor", "xStart", "xEnd"], "optional": []},
	"RemoveFloor": {"required": ["floor", "xStart", "xEnd"], "optional": []},
	"PlaceFacility": {"required": ["definitionId", "floor", "x"], "optional": []},
	"CloseFacility": {"required": ["facilityId"], "optional": ["confirmTermination"]},
	"OpenFacility": {"required": ["facilityId"], "optional": []},
	"RemoveFacility": {"required": ["facilityId"], "optional": ["confirmTermination"]},
	"BuildStairs": {"required": ["lowerFloor", "x"], "optional": []},
	"BuildElevator": {"required": ["minFloor", "maxFloor", "x"], "optional": ["stops"]},
	"ExtendShaft": {"required": ["shaftId", "minFloor", "maxFloor"], "optional": []},
	"SetStops": {"required": ["shaftId", "stops"], "optional": []},
	"RemoveTransport": {"required": ["transportId"], "optional": []},
	"SetRent": {"required": ["facilityId", "rentYenPerDay"], "optional": []},
	"ResolveEventChoice": {"required": ["eventInstanceId", "choiceId"], "optional": []},
}
const FACILITY_NAMES := {"apartment": "一般住宅", "cafe": "カフェ", "cleaning": "清掃室", "convenience": "コンビニ", "lobby": "ロビー", "office": "一般オフィス", "power": "電力設備", "restaurant": "レストラン", "restroom": "トイレ", "retail": "一般店舗", "security": "警備室", "water": "給水設備", "ramen": "ラーメン店", "izakaya": "居酒屋", "bakery": "ベーカリー", "sweets_shop": "スイーツ店", "bookstore": "書店", "apparel": "アパレル", "drugstore": "ドラッグストア", "florist": "花屋", "office_b": "上級オフィスB", "office_a": "高級オフィスA", "office_s": "本社フロアS", "hotel_lobby": "ホテルロビー", "hotel_room": "ビジネスホテル客室", "hotel_twin": "シティホテル ツイン", "hotel_suite": "高級スイート", "solar": "太陽光設備", "roof_garden": "屋上庭園", "parking": "駐車場", "subway_gate": "地下鉄接続"}
const DAY_MS: int = 86_400_000
const STRANDED_RETRY_MS: int = 60_000
const STEP_MS: int = 1_000
const FIVE_MIN_MS: int = 300_000
const TEN_MIN_MS: int = 600_000
## Ranks 1-6 per RESEARCH_PROGRESSION_SPEC / SIMULATION_METRICS_AND_PROGRESS_SPEC (owner asked for very tall towers,
## 2026-11-27): floor caps 10/25/50/100/150/200, promotion population 50/300/1500/5000/12000.
const RANK_FLOOR_LIMITS := {1: 10, 2: 25, 3: 50, 4: 100, 5: 150, 6: 200}
const RANK_POPULATION := {2: 50, 3: 300, 4: 1500, 5: 5000, 6: 12000}
const MAX_RANK := 6
const ABSOLUTE_MAX_FLOOR := 200

# Event priorities inside one millisecond: elevators alight/board before people act.
const PRIORITY_CAR: int = 10
const PRIORITY_PERSON: int = 20

var definitions: Dictionary = {}
var definition_version: String = ""
var event_definitions: Dictionary = {}
var event_history: Array = []
var scenario: Dictionary = {}
var seed: int = 0
var time_ms: int = 0
var saved_speed: int = 0
var cash: int = 0
var initial_cash: int = 0
var sandbox: bool = false
var unlimited_cash: bool = false
var all_unlocked: bool = false
var rank: int = 1
var width: int = 64
var min_floor: int = -3
var max_floor: int = 10
var revision: int = 0
var topology_version: int = 0
var demand_coefficient: float = 0.08
var region_demand: int = 80
var next_ids: Dictionary = {}
var floors: Dictionary = {}
var entrance: Dictionary = {"floor": 1, "x": 32}
var facilities: Dictionary = {}
var stairs: Dictionary = {}
var shafts: Dictionary = {}
var queues: Dictionary = {}
var persons: Dictionary = {}
var contracts: Dictionary = {}
var ledger: Array = []
## Runtime-only change counter (never saved): bumped whenever a facility is added/removed or its state,
## accessSec or completedAtMs changes, so per-second loops can reuse cached candidate lists.
var facility_epoch := 0
## Runtime-only counter for event_history changes (append/clear/load/state change).
var event_epoch := 0
var events = EventHeap.new()
var rng_streams: Dictionary = {}
var stats: Dictionary = {}
var flags: Dictionary = {}
var reports: Array = []
var day_report: Dictionary = {}
var utility: Dictionary = {}
## VC-16 hotel state (bookings, lobby queues, cleaning jobs, linen, KPIs). Empty while no hotel exists.
var hotel: Dictionary = {}
var rank_streak: int = 0
## UI-only notification history. Excluded from the state hash.
var notifications: Array = []

var building
var transport
var agents
var economy
var event_system
var hotel_system


func _init() -> void:
	building = BuildingSystem.new(self)
	transport = TransportSystemScript.new(self)
	agents = AgentSystem.new(self)
	economy = EconomySystem.new(self)
	event_system = EventSystemScript.new(self)
	hotel_system = HotelSystemScript.new(self)


# ---------------------------------------------------------------- setup

static func load_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed


static func load_json_checked(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"value": null, "error": "JSON_FILE_OPEN_FAILED:%s" % path}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		return {"value": null, "error": "JSON_PARSE_ERROR:%s:%d:%s" % [path, parser.get_error_line(), parser.get_error_message()]}
	return {"value": parser.data, "error": ""}


func setup_from_files(scenario_path: String = "res://data/scenarios/freeplay_normal.json", overrides: Dictionary = {}) -> String:
	var defs_result := load_runtime_definitions()
	if not str(defs_result.get("error", "")).is_empty():
		return str(defs_result.error)
	var defs_doc: Dictionary = defs_result.document
	var scenario_parse := load_json_checked(scenario_path)
	if not str(scenario_parse.error).is_empty():
		return str(scenario_parse.error)
	var scenario_doc: Variant = scenario_parse.value
	if not scenario_doc is Dictionary:
		return "SCENARIO_ROOT_INVALID:%s" % scenario_path
	var scenario_schema_path := "%s/scenario.schema.json" % SCHEMA_DIR
	var scenario_schema_parse := load_json_checked(scenario_schema_path)
	if not str(scenario_schema_parse.error).is_empty():
		return str(scenario_schema_parse.error)
	var scenario_schema: Variant = scenario_schema_parse.value
	if not scenario_schema is Dictionary:
		return "SCHEMA_ROOT_INVALID:%s" % scenario_schema_path
	var schema_error := _validate_schema_value(scenario_doc, scenario_schema, "scenario")
	if not schema_error.is_empty():
		return schema_error
	for key in overrides:
		if str(key) not in ["seed", "initialCashYen", "constructionCostMultiplier", "demandMultiplier", "sandbox", "difficultyId", "disasters"]:
			return "SCENARIO_OVERRIDE_UNKNOWN:%s" % str(key)
		var value: Variant = overrides[key]
		if key in ["seed", "initialCashYen"] and (not _is_integer_value(value) or int(value) < 0):
			return "SCENARIO_OVERRIDE_INVALID:%s" % str(key)
		if key in ["constructionCostMultiplier", "demandMultiplier"] and (not _is_number_value(value) or float(value) < 0.0):
			return "SCENARIO_OVERRIDE_INVALID:%s" % str(key)
		if key in ["sandbox", "disasters"] and not value is bool:
			return "SCENARIO_OVERRIDE_INVALID:%s" % str(key)
		if key == "difficultyId" and str(value) not in ["easy", "normal", "hard"]:
			return "SCENARIO_OVERRIDE_INVALID:%s" % str(key)
	var merged: Dictionary = scenario_doc.duplicate(true)
	for key in overrides:
		merged[key] = overrides[key]
	return setup(merged, defs_doc)


## Loads only the 12 MVP facility and 2 transport definition files. data/spec is design-only.
static func load_runtime_definitions() -> Dictionary:
	var combined := {"schemaVersion": 1, "definitionVersion": "v0.4", "facilities": []}
	var loaded_ids := {}
	for entry in [[FACILITIES_DIR, "facility"], [TRANSPORT_DIR, "transport"]]:
		var directory_path: String = entry[0]
		var kind: String = entry[1]
		var directory := DirAccess.open(directory_path)
		if directory == null:
			return {"error": "DEFINITIONS_DIRECTORY_MISSING:%s" % directory_path}
		var filenames: Array[String] = []
		for filename in directory.get_files():
			if str(filename).to_lower().ends_with(".json"):
				filenames.append(str(filename))
		filenames.sort()
		if filenames.is_empty():
			return {"error": "DEFINITIONS_EMPTY:%s" % directory_path}
		for filename in filenames:
			var path := "%s/%s" % [directory_path, filename]
			var document_parse := load_json_checked(path)
			if not str(document_parse.error).is_empty():
				return {"error": document_parse.error}
			var document: Variant = document_parse.value
			if not document is Dictionary:
				return {"error": "DEFINITION_JSON_ROOT_INVALID:%s" % path}
			var schema_path := "%s/%s.schema.json" % [SCHEMA_DIR, kind]
			var schema_parse := load_json_checked(schema_path)
			if not str(schema_parse.error).is_empty():
				return {"error": schema_parse.error}
			var schema: Variant = schema_parse.value
			if not schema is Dictionary:
				return {"error": "SCHEMA_ROOT_INVALID:%s" % schema_path}
			var schema_error := _validate_schema_value(document, schema, path)
			if not schema_error.is_empty():
				return {"error": schema_error}
			var error := _validate_runtime_definition(document, kind, path)
			if not error.is_empty():
				return {"error": error}
			var file_id := filename.get_basename()
			if str(document.id) != file_id:
				return {"error": "DEFINITION_FILENAME_ID_MISMATCH:%s" % path}
			if loaded_ids.has(str(document.id)):
				return {"error": "DEFINITION_ID_DUPLICATE:%s:%s" % [path, document.id]}
			loaded_ids[str(document.id)] = true
			var normalized: Dictionary = document.duplicate(true)
			if kind == "facility":
				normalized = normalize_facility_definition(document)
			else:
				normalized["category"] = "transport"
				normalized["lifecycleKind"] = "transport"
				normalized["name"] = "階段" if str(normalized.id) == "stairs" else "一般エレベーター"
				normalized["heightFloors"] = 1
				normalized["entrances"] = []
				normalized["contractCapacity"] = 0
				normalized["visitorCapacity"] = 0
				normalized["openingIntervals"] = []
				normalized["buildCostYen"] = int(normalized.baseCostYen)
				normalized["buildDurationMs"] = int(normalized.baseBuildDurationMs)
				normalized["fixedCostYenPerDay"] = int(normalized.fixedCostYenPerDay)
				normalized["baseRentYenPerDay"] = 0
				normalized["ticketPriceYen"] = 0
				normalized["serviceDurationMs"] = 0
				normalized["variableCostRate"] = 0.0
				normalized["waterUnitsPerDay"] = 0.0
				normalized["noiseEmission"] = 0
				normalized["noiseTolerance"] = 0
				normalized["assetId"] = ""
				normalized["unlockRank"] = int(normalized.unlockRank)
			combined.facilities.append(normalized)
	for expected_id in FACILITY_RUNTIME_IDS + TRANSPORT_RUNTIME_IDS:
		if not loaded_ids.has(str(expected_id)):
			return {"error": "DEFINITION_ID_MISSING:%s" % expected_id}
	if loaded_ids.size() != FACILITY_RUNTIME_IDS.size() + TRANSPORT_RUNTIME_IDS.size():
		return {"error": "DEFINITION_COUNT_INVALID:%d" % loaded_ids.size()}
	var missing_assets: Array = []
	for definition in combined.facilities:
		if str(definition.get("category", "")) == "transport":
			continue
		var asset_id := str(definition.get("assetId", ""))
		var manifest_path := "%s/%s/manifest.json" % [FACILITY_ASSETS_DIR, asset_id]
		if not FileAccess.file_exists(manifest_path):
			missing_assets.append(asset_id)
			continue
		var manifest_result := load_json_checked(manifest_path)
		if not str(manifest_result.get("error", "")).is_empty():
			return {"error": manifest_result.error}
		var manifest: Variant = manifest_result.value
		if not manifest is Dictionary or str(manifest.get("id", "")) != asset_id:
			return {"error": "ASSET_MANIFEST_ID_INVALID:%s" % manifest_path}
		if int(manifest.get("widthCells", -1)) != int(definition.widthCells) or int(manifest.get("heightFloors", -1)) != int(definition.heightFloors):
			return {"error": "ASSET_MANIFEST_GEOMETRY_MISMATCH:%s" % manifest_path}
		if int(manifest.get("pixelWidth", -1)) != int(definition.widthCells) * 128 or int(manifest.get("pixelHeight", -1)) != int(definition.heightFloors) * 160:
			return {"error": "ASSET_MANIFEST_PIXEL_SIZE_MISMATCH:%s" % manifest_path}
		var required_anchors: Array = []
		for floor_index in int(definition.heightFloors):
			required_anchors.append(144 + 160 * floor_index)
		if manifest.get("floorAnchors", []) != required_anchors:
			return {"error": "ASSET_MANIFEST_ANCHORS_MISMATCH:%s" % manifest_path}
		var manifest_entrances: Variant = manifest.get("entrances", null)
		if not manifest_entrances is Array or manifest_entrances.size() != definition.entrances.size():
			return {"error": "ASSET_MANIFEST_ENTRANCES_MISMATCH:%s" % manifest_path}
		for entrance_index in definition.entrances.size():
			var expected_entrance: Dictionary = definition.entrances[entrance_index]
			var actual_entrance: Variant = manifest_entrances[entrance_index]
			if not actual_entrance is Dictionary or not is_equal_approx(float(actual_entrance.get("x", -1.0)), float(expected_entrance.xOffsetCells) * 128.0) or int(actual_entrance.get("floorIndex", -1)) != int(expected_entrance.floorOffset):
				return {"error": "ASSET_MANIFEST_ENTRANCE_MISMATCH:%s:%d" % [manifest_path, entrance_index]}
		var layers: Variant = manifest.get("layers", null)
		if not layers is Dictionary:
			return {"error": "ASSET_MANIFEST_LAYERS_INVALID:%s" % manifest_path}
		for layer_name in ["bg", "fg", "night"]:
			var relative_path := str(layers.get(layer_name, ""))
			if relative_path.is_empty() or relative_path.begins_with("/") or relative_path.contains(":") or relative_path.contains("\\") or relative_path.split("/").has(".."):
				return {"error": "ASSET_MANIFEST_LAYER_PATH_INVALID:%s:%s" % [manifest_path, layer_name]}
			if not FileAccess.file_exists("%s/%s/%s" % [FACILITY_ASSETS_DIR, asset_id, relative_path]):
				return {"error": "ASSET_MANIFEST_LAYER_MISSING:%s:%s" % [manifest_path, layer_name]}
	combined["assetWarnings"] = missing_assets
	return {"document": combined, "error": ""}


## Validates the Draft 2020-12 subset used by the project's facility, transport and scenario schemas.
static func _validate_schema_value(value: Variant, schema: Dictionary, path: String) -> String:
	var expected_type := str(schema.get("type", ""))
	var type_ok := true
	match expected_type:
		"object": type_ok = value is Dictionary
		"array": type_ok = value is Array
		"string": type_ok = value is String
		"integer": type_ok = _is_integer_value(value)
		"number": type_ok = _is_number_value(value)
		"boolean": type_ok = value is bool
	if not type_ok:
		return "SCHEMA_TYPE_INVALID:%s:%s" % [path, expected_type]
	if schema.has("enum") and not schema.get("enum", []).has(value):
		return "SCHEMA_ENUM_INVALID:%s" % path
	if schema.has("const") and value != schema.get("const"):
		return "SCHEMA_CONST_INVALID:%s" % path
	var not_schema: Variant = schema.get("not", null)
	if not_schema is Dictionary and not_schema.has("const") and value == not_schema.get("const"):
		return "SCHEMA_NOT_INVALID:%s" % path
	if value is int or value is float:
		if schema.has("minimum") and float(value) < float(schema.minimum):
			return "SCHEMA_MINIMUM_INVALID:%s" % path
		if schema.has("maximum") and float(value) > float(schema.maximum):
			return "SCHEMA_MAXIMUM_INVALID:%s" % path
	if value is String:
		if schema.has("minLength") and value.length() < int(schema.minLength):
			return "SCHEMA_MIN_LENGTH_INVALID:%s" % path
		if schema.has("pattern"):
			var pattern := RegEx.new()
			if pattern.compile(str(schema.pattern)) != OK or pattern.search(value) == null:
				return "SCHEMA_PATTERN_INVALID:%s" % path
	if value is Array:
		if schema.has("minItems") and value.size() < int(schema.minItems):
			return "SCHEMA_MIN_ITEMS_INVALID:%s" % path
		if bool(schema.get("uniqueItems", false)):
			var unique_values := {}
			for item in value:
				var encoded := JSON.stringify(item)
				if unique_values.has(encoded):
					return "SCHEMA_UNIQUE_ITEMS_INVALID:%s" % path
				unique_values[encoded] = true
		if schema.get("items", null) is Dictionary:
			for index in value.size():
				var item_error := _validate_schema_value(value[index], schema.get("items"), "%s[%d]" % [path, index])
				if not item_error.is_empty():
					return item_error
	if value is Dictionary:
		var properties: Dictionary = schema.get("properties", {})
		for required_key in schema.get("required", []):
			if not value.has(str(required_key)):
				return "SCHEMA_REQUIRED_MISSING:%s:%s" % [path, required_key]
		for key in value:
			if properties.has(str(key)):
				var property_error := _validate_schema_value(value[key], properties[str(key)], "%s.%s" % [path, key])
				if not property_error.is_empty():
					return property_error
			elif schema.get("additionalProperties", true) == false:
				return "SCHEMA_ADDITIONAL_PROPERTY:%s:%s" % [path, key]
	return ""


## Runtime shape of one validated facility file (name, internal lifecycle names, opening-day labels).
static func normalize_facility_definition(document: Dictionary) -> Dictionary:
	var normalized: Dictionary = document.duplicate(true)
	normalized["name"] = str(normalized.get("name", FACILITY_NAMES.get(str(normalized.id), normalized.id)))
	normalized["lifecycleKind"] = {"lease": "rental", "direct": "directly_operated"}.get(str(normalized.lifecycleKind), str(normalized.lifecycleKind))
	for interval in normalized.openingIntervals:
		var days: Array = interval.weekdays
		interval["days"] = "all" if days.size() == 7 else ("weekday" if days == [0, 1, 2, 3, 4] else ("weekend" if days == [5, 6] else "listed"))
	return normalized


## VC-15: validates design-stage candidate definitions (data/spec/expansion_runtime_candidates_v15.json) with the
## same schema and rules as data/facilities, and returns them normalized. Tests only: the game never loads them.
static func load_definition_candidates(path: String) -> Dictionary:
	var parsed := load_json_checked(path)
	if not str(parsed.error).is_empty():
		return {"error": parsed.error}
	var doc: Variant = parsed.value
	if not doc is Dictionary or not doc.get("facilities") is Array or not doc.get("stages") is Dictionary:
		return {"error": "CANDIDATES_ROOT_INVALID:%s" % path}
	var schema_parse := load_json_checked("%s/facility.schema.json" % SCHEMA_DIR)
	if not str(schema_parse.error).is_empty():
		return {"error": schema_parse.error}
	var facilities: Array = []
	var seen := {}
	for entry in doc.facilities:
		if not entry is Dictionary:
			return {"error": "CANDIDATE_NOT_OBJECT:%s" % path}
		var label := "%s#%s" % [path, str(entry.get("id", "?"))]
		var schema_error := _validate_schema_value(entry, schema_parse.value, label)
		if not schema_error.is_empty():
			return {"error": schema_error}
		var error := _validate_runtime_definition(entry, "facility", label)
		if not error.is_empty():
			return {"error": error}
		if seen.has(str(entry.id)) or FACILITY_RUNTIME_IDS.has(str(entry.id)):
			return {"error": "CANDIDATE_ID_DUPLICATE:%s" % label}
		if str(entry.assetId) != str(entry.id):
			return {"error": "CANDIDATE_ASSET_ID_MISMATCH:%s" % label}
		seen[str(entry.id)] = true
		facilities.append(normalize_facility_definition(entry))
	return {"facilities": facilities, "stages": doc.stages, "error": ""}


static func _validate_runtime_definition(doc: Dictionary, kind: String, path: String) -> String:
	var fields: Array = ["schemaVersion", "id", "kind", "widthCells", "capacity", "speedMps", "accelerationMps2", "baseCostYen", "perFloorCostYen", "baseBuildDurationMs", "perFloorBuildDurationMs", "fixedCostYenPerDay", "maxStops", "powerKw", "unlockRank"] if kind == "transport" else ["schemaVersion", "id", "category", "lifecycleKind", "widthCells", "heightFloors", "entrances", "buildCostYen", "buildDurationMs", "fixedCostYenPerDay", "contractCapacity", "visitorCapacity", "openingIntervals", "baseRentYenPerDay", "ticketPriceYen", "serviceDurationMs", "variableCostRate", "powerKw", "waterUnitsPerDay", "noiseEmission", "noiseTolerance", "unlockRank", "assetId", "demandProfile"]
	# Optional facility fields (absent = default): roofOnly / undergroundOnly / lotEdge (bool, default false),
	# arrivalPoint ("parking" | "subway": the facility is an alternative arrival/exit point, 2026-11-28 draft).
	var optional: Array = [] if kind == "transport" else ["roofOnly", "undergroundOnly", "lotEdge", "arrivalPoint"]
	for field in doc:
		if not fields.has(str(field)) and not optional.has(str(field)):
			return "DEFINITION_FIELD_UNKNOWN:%s:%s" % [path, field]
	for flag in ["roofOnly", "undergroundOnly", "lotEdge"]:
		if doc.has(flag) and not doc[flag] is bool:
			return "DEFINITION_FIELD_INVALID:%s:%s" % [path, flag]
	if doc.has("arrivalPoint") and str(doc.arrivalPoint) not in ["parking", "subway"]:
		return "DEFINITION_FIELD_INVALID:%s:arrivalPoint" % path
	for field in fields:
		if not doc.has(field):
			return "DEFINITION_FIELD_MISSING:%s:%s" % [path, field]
	var id := str(doc.id)
	var id_pattern := RegEx.new()
	id_pattern.compile("^[a-z][a-z0-9_]*$")
	if id_pattern.search(id) == null:
		return "DEFINITION_ID_INVALID:%s:%s" % [path, id]
	if kind == "transport":
		if str(doc.kind) not in ["elevator", "stairs"] or not _is_integer_value(doc.capacity) or int(doc.capacity) <= 0 or not _is_integer_value(doc.widthCells) or int(doc.widthCells) < 1 or int(doc.widthCells) > 3 or not _is_integer_value(doc.maxStops) or int(doc.maxStops) < 2 or int(doc.maxStops) > 220:
			return "TRANSPORT_VALUE_INVALID:%s" % path
		for field in ["widthCells", "capacity", "baseCostYen", "perFloorCostYen", "baseBuildDurationMs", "perFloorBuildDurationMs", "fixedCostYenPerDay", "maxStops", "unlockRank"]:
			if not _is_integer_value(doc[field]) or int(doc[field]) < 0:
				return "DEFINITION_NEGATIVE:%s:%s" % [path, field]
		for field in ["speedMps", "accelerationMps2", "powerKw"]:
			if not _is_number_value(doc[field]) or float(doc[field]) < 0.0:
				return "TRANSPORT_VALUE_INVALID:%s:%s" % [path, field]
		if int(doc.unlockRank) < 1 or int(doc.unlockRank) > 6:
			return "TRANSPORT_VALUE_INVALID:%s:unlockRank" % path
		if str(doc.kind) == "stairs" and float(doc.speedMps) <= 0.0:
			return "TRANSPORT_VALUE_INVALID:%s:speedMps" % path
		return ""
	if str(doc.lifecycleKind) not in ["lease", "direct", "public", "utility", "hotel"]:
		return "FACILITY_LIFECYCLE_INVALID:%s" % path
	if not doc.category is String or str(doc.category).is_empty() or not _is_integer_value(doc.widthCells) or int(doc.widthCells) < 1 or int(doc.widthCells) > 256 or not _is_integer_value(doc.heightFloors) or int(doc.heightFloors) < 1 or int(doc.heightFloors) > 20 or not doc.entrances is Array or doc.entrances.is_empty() or not doc.openingIntervals is Array:
		return "FACILITY_SHAPE_INVALID:%s" % path
	for entry in doc.entrances:
		if not entry is Dictionary or entry.size() != 2 or not entry.has("xOffsetCells") or not entry.has("floorOffset") or not _is_number_value(entry.xOffsetCells) or not _is_integer_value(entry.floorOffset) or float(entry.xOffsetCells) < 0.0 or float(entry.xOffsetCells) > float(doc.widthCells) or int(entry.floorOffset) < 0 or int(entry.floorOffset) >= int(doc.heightFloors):
			return "FACILITY_ENTRANCE_INVALID:%s" % path
	var interval_keys: Array = []
	for interval in doc.openingIntervals:
		if not interval is Dictionary or interval.size() != 3 or not interval.has("startMinute") or not interval.has("endMinute") or not interval.has("weekdays") or not _is_integer_value(interval.startMinute) or not _is_integer_value(interval.endMinute) or int(interval.startMinute) < 0 or int(interval.startMinute) > 1439 or int(interval.endMinute) < 1 or int(interval.endMinute) > 1440 or int(interval.endMinute) <= int(interval.startMinute) or not interval.weekdays is Array or interval.weekdays.is_empty():
			return "FACILITY_OPENING_INTERVAL_INVALID:%s" % path
		var seen_weekdays := {}
		for weekday in interval.weekdays:
			if not _is_integer_value(weekday) or int(weekday) < 0 or int(weekday) > 6 or seen_weekdays.has(int(weekday)):
				return "FACILITY_WEEKDAY_INVALID:%s" % path
			seen_weekdays[int(weekday)] = true
			var key := "%d:%d:%d" % [int(weekday), int(interval.startMinute), int(interval.endMinute)]
			for previous in interval_keys:
				var parts := str(previous).split(":")
				if int(parts[0]) == int(weekday) and int(interval.startMinute) < int(parts[2]) and int(interval.endMinute) > int(parts[1]):
					return "FACILITY_OPENING_INTERVAL_OVERLAP:%s:%d" % [path, int(weekday)]
			interval_keys.append(key)
	for field in ["buildCostYen", "buildDurationMs", "fixedCostYenPerDay", "contractCapacity", "visitorCapacity", "baseRentYenPerDay", "ticketPriceYen", "serviceDurationMs", "noiseEmission", "noiseTolerance", "unlockRank"]:
		if not _is_integer_value(doc[field]) or int(doc[field]) < 0:
			return "DEFINITION_NEGATIVE:%s:%s" % [path, field]
	for field in ["powerKw", "waterUnitsPerDay", "variableCostRate"]:
		if not _is_number_value(doc[field]) or float(doc[field]) < 0.0:
			return "FACILITY_VALUE_INVALID:%s:%s" % [path, field]
	if float(doc.variableCostRate) > 1.0 or int(doc.noiseEmission) > 100 or int(doc.noiseTolerance) > 100 or int(doc.unlockRank) < 1 or int(doc.unlockRank) > 6:
		return "FACILITY_VALUE_INVALID:%s" % path
	return ""


static func _is_number_value(value: Variant) -> bool:
	return value is int or value is float


static func _is_integer_value(value: Variant) -> bool:
	return (value is int or value is float) and float(value) == float(int(value))


func setup(scenario_doc: Dictionary, defs_doc: Dictionary) -> String:
	var error := load_definitions(defs_doc)
	if not error.is_empty():
		return error
	scenario = _normalize(_normalize_scenario(scenario_doc.duplicate(true)))
	var scenario_error := _validate_scenario(scenario)
	if not scenario_error.is_empty():
		return scenario_error
	seed = int(scenario.get("seed", 580217))
	time_ms = int(scenario.get("startTimeMs", 6 * 3_600_000))
	sandbox = bool(scenario.get("sandbox", false))
	var scenario_flags: Dictionary = scenario.get("flags", {})
	unlimited_cash = sandbox or bool(scenario_flags.get("unlimitedCash", false))
	all_unlocked = sandbox or bool(scenario_flags.get("allUnlocked", false))
	initial_cash = int(scenario.get("initialCashYen", 100_000_000))
	if unlimited_cash:
		initial_cash = 9_999_999_999
	cash = initial_cash
	width = int(scenario.get("widthCells", 64))
	var limits: Dictionary = scenario.get("floorLimits", {})
	min_floor = int(limits.get("minimum", -3))
	rank = int(scenario.get("initialRank", 1))
	var scenario_max_floor := mini(int(limits.get("maximum", 25)), ABSOLUTE_MAX_FLOOR)
	max_floor = scenario_max_floor if sandbox else mini(int(RANK_FLOOR_LIMITS.get(rank, 10)), scenario_max_floor)
	demand_coefficient = float(scenario.get("demandCoefficient", 0.08)) * float(scenario.get("demandMultiplier", 1.0))
	region_demand = int(scenario.get("regionDemand", 80))
	revision = 0
	topology_version = 1
	next_ids = {"floor": 1, "facility": 1, "transport": 1, "person": 1, "ledger": 1, "contract": 1, "trip": 1, "event": 1, "seq": 1}
	floors.clear()
	facilities.clear()
	touch_facilities()
	stairs.clear()
	shafts.clear()
	queues.clear()
	persons.clear()
	contracts.clear()
	hotel = {}
	ledger.clear()
	events = EventHeap.new()
	reports.clear()
	notifications.clear()
	event_history.clear()
	touch_events()
	var event_definitions_doc: Variant = load_json(EVENT_DEFINITIONS_PATH)
	if not event_definitions_doc is Dictionary:
		return "EVENT_DEFINITIONS_MISSING"
	var event_definition_error := load_event_definitions(event_definitions_doc)
	if not event_definition_error.is_empty():
		return event_definition_error
	rank_streak = 0
	flags = {
		"firstContract": false,
		"firstProfit": false,
		"utilityWarning": false,
		"tutorial": {"enabled": false, "completed": [], "skipped": []},
	}
	# World option (new game): disasters off is stored only when chosen, so default worlds and older saves
	# are unchanged (missing key = disasters on).
	if scenario.has("disasters") and not bool(scenario.disasters):
		flags["disastersEnabled"] = false
	scenario.erase("disasters")  # lives in flags; the scenario document keeps its schema
	stats = {"waitSamples": [], "censoredWaits": [], "dayWaits": [], "tripSamples": [], "transportEvents": [], "rideLoadSegments": [], "transported": 0, "visitorsSpawned": 0, "visitorsLost": 0, "routeFailures": 0, "demandOverflow": 0, "demandLambdaOverflow": 0.0, "cashDeficitDays": 0, "cashDeficitAdviceActive": false}
	var initial_utilities: Dictionary = scenario.get("initialUtilities", {})
	utility = {"powerSupply": float(initial_utilities.get("powerSupplyKw", 50)), "powerDemand": 0, "waterSupply": float(initial_utilities.get("waterSupplyUnitsPerDay", 20)), "waterDemand": 0, "ratio": 1.0}
	day_report = economy.empty_day_report(day_number())
	rng_streams.clear()
	for stream_name in ["agents", "demand", "contracts", "events"]:
		var generator := RandomNumberGenerator.new()
		generator.seed = hash("%d:%s" % [seed, stream_name])
		rng_streams[stream_name] = generator
	for initial in scenario.get("initialFloors", []):
		var floor_number := int(initial.floor)
		if floor_number == 0:
			return "SCENARIO_FLOOR_ZERO_FORBIDDEN"
		var row := floor_row(floor_number, true)
		for cell in range(int(initial.startCell), int(initial.startCell) + int(initial.cellCount)):
			row[cell] = take_id("floor")
		floors[floor_number] = row
	entrance = {"floor": int(scenario.get("entranceFloor", 1)), "x": int(scenario.get("entranceCell", 32))}
	transport.rebuild()
	_notify_missing_facility_assets(defs_doc.get("assetWarnings", []))
	return ""


static func _normalize_scenario(doc: Dictionary) -> Dictionary:
	if not doc.has("mode"):
		return doc
	var spans: Variant = doc.get("initialFloorSpans", [])
	if not spans is Array:
		return doc
	var initial_floors: Array = []
	for span in spans:
		if not span is Dictionary:
			continue
		initial_floors.append({"floor": span.get("floor", 1), "startCell": span.get("xStart", 0), "cellCount": span.get("length", 0)})
	var basement := mini(int(doc.get("basementLimit", 3)), 3)
	var above := int(doc.get("aboveGroundLimit", 25))
	var flags_doc: Dictionary = doc.get("flags", {})
	var normalized := {
		"id": str(doc.get("id", "freeplay_normal")), "name": str(doc.get("name", "フリープレイ")), "mode": str(doc.get("mode", "freeplay")), "seed": int(doc.get("seed", 580217)),
		"startTimeMs": int(doc.get("startMinute", 360)) * 60_000, "initialCashYen": int(doc.get("initialCashYen", 100_000_000)),
		"widthCells": int(doc.get("width", 64)), "floorLimits": {"minimum": -basement, "maximum": mini(above, ABSOLUTE_MAX_FLOOR)},
		"initialRank": int(doc.get("initialRank", 1)), "initialUtilities": {"powerSupplyKw": float(doc.get("basePowerKw", 50)), "waterSupplyUnitsPerDay": float(doc.get("baseWaterUnitsPerDay", 20))},
		"initialFloors": initial_floors, "entranceFloor": int(doc.get("entry", {}).get("floor", 1)), "entranceCell": int(doc.get("entry", {}).get("xCell", 32)),
		"sandbox": bool(doc.get("sandbox", str(doc.get("mode", "freeplay")) == "sandbox")), "flags": flags_doc.duplicate(true),
		"demandCoefficient": float(doc.get("demandCoefficient", 0.08)), "regionDemand": int(doc.get("regionDemand", 80)),
	}
	for key in ["difficultyId", "constructionCostMultiplier", "demandMultiplier", "disasters"]:
		if doc.has(key):
			normalized[key] = doc[key]
	return normalized


static func _validate_scenario(doc: Dictionary) -> String:
	var width := int(doc.get("widthCells", 64))
	var limits: Dictionary = doc.get("floorLimits", {})
	var minimum := int(limits.get("minimum", -3))
	var maximum := mini(int(limits.get("maximum", 25)), 25)
	var entrance_floor := int(doc.get("entranceFloor", 1))
	var entrance_cell := int(doc.get("entranceCell", 32))
	if width < 1 or width > 256 or minimum > 0 or minimum < -3 or maximum < 1 or maximum > 25:
		return "SCENARIO_LIMITS_INVALID"
	if entrance_floor == 0 or entrance_floor < minimum or entrance_floor > maximum or entrance_cell < 0 or entrance_cell >= width:
		return "SCENARIO_ENTRY_INVALID"
	var initial_floors: Variant = doc.get("initialFloors", [])
	if not initial_floors is Array:
		return "SCENARIO_FLOORS_INVALID"
	var occupied := {}
	var entry_supported := false
	for span in initial_floors:
		if not span is Dictionary:
			return "SCENARIO_FLOORS_INVALID"
		for field in ["floor", "startCell", "cellCount"]:
			if not _is_integer_value(span.get(field, null)):
				return "SCENARIO_FLOOR_SPAN_INVALID:%s" % field
		var floor_number := int(span.get("floor", 0))
		var start_cell := int(span.get("startCell", -1))
		var cell_count := int(span.get("cellCount", 0))
		if floor_number == 0 or floor_number < minimum or floor_number > maximum or start_cell < 0 or cell_count <= 0 or start_cell + cell_count > width:
			return "SCENARIO_FLOOR_SPAN_INVALID"
		for cell in range(start_cell, start_cell + cell_count):
			var key := "%d:%d" % [floor_number, cell]
			if occupied.has(key):
				return "SCENARIO_FLOOR_SPAN_OVERLAP:%s" % key
			occupied[key] = true
			if floor_number == entrance_floor and cell == entrance_cell:
				entry_supported = true
	if not entry_supported:
		return "SCENARIO_ENTRY_UNSUPPORTED"
	return ""


func load_definitions(doc: Dictionary) -> String:
	definitions.clear()
	doc = _normalize(doc)
	if int(doc.get("schemaVersion", 0)) != 1:
		return "DEFINITION_SCHEMA_INVALID"
	definition_version = str(doc.get("definitionVersion", ""))
	var list: Variant = doc.get("facilities", null)
	if not list is Array:
		return "DEFINITION_LIST_INVALID"
	var required := ["id", "category", "lifecycleKind", "widthCells", "heightFloors", "entrances", "buildCostYen", "buildDurationMs", "fixedCostYenPerDay", "contractCapacity", "visitorCapacity", "openingIntervals", "baseRentYenPerDay", "ticketPriceYen", "serviceDurationMs", "variableCostRate", "powerKw", "waterUnitsPerDay", "noiseEmission", "noiseTolerance", "unlockRank", "assetId"]
	var non_negative := ["buildCostYen", "buildDurationMs", "fixedCostYenPerDay", "contractCapacity", "visitorCapacity", "baseRentYenPerDay", "ticketPriceYen", "serviceDurationMs", "powerKw", "waterUnitsPerDay", "noiseEmission", "noiseTolerance", "unlockRank"]
	for definition in list:
		if not definition is Dictionary:
			definitions.clear()
			return "DEFINITION_NOT_OBJECT"
		for field in required:
			if not definition.has(field):
				definitions.clear()
				return "DEFINITION_FIELD_MISSING:%s" % field
		var id := str(definition.id)
		if id.is_empty() or definitions.has(id) or id != id.to_lower():
			definitions.clear()
			return "DEFINITION_ID_INVALID:%s" % id
		if int(definition.widthCells) <= 0 or int(definition.heightFloors) <= 0:
			definitions.clear()
			return "DEFINITION_SIZE_INVALID:%s" % id
		for field in non_negative:
			if int(definition[field]) < 0:
				definitions.clear()
				return "DEFINITION_NEGATIVE:%s:%s" % [id, field]
		var rate := float(definition.variableCostRate)
		if rate < 0.0 or rate > 1.0 or not definition.entrances is Array or not definition.openingIntervals is Array:
			definitions.clear()
			return "DEFINITION_VALUE_INVALID:%s" % id
		for entry in definition.entrances:
			var offset := float(entry.get("xOffsetCells", -1))
			var floor_offset := int(entry.get("floorOffset", -1))
			if offset < 0.0 or offset > float(definition.widthCells) or floor_offset < 0 or floor_offset >= int(definition.heightFloors):
				definitions.clear()
				return "DEFINITION_ENTRANCE_INVALID:%s" % id
		definitions[id] = definition.duplicate(true)
	return ""


func load_event_definitions(doc: Dictionary) -> String:
	event_definitions.clear()
	if int(doc.get("schemaVersion", 0)) != 1:
		return "EVENT_DEFINITION_SCHEMA_INVALID"
	var list: Variant = doc.get("events", null)
	if not list is Array:
		return "EVENT_DEFINITION_LIST_INVALID"
	var notification_codes := {}
	for definition in list:
		if not definition is Dictionary:
			return "EVENT_DEFINITION_ENTRY_INVALID"
		for field in ["id", "title", "category", "cooldownMs"]:
			if not definition.has(field):
				return "EVENT_DEFINITION_FIELD_MISSING:%s" % field
		var event_id := str(definition.id)
		var notification_code := str(definition.get("notificationCode", ""))
		var trigger := str(definition.get("trigger", ""))
		if event_id.is_empty() or event_definitions.has(event_id) or (notification_code.is_empty() and trigger.is_empty()):
			return "EVENT_DEFINITION_ID_INVALID"
		if not notification_code.is_empty():
			if notification_codes.has(notification_code):
				return "EVENT_DEFINITION_NOTIFICATION_CODE_INVALID"
			notification_codes[notification_code] = true
		var end_code := str(definition.get("endNotificationCode", ""))
		if not end_code.is_empty():
			if notification_codes.has(end_code):
				return "EVENT_DEFINITION_NOTIFICATION_CODE_INVALID"
			notification_codes[end_code] = true
		if int(definition.cooldownMs) < 0 or int(definition.get("durationMs", 0)) < 0:
			return "EVENT_DEFINITION_COOLDOWN_INVALID"
		if not trigger.is_empty() and trigger not in ["daily_weighted", "daily_independent"]:
			return "EVENT_DEFINITION_TRIGGER_INVALID"
		if trigger == "daily_independent":
			var months: Variant = definition.get("eligibility", {}).get("months", []) if definition.get("eligibility", {}) is Dictionary else []
			if float(definition.get("activationProbability", 0.0)) < 0.0 or float(definition.get("activationProbability", 0.0)) > 1.0 or not months is Array:
				return "EVENT_DEFINITION_WEIGHT_INVALID"
		if trigger == "daily_weighted":
			if float(definition.get("weight", 0.0)) <= 0.0 or float(definition.get("activationProbability", 0.0)) < 0.0 or float(definition.get("activationProbability", 0.0)) > 1.0:
				return "EVENT_DEFINITION_WEIGHT_INVALID"
		var eligibility: Variant = definition.get("eligibility", {})
		if not eligibility is Dictionary or (eligibility.has("anyOperatingCategory") and not eligibility.anyOperatingCategory is Array):
			return "EVENT_DEFINITION_ELIGIBILITY_INVALID"
		var effect: Variant = definition.get("effect", "none")
		var effect_error := validate_event_effect(effect)
		if not effect_error.is_empty():
			return "EVENT_DEFINITION_EFFECT_INVALID"
		var choices: Variant = definition.get("choices", [])
		if not choices is Array:
			return "EVENT_DEFINITION_CHOICES_INVALID"
		var choice_ids := {}
		for choice in choices:
			if not choice is Dictionary or str(choice.get("id", "")).is_empty() or str(choice.get("label", "")).is_empty():
				return "EVENT_DEFINITION_CHOICE_INVALID"
			var choice_id := str(choice.id)
			if choice_ids.has(choice_id) or int(choice.get("costYen", 0)) < 0:
				return "EVENT_DEFINITION_CHOICE_INVALID"
			choice_ids[choice_id] = true
			var choice_effect_error := validate_event_effect(choice.get("effect", effect))
			if not choice_effect_error.is_empty():
				return "EVENT_DEFINITION_EFFECT_INVALID"
		if not choices.is_empty() and trigger != "daily_weighted":
			return "EVENT_DEFINITION_CHOICES_TRIGGER_INVALID"
		if not choices.is_empty() and int(definition.get("durationMs", 0)) <= 0:
			return "EVENT_DEFINITION_CHOICE_DURATION_INVALID"
		event_definitions[event_id] = definition.duplicate(true)
	return ""


func validate_event_effect(effect: Variant) -> String:
	if not effect is Dictionary:
		return "" if str(effect) in ["none", ""] else "EVENT_DEFINITION_EFFECT_INVALID"
	if str(effect.get("type", "")) != "demand_multiplier" or float(effect.get("value", 0.0)) <= 0.0:
		return "EVENT_DEFINITION_EFFECT_INVALID"
	if effect.has("categories") and not effect.categories is Array:
		return "EVENT_DEFINITION_EFFECT_INVALID"
	return ""


# ---------------------------------------------------------------- helpers

func take_id(kind: String) -> int:
	var value := int(next_ids.get(kind, 1))
	next_ids[kind] = value + 1
	return value


func rng(stream_name: String) -> RandomNumberGenerator:
	return rng_streams[stream_name]


func has_unlimited_cash() -> bool:
	return sandbox or unlimited_cash


func schedule(at_ms: int, priority: int, entity_id: int, kind: String, generation: int) -> void:
	events.push([at_ms, priority, entity_id, take_id("seq"), kind, generation])


func day_number() -> int:
	return int(time_ms / DAY_MS) + 1


func day_start_ms() -> int:
	return (day_number() - 1) * DAY_MS


func minute_of_day() -> int:
	return int((time_ms % DAY_MS) / 60_000)


## Calendar (draft, SPEC_REVIEW_V05 2026-11-28): derived from the day number only, never saved.
## 1 month = 7 days (one week), 12 months a year, Day 1 = year 1, April (spring).
const DAYS_PER_MONTH := 7
const FIRST_MONTH := 4


func calendar(day: int = -1) -> Dictionary:
	var value := day if day > 0 else day_number()
	var month_index := int((value - 1) / DAYS_PER_MONTH) + FIRST_MONTH - 1
	var month := month_index % 12 + 1
	var season := "春" if month in [3, 4, 5] else ("夏" if month in [6, 7, 8] else ("秋" if month in [9, 10, 11] else "冬"))
	return {"year": int(month_index / 12) + 1, "month": month, "dayOfMonth": (value - 1) % DAYS_PER_MONTH + 1, "season": season}


func is_weekday(day: int = -1) -> bool:
	var value := day if day > 0 else day_number()
	return ((value - 1) % 7) < 5


func format_clock() -> String:
	var minutes := minute_of_day()
	return "Day %d %s %02d:%02d" % [day_number(), "平日" if is_weekday() else "休日", int(minutes / 60), minutes % 60]


static func floor_index(floor_number: int) -> int:
	return floor_number - 1 if floor_number >= 1 else floor_number


static func floor_from_index(index: int) -> int:
	return index + 1 if index >= 0 else index


func floor_row(floor_number: int, create: bool = false) -> Array:
	if floors.has(floor_number):
		return floors[floor_number]
	var row: Array = []
	row.resize(width)
	row.fill(0)
	if create:
		floors[floor_number] = row
	return row


func has_floor(floor_number: int, cell: int) -> bool:
	if cell < 0 or cell >= width or not floors.has(floor_number):
		return false
	return int(floors[floor_number][cell]) != 0


func add_ledger(category: String, amount: int, facility_id: int = 0, note: String = "") -> void:
	if amount == 0:
		return
	var entry := {"id": take_id("ledger"), "timeMs": time_ms, "day": day_number(), "category": category, "amountYen": amount, "facilityId": facility_id, "note": note}
	ledger.append(entry)
	cash += amount
	economy.on_ledger(entry)


func notify(severity: String, code: String, text: String, target: Dictionary = {}) -> void:
	# Aggregate the same cause/target within 30 game minutes.
	var target_key := JSON.stringify(target)
	_record_event(code, text, target, target_key)
	for i in range(notifications.size() - 1, -1, -1):
		var existing: Dictionary = notifications[i]
		if time_ms - int(existing.timeMs) > 1_800_000:
			break
		if existing.code == code and existing.targetKey == target_key:
			existing["count"] = int(existing.count) + 1
			existing["text"] = text
			existing["lastMs"] = time_ms
			if code == "CONGESTION":
				existing["resolvedSinceMs"] = -1
			return
	var notification := {"timeMs": time_ms, "lastMs": time_ms, "day": day_number(), "severity": severity, "code": code, "text": text, "target": target, "targetKey": target_key, "count": 1}
	if code == "CONGESTION":
		notification["resolvedSinceMs"] = -1
	notifications.append(notification)
	emit_signal("notification_raised", notification)
	if notifications.size() > 200:
		notifications.pop_front()


func _notify_missing_facility_assets(asset_ids: Array) -> void:
	if asset_ids.is_empty():
		return
	for existing in notifications:
		var target: Variant = existing.get("target", {})
		if str(existing.get("code", "")) == "ASSET_PLACEHOLDER" and target is Dictionary and target.get("assetIds", []) == asset_ids:
			return
	notify("warning", "ASSET_PLACEHOLDER", "施設画像が未登録のため、%d種を矩形プレースホルダーで表示しています。" % asset_ids.size(), {"assetIds": asset_ids.duplicate()})


func _record_event(notification_code: String, summary: String, target: Dictionary, target_key: String) -> void:
	var start_definition: Dictionary = {}
	var end_definition: Dictionary = {}
	for event_definition in event_definitions.values():
		if str(event_definition.get("notificationCode", "")) == notification_code:
			start_definition = event_definition
			break
		if str(event_definition.get("endNotificationCode", "")) == notification_code:
			end_definition = event_definition
			break
	if not end_definition.is_empty():
		for index in range(event_history.size() - 1, -1, -1):
			var active_instance: Dictionary = event_history[index]
			if str(active_instance.definitionId) != str(end_definition.id) or str(active_instance.get("targetKey", "")) != target_key or str(active_instance.get("state", "")) != "active":
				continue
			active_instance["state"] = "completed"
			touch_events()
			active_instance["endTimeMs"] = time_ms
			active_instance["lastMs"] = time_ms
			active_instance["endSummary"] = summary
			return
	if start_definition.is_empty():
		return
	var definition_id := str(start_definition.id)
	var cooldown_ms := int(start_definition.cooldownMs)
	var duration_ms := int(start_definition.get("durationMs", 0))
	var active_event := start_definition.has("endNotificationCode") or duration_ms > 0
	for index in range(event_history.size() - 1, -1, -1):
		var previous: Dictionary = event_history[index]
		if str(previous.definitionId) != definition_id or str(previous.get("targetKey", "")) != target_key:
			continue
		if str(previous.get("state", "")) != "active":
			if time_ms - int(previous.get("lastMs", previous.startTimeMs)) > cooldown_ms:
				break
			return
		previous["lastMs"] = time_ms
		if duration_ms > 0:
			previous["endTimeMs"] = maxi(int(previous.get("endTimeMs", time_ms)), time_ms + duration_ms)
		previous["occurrences"] = int(previous.get("occurrences", 1)) + 1
		previous["summary"] = summary
		return
	var instance_id := take_id("event")
	touch_events()
	event_history.append({
		"id": instance_id,
		"definitionId": definition_id,
		"startTimeMs": time_ms,
		"endTimeMs": time_ms + duration_ms if duration_ms > 0 else time_ms,
		"lastMs": time_ms,
		"targets": target.duplicate(true),
		"targetKey": target_key,
		"state": "active" if active_event else "completed",
		"choice": "",
		"appliedEffectIds": [],
		"occurrences": 1,
		"summary": summary,
	})
	prune_event_history()


func prune_event_history(max_entries: int = 500) -> void:
	while event_history.size() > max_entries:
		var removable := -1
		for index in event_history.size():
			if str(event_history[index].get("state", "")) != "active":
				removable = index
				break
		if removable < 0:
			break
		event_history.remove_at(removable)


func population() -> int:
	var total := 0
	for contract in contracts.values():
		total += int(contract.get("people", 0))
	return total


func people_in_building() -> int:
	var total := 0
	for person in persons.values():
		if str(person.state) != "Outside":
			total += 1
	return total


# ---------------------------------------------------------------- commands

func submit(kind: String, payload: Dictionary = {}) -> Dictionary:
	var payload_error := _validate_command_payload(kind, payload)
	if not payload_error.is_empty():
		return {"success": false, "reasonCode": payload_error, "affectedIds": [], "costYen": 0, "warnings": []}
	var challenge_gate := _challenge_command_gate_reason()
	if not challenge_gate.is_empty():
		return {"success": false, "reasonCode": challenge_gate, "affectedIds": [], "costYen": 0, "warnings": []}
	if payload.has("expectedRevision") and int(payload.expectedRevision) != revision:
		return {"success": false, "reasonCode": "STALE_REVISION", "affectedIds": [], "costYen": 0, "warnings": []}
	if kind == "ResolveEventChoice":
		var choice_result: Dictionary = event_system.resolve_choice(int(payload.eventInstanceId), str(payload.choiceId))
		if bool(choice_result.get("success", false)):
			revision += 1
			choice_result["affectedIds"] = [int(payload.eventInstanceId)]
			choice_result["costYen"] = int(choice_result.get("costYen", 0))
			choice_result["warnings"] = []
		else:
			choice_result["affectedIds"] = []
			choice_result["costYen"] = 0
			choice_result["warnings"] = []
		return choice_result
	var validation: Dictionary = building.validate(kind, payload)
	if not validation.ok:
		return {"success": false, "reasonCode": validation.reason, "affectedIds": validation.get("affected", []), "costYen": 0, "warnings": []}
	var result: Dictionary = building.commit(kind, payload, validation)
	result["success"] = true
	result["reasonCode"] = ""
	result["costYen"] = int(validation.get("cost", 0))
	result["warnings"] = validation.get("warnings", [])
	revision += 1
	return result


func _validate_command_payload(kind: String, payload: Dictionary) -> String:
	if not COMMAND_PAYLOAD_FIELDS.has(kind):
		return "UNKNOWN_COMMAND"
	var schema: Dictionary = COMMAND_PAYLOAD_FIELDS[kind]
	var accepted: Array = schema.required + schema.optional + ["expectedRevision"]
	for key in payload:
		if not accepted.has(str(key)):
			return "PAYLOAD_FIELD_UNKNOWN:%s" % str(key)
	for key in schema.required:
		if not payload.has(str(key)):
			return "PAYLOAD_FIELD_MISSING:%s" % str(key)
	if payload.has("expectedRevision") and (not _is_integer_value(payload.expectedRevision) or int(payload.expectedRevision) < 0):
		return "PAYLOAD_FIELD_INVALID:expectedRevision"
	for key in payload:
		var value: Variant = payload[key]
		if str(key) == "definitionId":
			if not value is String or str(value).is_empty():
				return "PAYLOAD_FIELD_INVALID:%s" % str(key)
		elif str(key) == "choiceId":
			if not value is String or str(value).is_empty():
				return "PAYLOAD_FIELD_INVALID:%s" % str(key)
		elif str(key) == "confirmTermination":
			if not value is bool:
				return "PAYLOAD_FIELD_INVALID:%s" % str(key)
		elif str(key) == "stops":
			if not value is Array:
				return "PAYLOAD_FIELD_INVALID:%s" % str(key)
			for stop in value:
				if not _is_integer_value(stop):
					return "PAYLOAD_FIELD_INVALID:%s" % str(key)
		else:
			if not _is_integer_value(value):
				return "PAYLOAD_FIELD_INVALID:%s" % str(key)
	return ""


func _traffic_challenge_trial_running() -> bool:
	var challenge: Dictionary = flags.get("trafficChallenge", {})
	if str(challenge.get("stage", "")) not in ["baseline_running", "comparison_running"]:
		return false
	var expected_participants: int = challenge.get("destinations", []).size()
	if int(challenge.get("arrivalsProcessed", 0)) < expected_participants:
		return true
	var participant_states: Dictionary = challenge.get("participantStates", {})
	if participant_states.size() != expected_participants:
		return true
	for participant_state in participant_states.values():
		if str(participant_state) not in ["completed", "failed"]:
			return true
	return false


func _challenge_command_gate_reason() -> String:
	if str(scenario.get("id", "")) != "traffic_challenge":
		return ""
	var challenge: Dictionary = flags.get("trafficChallenge", {})
	if str(challenge.get("stage", "")) == "ready":
		return "CHALLENGE_BASELINE_REQUIRED"
	if _traffic_challenge_trial_running():
		return "CHALLENGE_TRIAL_RUNNING"
	return ""


func preview(kind: String, payload: Dictionary) -> Dictionary:
	var payload_error := _validate_command_payload(kind, payload)
	if not payload_error.is_empty():
		return {"ok": false, "reason": payload_error, "affected": [], "cost": 0, "warnings": []}
	if kind == "ResolveEventChoice":
		return {"ok": false, "reason": "PREVIEW_UNAVAILABLE", "affected": [], "cost": 0, "warnings": []}
	var challenge_gate := _challenge_command_gate_reason()
	if not challenge_gate.is_empty():
		return {"ok": false, "reason": challenge_gate, "affected": [], "cost": 0, "warnings": []}
	if payload.has("expectedRevision") and int(payload.expectedRevision) != revision:
		return {"ok": false, "reason": "STALE_REVISION", "affected": [], "cost": 0, "warnings": []}
	return building.validate(kind, payload)


func resolve_event_choice(event_instance_id: int, choice_id: String) -> Dictionary:
	return submit("ResolveEventChoice", {"eventInstanceId": event_instance_id, "choiceId": choice_id})


# ---------------------------------------------------------------- update

func step_second() -> void:
	var step_start_time_ms := int(time_ms)
	var target_time_ms := time_ms + STEP_MS
	_process_events_before(target_time_ms)
	time_ms = target_time_ms
	event_system.advance()
	# Fixed order: construction -> graph -> utilities -> contracts/demand -> elevators/people -> stats.
	building.advance()
	if transport.dirty:
		transport.rebuild()
	economy.accrue_operable_time(STEP_MS)
	if time_ms % TEN_MIN_MS == 0:
		economy.evaluate_utilities()
	if time_ms % DAY_MS == 0:
		economy.close_day()
		agents.plan_day()
		event_system.on_day_started(day_number())
	if time_ms % DAY_MS == 8 * 3_600_000:
		economy.recruit()
	if time_ms % FIVE_MIN_MS == 0:
		if str(scenario.get("id", "")) != "traffic_challenge":
			transport.refresh_cost_estimates()
			economy.spawn_demand()
			economy.check_congestion()
	if time_ms % HOTEL_TICK_MS == 0:
		hotel_system.tick()
	_process_events()
	agents.advance_walkers(STEP_MS, step_start_time_ms)
	agents.advance_waiters()
	if time_ms % STRANDED_RETRY_MS == 0:
		agents.retry_stranded()
	_update_notification_resolution()


func _update_notification_resolution() -> void:
	# shaft_stats scans every wait sample and queue; several CONGESTION notices usually point at the same shaft,
	# so compute each shaft's stats once per step (same inputs, same result).
	var stats_by_shaft := {}
	for notification in notifications:
		if notification.get("code", "") != "CONGESTION":
			continue
		var resolved_since := int(notification.get("resolvedSinceMs", -1))
		if resolved_since >= 0 and time_ms - resolved_since >= 300_000:
			continue
		var target: Dictionary = notification.get("target", {})
		var shaft_id := int(target.get("shaftId", 0))
		if not shafts.has(shaft_id):
			continue
		if not stats_by_shaft.has(shaft_id):
			stats_by_shaft[shaft_id] = transport.shaft_recovery_stats(shaft_id)
		var stats: Dictionary = stats_by_shaft[shaft_id]
		var recovered := float(stats.averageSec) >= 0.0 and float(stats.averageSec) < 45.0 and float(stats.currentMaxSec) < 60.0
		if not recovered:
			notification["resolvedSinceMs"] = -1
		elif resolved_since < 0:
			notification["resolvedSinceMs"] = time_ms


func advance_seconds(count: int) -> void:
	for i in count:
		step_second()


func _process_events() -> void:
	while events.size() > 0:
		var top: Array = events.peek()
		if int(top[0]) > time_ms:
			break
		events.pop()
		var event_at_ms := maxi(time_ms, int(top[0]))
		var kind := str(top[4])
		match kind:
			"car":
				transport.on_car_event(int(top[2]), int(top[5]), event_at_ms)
			"person":
				agents.on_wake(int(top[2]), int(top[5]), event_at_ms)
			"challenge_arrival":
				_process_challenge_arrival(int(top[2]), int(top[5]))


func _process_events_before(exclusive_time_ms: int) -> void:
	while events.size() > 0:
		var top: Array = events.peek()
		var event_at_ms := maxi(time_ms, int(top[0]))
		if event_at_ms >= exclusive_time_ms:
			break
		time_ms = event_at_ms
		_process_events()


func _process_challenge_arrival(person_index: int, trial_id: int) -> void:
	var challenge: Dictionary = flags.get("trafficChallenge", {})
	if int(challenge.get("trialId", -1)) != trial_id or str(challenge.get("stage", "")) not in ["baseline_running", "comparison_running"]:
		return
	var destinations: Array = challenge.get("destinations", [])
	if person_index < 0 or person_index >= destinations.size():
		return
	var person: Dictionary = agents.spawn("challenge", {"challengeIndex": person_index})
	var participant_states: Dictionary = challenge.get("participantStates", {})
	participant_states[str(person.id)] = "outbound"
	challenge["participantStates"] = participant_states
	flags["trafficChallenge"] = challenge
	agents.go(person, int(destinations[person_index]), float(entrance.x), "challenge_outbound")
	challenge = flags.get("trafficChallenge", {})
	var trip_ids: Array = challenge.get("tripIds", [])
	trip_ids.append(int(person.get("trafficTripId", 0)))
	challenge["tripIds"] = trip_ids
	challenge["arrivalsProcessed"] = int(challenge.get("arrivalsProcessed", 0)) + 1
	flags["trafficChallenge"] = challenge


# ---------------------------------------------------------------- persistence

func to_dict() -> Dictionary:
	var floor_doc := {}
	for floor_number in floors:
		floor_doc[str(floor_number)] = floors[floor_number].duplicate()
	var rng_doc := {}
	for stream_name in rng_streams:
		rng_doc[stream_name] = str(rng_streams[stream_name].state)
	var doc := {
		"schemaVersion": SCHEMA_VERSION,
		"gameVersion": GAME_VERSION,
		"definitionVersion": definition_version,
		"scenarioId": str(scenario.get("id", "")),
		"scenario": scenario.duplicate(true),
		"seed": seed,
		"clock": {"timeMs": time_ms, "speed": saved_speed},
		"cashYen": cash,
		"initialCashYen": initial_cash,
		"sandbox": sandbox,
		"rank": rank,
		"rankStreak": rank_streak,
		"widthCells": width,
		"minFloor": min_floor,
		"maxFloor": max_floor,
		"revision": revision,
		"topologyVersion": topology_version,
		"demandCoefficient": demand_coefficient,
		"regionDemand": region_demand,
		"nextIds": next_ids.duplicate(),
		"entrance": entrance.duplicate(),
		"floors": floor_doc,
		"facilities": _sorted_values(facilities),
		"stairs": _sorted_values(stairs),
		"shafts": _sorted_values(shafts),
		"queues": queues.duplicate(true),
		"persons": _sorted_values(persons),
		"contracts": _sorted_values(contracts),
		"ledger": ledger.duplicate(true),
		"pendingSimulationEvents": events.sorted_items(),
		"rng": rng_doc,
		"stats": stats.duplicate(true),
		"flags": flags.duplicate(),
		"reports": reports.duplicate(true),
		"dayReport": day_report.duplicate(true),
		"utility": utility.duplicate(),
		"waitEstimates": transport.wait_estimates.duplicate(),
		"notifications": notifications.duplicate(true),
		"eventHistory": event_history.duplicate(true),
	}
	if not hotel.is_empty():
		doc["hotel"] = hotel.duplicate(true)
	return doc


func _sorted_values(source: Dictionary) -> Array:
	var keys := source.keys()
	keys.sort()
	var list: Array = []
	for key in keys:
		list.append(source[key].duplicate(true))
	return list


## Builds a candidate world from a save document. Returns "" on success.
## The caller swaps worlds only after success, so a failure never touches the live game.
func load_dict(doc_in: Dictionary, defs_doc: Dictionary) -> String:
	var shape_error := _validate_save_shape(doc_in)
	if not shape_error.is_empty():
		return shape_error
	var doc: Dictionary = _normalize(doc_in.duplicate(true))
	if int(doc.get("schemaVersion", 0)) != SCHEMA_VERSION:
		return "SAVE_SCHEMA_UNSUPPORTED"
	for key in ["clock", "cashYen", "initialCashYen", "floors", "facilities", "stairs", "shafts", "queues", "persons", "contracts", "ledger", "pendingSimulationEvents", "rng", "nextIds"]:
		if not doc.has(key):
			return "SAVE_FIELD_MISSING:%s" % key
	var error := load_definitions(defs_doc)
	if not error.is_empty():
		return error
	var event_definitions_doc: Variant = load_json(EVENT_DEFINITIONS_PATH)
	if not event_definitions_doc is Dictionary:
		return "EVENT_DEFINITIONS_MISSING"
	error = load_event_definitions(event_definitions_doc)
	if not error.is_empty():
		return error
	scenario = doc.get("scenario", {})
	seed = int(doc.get("seed", 0))
	time_ms = int(doc.clock.get("timeMs", 0))
	saved_speed = int(doc.clock.get("speed", 0))
	cash = int(doc.cashYen)
	initial_cash = int(doc.initialCashYen)
	sandbox = bool(doc.get("sandbox", false))
	var scenario_flags: Dictionary = scenario.get("flags", {}) if scenario is Dictionary else {}
	unlimited_cash = sandbox or bool(scenario_flags.get("unlimitedCash", false))
	all_unlocked = sandbox or bool(scenario_flags.get("allUnlocked", false))
	rank = int(doc.get("rank", 1))
	rank_streak = int(doc.get("rankStreak", 0))
	width = int(doc.get("widthCells", 64))
	min_floor = int(doc.get("minFloor", -3))
	max_floor = int(doc.get("maxFloor", 10))
	revision = int(doc.get("revision", 0))
	topology_version = int(doc.get("topologyVersion", 1))
	demand_coefficient = float(doc.get("demandCoefficient", 0.08))
	region_demand = int(doc.get("regionDemand", 80))
	next_ids = doc.nextIds
	entrance = doc.get("entrance", {"floor": 1, "x": 32})
	floors.clear()
	for key in doc.floors:
		var row: Array = doc.floors[key]
		if row.size() != width:
			return "SAVE_FLOOR_WIDTH_INVALID"
		floors[int(key)] = row
	facilities = _index_by_id(doc.facilities)
	touch_facilities()
	stairs = _index_by_id(doc.stairs)
	shafts = _index_by_id(doc.shafts)
	persons = _index_by_id(doc.persons)
	contracts = _index_by_id(doc.contracts)
	queues = doc.queues
	ledger = doc.ledger
	events = EventHeap.new()
	for entry in doc.pendingSimulationEvents:
		events.push(entry)
	rng_streams.clear()
	for stream_name in ["agents", "demand", "contracts", "events"]:
		var generator := RandomNumberGenerator.new()
		if not doc.rng.has(stream_name) and stream_name != "events":
			return "SAVE_RNG_MISSING"
		generator.seed = hash("%d:%s" % [seed, stream_name])
		if doc.rng.has(stream_name):
			generator.state = str(doc.rng[stream_name]).to_int()
		rng_streams[stream_name] = generator
	stats = doc.get("stats", {})
	stats["tripSamples"] = stats.get("tripSamples", [])
	stats["transportEvents"] = stats.get("transportEvents", [])
	stats["censoredWaits"] = stats.get("censoredWaits", [])
	stats["demandLambdaOverflow"] = float(stats.get("demandLambdaOverflow", 0.0))
	stats["rideLoadSegments"] = stats.get("rideLoadSegments", [])
	flags = doc.get("flags", {})
	reports = doc.get("reports", [])
	day_report = doc.get("dayReport", economy.empty_day_report(day_number()))
	utility = doc.get("utility", {})
	hotel = doc.get("hotel", {})
	notifications = doc.get("notifications", [])
	event_history = doc.get("eventHistory", [])
	touch_events()
	var next_event_id := int(next_ids.get("event", 1))
	var loaded_event_ids := {}
	for event_instance in event_history:
		if not event_instance is Dictionary:
			return "SAVE_EVENT_HISTORY_INVALID"
		for field in ["id", "definitionId", "startTimeMs", "endTimeMs", "targets", "state", "choice", "appliedEffectIds"]:
			if not event_instance.has(field):
				return "SAVE_EVENT_HISTORY_INVALID"
		var loaded_event_id := int(event_instance.id)
		if loaded_event_id <= 0 or int(event_instance.endTimeMs) < int(event_instance.startTimeMs):
			return "SAVE_EVENT_HISTORY_INVALID"
		if str(event_instance.state) not in ["active", "completed", "choice_pending"]:
			return "SAVE_EVENT_HISTORY_INVALID"
		if not event_instance.targets is Dictionary or not event_instance.appliedEffectIds is Array:
			return "SAVE_EVENT_HISTORY_INVALID"
		if not event_definitions.has(str(event_instance.definitionId)) or loaded_event_ids.has(loaded_event_id):
			return "SAVE_EVENT_HISTORY_INVALID"
		if event_instance.has("effect") and not validate_event_effect(event_instance.effect).is_empty():
			return "SAVE_EVENT_HISTORY_INVALID"
		if str(event_instance.state) == "choice_pending" and event_definitions[str(event_instance.definitionId)].get("choices", []).is_empty():
			return "SAVE_EVENT_HISTORY_INVALID"
		loaded_event_ids[loaded_event_id] = true
		next_event_id = maxi(next_event_id, loaded_event_id + 1)
	next_ids["event"] = next_event_id
	error = validate_invariants()
	if not error.is_empty():
		return error
	var saved_topology := topology_version
	transport.rebuild()
	topology_version = saved_topology
	transport.wait_estimates = doc.get("waitEstimates", {})
	agents.rebuild_indexes()
	_notify_missing_facility_assets(defs_doc.get("assetWarnings", []))
	return ""


func _is_save_number(value: Variant) -> bool:
	return value is int or value is float


func _is_save_number_array(value: Variant, expected_size: int = -1) -> bool:
	if not value is Array or (expected_size >= 0 and value.size() != expected_size):
		return false
	for item in value:
		if not _is_save_number(item):
			return false
	return true


func _validate_save_record_array(value: Variant, fields: Array, unique_ids: bool = false) -> bool:
	if not value is Array:
		return false
	var seen_ids := {}
	for record in value:
		if not record is Dictionary:
			return false
		for field in fields:
			if not record.has(field):
				return false
		if unique_ids:
			if not _is_save_number(record.id) or int(record.id) <= 0 or seen_ids.has(int(record.id)):
				return false
			seen_ids[int(record.id)] = true
	return true


func _validate_save_shape(doc: Dictionary) -> String:
	for key in ["clock", "floors", "facilities", "stairs", "shafts", "queues", "persons", "contracts", "ledger", "pendingSimulationEvents", "rng", "nextIds"]:
		if not doc.has(key):
			return "SAVE_FIELD_MISSING:%s" % key
	if not doc.clock is Dictionary or not _is_save_number(doc.clock.get("timeMs", null)) or not _is_save_number(doc.clock.get("speed", null)):
		return "SAVE_CLOCK_INVALID"
	if int(doc.clock.timeMs) < 0 or not [0, 1, 2, 4, 8].has(int(doc.clock.speed)):
		return "SAVE_CLOCK_INVALID"
	for key in ["cashYen", "initialCashYen"]:
		if not _is_save_number(doc.get(key, null)):
			return "SAVE_NUMBER_INVALID:%s" % key
	for key in ["seed", "widthCells", "minFloor", "maxFloor", "rank", "rankStreak", "revision", "topologyVersion", "regionDemand"]:
		if doc.has(key) and not _is_save_number(doc[key]):
			return "SAVE_NUMBER_INVALID:%s" % key
	for key in ["demandCoefficient"]:
		if doc.has(key) and not _is_save_number(doc[key]):
			return "SAVE_NUMBER_INVALID:%s" % key
	for key in ["sandbox"]:
		if doc.has(key) and not doc[key] is bool:
			return "SAVE_FIELD_INVALID:%s" % key
	for key in ["floors", "queues", "rng", "nextIds", "scenario"]:
		if not doc[key] is Dictionary:
			return "SAVE_FIELD_INVALID:%s" % key
	for key in ["id", "difficultyId"]:
		if doc.scenario.has(key) and not doc.scenario[key] is String:
			return "SAVE_SCENARIO_INVALID"
	if doc.scenario.has("constructionCostMultiplier") and not _is_save_number(doc.scenario.constructionCostMultiplier):
		return "SAVE_SCENARIO_INVALID"
	if doc.scenario.has("floorLimits"):
		if not doc.scenario.floorLimits is Dictionary:
			return "SAVE_SCENARIO_INVALID"
		for key in ["minimum", "maximum"]:
			if doc.scenario.floorLimits.has(key) and not _is_save_number(doc.scenario.floorLimits[key]):
				return "SAVE_SCENARIO_INVALID"
	if doc.scenario.has("initialFloors"):
		if not doc.scenario.initialFloors is Array:
			return "SAVE_SCENARIO_INVALID"
		for floor in doc.scenario.initialFloors:
			if not floor is Dictionary:
				return "SAVE_SCENARIO_INVALID"
			for key in ["floor", "startCell", "cellCount"]:
				if not _is_save_number(floor.get(key, null)):
					return "SAVE_SCENARIO_INVALID"
	if not doc.get("entrance", {}) is Dictionary:
		return "SAVE_FIELD_INVALID:entrance"
	for key in ["floor", "x"]:
		if not _is_save_number(doc.get("entrance", {}).get(key, null)):
			return "SAVE_ENTRANCE_INVALID"
	for key in doc.nextIds:
		if not _is_save_number(doc.nextIds[key]) or int(doc.nextIds[key]) < 1:
			return "SAVE_NEXT_ID_INVALID"
	if not _validate_save_record_array(doc.facilities, ["id", "definitionId", "x", "floor", "state", "remainingMs", "completedAtMs", "contractId", "inUse", "present", "queue", "samples"], true):
		return "SAVE_FACILITIES_INVALID"
	for facility in doc.facilities:
		for key in ["id", "x", "floor", "remainingMs", "completedAtMs", "contractId", "inUse", "present"]:
			if not _is_save_number(facility[key]):
				return "SAVE_FACILITY_FIELD_INVALID:%s" % key
		for key in ["definitionId", "state"]:
			if not facility[key] is String:
				return "SAVE_FACILITY_FIELD_INVALID:%s" % key
		for key in ["rentSetting", "accessSec", "lowDays", "parked", "nextCarId", "priceRate"]:
			if facility.has(key) and not _is_save_number(facility[key]):
				return "SAVE_FACILITY_FIELD_INVALID:%s" % key
		if facility.has("roomState") and str(facility.roomState) not in ["Ready", "Occupied", "Dirty", "Cleaning", "Offline"]:
			return "SAVE_FACILITY_FIELD_INVALID:roomState"
	if not _validate_save_record_array(doc.stairs, ["id", "x", "lower", "upper"], true):
		return "SAVE_STAIRS_INVALID"
	for stair in doc.stairs:
		for key in ["id", "x", "lower", "upper"]:
			if not _is_save_number(stair[key]):
				return "SAVE_STAIRS_INVALID"
	if not _validate_save_record_array(doc.shafts, ["id", "x", "bottom", "top", "floor", "capacity", "passengers", "stops", "state", "lifecycle"], true):
		return "SAVE_SHAFTS_INVALID"
	for shaft in doc.shafts:
		for key in ["id", "x", "bottom", "top", "floor", "capacity"]:
			if not _is_save_number(shaft[key]):
				return "SAVE_SHAFT_FIELD_INVALID:%s" % key
		for key in ["state", "lifecycle"]:
			if not shaft[key] is String:
				return "SAVE_SHAFT_FIELD_INVALID:%s" % key
		for key in ["remainingMs", "completedAtMs", "maxSpeed", "acceleration", "fromFloor", "target", "dir", "departMs", "arriveMs", "gen", "transported", "extensionRemainingMs", "pendingBottom", "pendingTop"]:
			if shaft.has(key) and not _is_save_number(shaft[key]):
				return "SAVE_SHAFT_FIELD_INVALID:%s" % key
	if not _validate_save_record_array(doc.persons, ["id", "kind", "state", "floor", "x", "homeId", "workId", "legs", "itinerary", "legIndex"], true):
		return "SAVE_PERSONS_INVALID"
	for person in doc.persons:
		for key in ["id", "floor", "x", "homeId", "workId", "legIndex"]:
			if not _is_save_number(person[key]):
				return "SAVE_PERSON_FIELD_INVALID:%s" % key
		for key in ["kind", "state"]:
			if not person[key] is String:
				return "SAVE_PERSON_FIELD_INVALID:%s" % key
		for key in ["contractId", "legRef", "legTimerMs", "targetFacility", "destFloor", "destX", "stress", "restSinceMs", "tripWaitMs", "tripStairs", "tripCrowdMs", "tripNoiseMs", "tripExposureMs", "queueWaitCarryMs", "queueEnterMs", "lastAlternativeCheckMs", "legStartMs", "gen", "lunchMs", "leaveMs", "returnMs", "price", "parkingId", "parkingCar", "arrivalFacilityId", "bookingId"]:
			if person.has(key) and not _is_save_number(person[key]):
				return "SAVE_PERSON_FIELD_INVALID:%s" % key
		if person.has("arrivalVia") and not person.arrivalVia is String:
			return "SAVE_PERSON_FIELD_INVALID:arrivalVia"
	if not _validate_save_record_array(doc.contracts, ["id", "facilityId", "rent", "startMs", "daysLeft", "lowDays", "leaving", "people"], true):
		return "SAVE_CONTRACTS_INVALID"
	for contract in doc.contracts:
		for key in ["id", "facilityId", "rent", "startMs", "daysLeft", "lowDays", "people"]:
			if not _is_save_number(contract[key]):
				return "SAVE_CONTRACT_FIELD_INVALID:%s" % key
		if not contract.leaving is bool:
			return "SAVE_CONTRACT_FIELD_INVALID:leaving"
	if not _validate_save_record_array(doc.ledger, ["id", "timeMs", "category", "amountYen", "facilityId"], true):
		return "SAVE_LEDGER_INVALID"
	for entry in doc.ledger:
		for key in ["id", "timeMs", "amountYen", "facilityId"]:
			if not _is_save_number(entry[key]):
				return "SAVE_LEDGER_INVALID"
		if not entry.category is String:
			return "SAVE_LEDGER_INVALID"
	for facility in doc.facilities:
		if not facility.queue is Array or not facility.samples is Array:
			return "SAVE_FACILITY_ARRAY_INVALID"
		if not _is_save_number_array(facility.queue):
			return "SAVE_FACILITY_QUEUE_INVALID"
		for sample in facility.samples:
			if not _is_save_number_array(sample, 3):
				return "SAVE_FACILITY_SAMPLES_INVALID"
	for shaft in doc.shafts:
		if not shaft.passengers is Array or not shaft.stops is Array:
			return "SAVE_SHAFT_ARRAY_INVALID"
		for key in ["passengers", "stops", "pendingStops", "alighting", "boarding"]:
			if shaft.has(key) and not _is_save_number_array(shaft[key]):
				return "SAVE_SHAFT_ARRAY_INVALID"
		if shaft.has("reserved"):
			if not shaft.reserved is Dictionary:
				return "SAVE_SHAFT_RESERVATIONS_INVALID"
			for reservation_key in shaft.reserved:
				if not _is_save_number(shaft.reserved[reservation_key]):
					return "SAVE_SHAFT_RESERVATIONS_INVALID"
		if shaft.has("extensionStops") and not _is_save_number_array(shaft.extensionStops):
			return "SAVE_SHAFT_ARRAY_INVALID"
	for person in doc.persons:
		if not person.legs is Array or not person.itinerary is Array:
			return "SAVE_PERSON_ARRAY_INVALID"
		if not _is_save_number_array(person.itinerary):
			return "SAVE_PERSON_ARRAY_INVALID"
		for leg in person.legs:
			if not leg is Dictionary or not leg.has("type"):
				return "SAVE_PERSON_LEGS_INVALID"
			match str(leg.type):
				"walk":
					if not _is_save_number(leg.get("floor", null)) or not _is_save_number(leg.get("x", null)):
						return "SAVE_PERSON_LEGS_INVALID"
				"stair", "ev":
					for key in ["ref", "from", "to", "x"]:
						if not _is_save_number(leg.get(key, null)):
							return "SAVE_PERSON_LEGS_INVALID"
				_:
					return "SAVE_PERSON_LEGS_INVALID"
	for queue_key in doc.queues:
		if not _is_save_number_array(doc.queues[queue_key]):
			return "SAVE_QUEUE_INVALID"
	if not doc.floors is Dictionary or doc.floors.is_empty():
		return "SAVE_FLOORS_INVALID"
	var width := int(doc.get("widthCells", 64))
	if width <= 0 or width > 512:
		return "SAVE_FLOOR_WIDTH_INVALID"
	for floor_key in doc.floors:
		var row: Variant = doc.floors[floor_key]
		if not str(floor_key).is_valid_int() or int(floor_key) == 0 or not row is Array or row.size() != width:
			return "SAVE_FLOOR_WIDTH_INVALID"
		for cell in row:
			if not _is_save_number(cell):
				return "SAVE_FLOOR_CELL_INVALID"
	if not doc.pendingSimulationEvents is Array:
		return "SAVE_EVENTS_INVALID"
	for event in doc.pendingSimulationEvents:
		if not event is Array or event.size() < 6 or not event[4] is String:
			return "SAVE_EVENTS_INVALID"
		for index in [0, 1, 2, 3, 5]:
			if not _is_save_number(event[index]):
				return "SAVE_EVENTS_INVALID"
	if not doc.rng.has("agents") or not doc.rng.has("demand") or not doc.rng.has("contracts"):
		return "SAVE_RNG_MISSING"
	for stream_name in doc.rng:
		if not (doc.rng[stream_name] is int or doc.rng[stream_name] is float or (doc.rng[stream_name] is String and str(doc.rng[stream_name]).is_valid_int())):
			return "SAVE_RNG_INVALID"
	for key in ["stats", "flags", "dayReport", "utility", "waitEstimates"]:
		if doc.has(key) and not doc[key] is Dictionary:
			return "SAVE_FIELD_INVALID:%s" % key
	for key in ["reports", "notifications", "eventHistory"]:
		if doc.has(key) and not doc[key] is Array:
			return "SAVE_FIELD_INVALID:%s" % key
	for record in doc.get("reports", []):
		if not record is Dictionary:
			return "SAVE_REPORTS_INVALID"
	for record in doc.get("notifications", []):
		if not record is Dictionary:
			return "SAVE_NOTIFICATIONS_INVALID"
	for event_instance in doc.get("eventHistory", []):
		if not event_instance is Dictionary:
			return "SAVE_EVENT_HISTORY_INVALID"
		for key in ["id", "startTimeMs", "endTimeMs"]:
			if not _is_save_number(event_instance.get(key, null)):
				return "SAVE_EVENT_HISTORY_INVALID"
		if int(event_instance.id) <= 0 or not event_instance.get("targets", {}) is Dictionary or not event_instance.get("appliedEffectIds", []) is Array:
			return "SAVE_EVENT_HISTORY_INVALID"
	if doc.has("stats"):
		for key in ["waitSamples", "dayWaits", "tripSamples", "transportEvents", "censoredWaits", "rideLoadSegments"]:
			if doc.stats.has(key) and not doc.stats[key] is Array:
				return "SAVE_STATS_INVALID"
		for sample in doc.stats.get("waitSamples", []):
			if not _is_save_number_array(sample, 5):
				return "SAVE_STATS_INVALID:waitSamples"
		if not _is_save_number_array(doc.stats.get("dayWaits", [])):
			return "SAVE_STATS_INVALID:dayWaits"
		for sample in doc.stats.get("censoredWaits", []):
			if not sample is Array or sample.size() != 6 or not _is_save_number_array(sample.slice(0, 5)) or not sample[5] is String:
				return "SAVE_STATS_INVALID:censoredWaits"
		for sample in doc.stats.get("transportEvents", []):
			if not _is_save_number_array(sample, 6):
				return "SAVE_STATS_INVALID:transportEvents"
		for sample in doc.stats.get("rideLoadSegments", []):
			if not _is_save_number_array(sample, 5):
				return "SAVE_STATS_INVALID:rideLoadSegments"
		for trip in doc.stats.get("tripSamples", []):
			if not trip is Dictionary:
				return "SAVE_STATS_INVALID:tripSamples"
			for field in ["id", "personId", "startMs", "endMs", "fromFloor", "toFloor", "status", "shafts"]:
				if not trip.has(field):
					return "SAVE_STATS_INVALID:tripSamples"
			if not trip.shafts is Array or not _is_save_number_array(trip.shafts):
				return "SAVE_STATS_INVALID:tripSamples"
	return ""


## Breaks the simulation <-> system reference cycles so a replaced world is freed.
func dispose() -> void:
	for system in [building, transport, agents, economy, event_system, hotel_system]:
		if system != null:
			system.sim = null
	building = null
	transport = null
	agents = null
	economy = null
	event_system = null
	hotel_system = null


func _index_by_id(list: Array) -> Dictionary:
	var result := {}
	for item in list:
		result[int(item.id)] = item
	return result


func validate_invariants() -> String:
	var ledger_total := 0
	for entry in ledger:
		ledger_total += int(entry.amountYen)
	if cash != initial_cash + ledger_total:
		return "INVARIANT_CASH_LEDGER"
	for facility in facilities.values():
		if not definitions.has(str(facility.definitionId)):
			return "INVARIANT_UNKNOWN_DEFINITION"
		if int(facility.get("contractId", 0)) != 0 and not contracts.has(int(facility.contractId)):
			return "INVARIANT_CONTRACT_REF"
	var placed := {}
	for shaft in shafts.values():
		var bottom := int(shaft.get("bottom", 0))
		var top := int(shaft.get("top", 0))
		if not building.floor_in_limits(bottom) or not building.floor_in_limits(top) or bottom > top:
			return "INVARIANT_SHAFT_SPAN"
		if building._normalize_stops(shaft.get("stops", []), bottom, top).is_empty():
			return "INVARIANT_SHAFT_STOPS"
		var extension_remaining := int(shaft.get("extensionRemainingMs", 0))
		if extension_remaining < 0:
			return "INVARIANT_SHAFT_EXTENSION_TIME"
		if extension_remaining > 0:
			var pending_bottom := int(shaft.get("pendingBottom", bottom))
			var pending_top := int(shaft.get("pendingTop", top))
			if not building.floor_in_limits(pending_bottom) or not building.floor_in_limits(pending_top) or str(shaft.get("lifecycle", "")) != "Operating" or pending_bottom > bottom or pending_top < top or (pending_bottom == bottom and pending_top == top):
				return "INVARIANT_SHAFT_EXTENSION_SPAN"
			if building._normalize_stops(shaft.get("extensionStops", []), pending_bottom, pending_top).is_empty():
				return "INVARIANT_SHAFT_EXTENSION_STOPS"
			for index_value in range(floor_index(pending_bottom), floor_index(pending_top) + 1):
				var floor_number := floor_from_index(index_value)
				if floor_number == 0:
					continue
				if bottom <= floor_number and floor_number <= top:
					continue
				for cell in [int(shaft.x), int(shaft.x) + 1]:
					if not has_floor(floor_number, cell):
						return "INVARIANT_SHAFT_EXTENSION_SUPPORT"
		elif shaft.has("pendingBottom") or shaft.has("pendingTop") or shaft.has("extensionStops"):
			return "INVARIANT_SHAFT_EXTENSION_ORPHAN"
		if shaft.passengers.size() > int(shaft.capacity):
			return "INVARIANT_CAPACITY"
		for person_id in shaft.passengers:
			if placed.has(int(person_id)) or not persons.has(int(person_id)):
				return "INVARIANT_PERSON_PLACEMENT"
			placed[int(person_id)] = true
	for key in queues:
		var key_parts := str(key).split(":")
		if key_parts.size() != 3 or not key_parts[0].is_valid_int() or not key_parts[1].is_valid_int() or not key_parts[2].is_valid_int():
			return "INVARIANT_QUEUE_KEY"
		var shaft_id := int(key_parts[0])
		var queue_floor := int(key_parts[1])
		var direction := int(key_parts[2])
		if not shafts.has(shaft_id) or not [-1, 1].has(direction):
			return "INVARIANT_QUEUE_KEY"
		var queue_shaft: Dictionary = shafts[shaft_id]
		if queue_floor < int(queue_shaft.bottom) or queue_floor > int(queue_shaft.top) or not queue_shaft.stops.has(queue_floor):
			return "INVARIANT_QUEUE_FLOOR"
		if not queues[key] is Array or queues[key].is_empty():
			return "INVARIANT_QUEUE_EMPTY"
		for person_id in queues[key]:
			var queued_id := int(person_id)
			if placed.has(queued_id) or not persons.has(queued_id):
				return "INVARIANT_PERSON_PLACEMENT"
			var queued_person: Dictionary = persons[queued_id]
			if str(queued_person.get("state", "")) != "Waiting" or str(queued_person.get("queueKey", "")) != str(key):
				return "INVARIANT_QUEUE_PERSON_REF"
			var leg_index := int(queued_person.get("legIndex", -1))
			var legs: Array = queued_person.get("legs", [])
			if leg_index < 0 or leg_index >= legs.size() or not legs[leg_index] is Dictionary:
				return "INVARIANT_QUEUE_LEG"
			var leg: Dictionary = legs[leg_index]
			if str(leg.get("type", "")) != "ev" or int(leg.get("ref", 0)) != shaft_id or signi(floor_index(int(leg.get("to", queue_floor))) - floor_index(queue_floor)) != direction:
				return "INVARIANT_QUEUE_LEG"
			if int(queued_person.get("queueEnterMs", -1)) < 0 or int(queued_person.queueEnterMs) > time_ms:
				return "INVARIANT_QUEUE_TIME"
			placed[queued_id] = true
	for person in persons.values():
		var is_waiting := str(person.get("state", "")) == "Waiting"
		var queue_key_value := str(person.get("queueKey", ""))
		if is_waiting != (not queue_key_value.is_empty()) or (is_waiting and not placed.has(int(person.id))):
			return "INVARIANT_QUEUE_PERSON_REF"
		for ref in ["homeId", "workId"]:
			var ref_id := int(person.get(ref, 0))
			if ref_id != 0 and not facilities.has(ref_id):
				return "INVARIANT_PERSON_FACILITY_REF"
	return hotel_system.validate()


func state_hash() -> String:
	var state := to_dict()
	state.erase("notifications")
	return JSON.stringify(_canonical(state), "", true).sha256_text()


func save_hash() -> String:
	return JSON.stringify(_canonical(to_dict()), "", true).sha256_text()


static func _canonical(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key in value:
			out[str(key)] = _canonical(value[key])
		return out
	if value is Array:
		var list: Array = []
		for item in value:
			list.append(_canonical(item))
		return list
	if value is float and value == floor(value) and absf(value) < 9.0e15:
		return int(value)
	return value


## JSON numbers come back as floats; restore integral values to int so that
## Array.has()/== comparisons against ints keep working after load.
static func _normalize(value: Variant) -> Variant:
	if value is Dictionary:
		for key in value.keys():
			value[key] = _normalize(value[key])
		return value
	if value is Array:
		for i in value.size():
			value[i] = _normalize(value[i])
		return value
	if value is float and value == floor(value) and absf(value) < 9.0e15:
		return int(value)
	return value



func touch_facilities() -> void:
	facility_epoch += 1


func touch_events() -> void:
	event_epoch += 1
