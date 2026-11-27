extends SceneTree
## Builds the demo tower that the title screen's 続きから loads when no save exists (動作確認用).
## SANDBOX world: 20F + B1-B3 + a low side wing, every facility type including the new shops, office grades
## and hotel, simulated to Day 4 noon. Writes res://data/demo/demo_tower_save.json (never the player's saves).
## Usage: Godot --headless --path . --script tools/generate_demo_tower.gd
const DEMO_PATH := "res://data/demo/demo_tower_save.json"


func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Node = root.get_node("Game")
	game.new_game({"sandbox": true})
	game.skip_tutorial()
	var sim = game.sim
	var top := 20
	var fails := {}
	# Ground floor first (the starter floor covers only part of the lot), with a side-wing podium on the left.
	for x in range(4, 47):
		game.submit_command("BuildFloor", {"floor": 1, "xStart": x, "xEnd": x})
	for f in range(2, top + 1):
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 20, "xEnd": 46}), "floor %d" % f, fails)
	for f in range(2, 4):
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 4, "xEnd": 19}), "wing %d" % f, fails)
	for f in [-1, -2, -3]:
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 4, "xEnd": 46}), "basement %d" % f, fails)
	var stops: Array = [-3, -2, -1]
	for f in range(1, top + 1):
		stops.append(f)
	_ok(game.submit_command("BuildElevator", {"x": 44, "minFloor": -3, "maxFloor": top, "stops": stops}), "ev44", fails)
	_ok(game.submit_command("BuildElevator", {"x": 45, "minFloor": -3, "maxFloor": top, "stops": stops}), "ev45", fails)
	for f in range(-3, top):
		if f == 0:
			continue
		_ok(game.submit_command("BuildStairs", {"x": 46, "lowerFloor": f}), "stairs %d" % f, fails)
	var office := [["office", 20], ["office", 26], ["office", 32], ["restroom", 38], ["cleaning", 40]]
	var shops := [["restaurant", 20], ["cafe", 28], ["retail", 33], ["convenience", 39]]
	var homes := [["apartment", 20], ["apartment", 25], ["apartment", 30], ["apartment", 35], ["restroom", 40]]
	var layout := {
		1: [["retail", 4], ["restaurant", 10], ["lobby", 20], ["convenience", 24], ["retail", 28], ["cafe", 34], ["security", 39], ["restroom", 42]],
		2: [["cafe", 4], ["retail", 9], ["power", 20], ["power", 24], ["power", 28], ["water", 32], ["water", 35], ["water", 38], ["restroom", 41]],
		3: [["restaurant", 4], ["convenience", 12], ["office", 20], ["office", 26], ["office", 32], ["restroom", 38], ["cleaning", 40]],
		9: shops, 16: shops,
		4: [["ramen", 20], ["bakery", 25], ["sweets_shop", 30], ["florist", 35], ["drugstore", 38]],
		5: [["izakaya", 20], ["bookstore", 28], ["apparel", 35], ["restroom", 41]],
		6: [["office_s", 20], ["office_b", 32], ["restroom", 41]],
		7: [["office_a", 20], ["office_a", 28], ["restroom", 41]],
		12: [["hotel_lobby", 20], ["hotel_suite", 28], ["restroom", 41]],
		13: [["hotel_room", 20], ["hotel_room", 23], ["hotel_room", 26], ["hotel_twin", 29], ["hotel_twin", 33], ["hotel_room", 37], ["restroom", 41]],
		-1: [["retail", 4], ["cafe", 10], ["convenience", 15], ["restaurant", 20], ["retail", 28], ["convenience", 34], ["restroom", 38], ["restroom", 41]],
		-2: [["power", 4], ["power", 8], ["water", 12], ["water", 15], ["power", 20], ["power", 24], ["water", 28], ["water", 31], ["security", 34], ["cleaning", 37], ["cleaning", 40]],
		-3: [["power", 4], ["power", 8], ["power", 12], ["water", 16], ["power", 20], ["power", 24], ["water", 28], ["water", 31], ["water", 34], ["cleaning", 37]],
		11: [["power", 20], ["power", 24], ["water", 28], ["water", 31], ["office", 34], ["restroom", 40]],
	}
	for f in range(-3, top + 1):
		if f == 0:
			continue
		var rooms: Array = layout.get(f, homes if f >= 17 else office)
		for room in rooms:
			_ok(game.submit_command("PlaceFacility", {"definitionId": room[0], "x": room[1], "floor": f}), "%s@%dF" % [room[0], f], fails)
	print("built facilities=", sim.facilities.size(), " fails=", fails.keys())
	for day in 3:
		var target: int = sim.day_number() * sim.DAY_MS + 7 * 3_600_000
		while sim.time_ms < target:
			sim.step_second()
		print("day ", sim.day_number(), " pop=", sim.population(), " contracts=", sim.contracts.size())
	var noon: int = (sim.day_number() - 1) * sim.DAY_MS + 12 * 3_600_000
	while sim.time_ms < noon:
		sim.step_second()
	var out_path: String = ProjectSettings.globalize_path(DEMO_PATH)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(sim.to_dict(), "", true, true))
	f.close()
	print("wrote: ", out_path, " day=", sim.day_number(), " facilities=", sim.facilities.size(), " pop=", sim.population(), " inside=", sim.people_in_building())
	quit(0)

func _ok(result: Dictionary, label: String, fails: Dictionary) -> void:
	if not result.get("success", false):
		fails[label + ":" + str(result.get("reasonCode", "?"))] = true
