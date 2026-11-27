extends SceneTree
## Quality-check scene (品質確認用): one representative 6-storey tower plus B1, built to be judged as a whole
## game screen (architecture + interiors + people + elevator + background + lighting + UI together) rather than
## asset by asset. SANDBOX world, simulated to Day 3 noon. Writes res://data/demo/qa_tower_save.json only.
## Usage: Godot --headless --path . --script tools/generate_qa_tower.gd
## Capture: Godot --path . --script tools/capture_qa_scene.gd -- <out_dir>
const QA_PATH := "res://data/demo/qa_tower_save.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.new_game({"sandbox": true})
	game.skip_tutorial()
	var sim = game.sim
	var fails := {}
	for x in range(22, 45):
		game.submit_command("BuildFloor", {"floor": 1, "xStart": x, "xEnd": x})
	for f in range(2, 7):
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 22, "xEnd": 44}), "floor %d" % f, fails)
	_ok(game.submit_command("BuildFloor", {"floor": -1, "xStart": 22, "xEnd": 44}), "B1", fails)
	var stops: Array = [-1, 1, 2, 3, 4, 5, 6]
	_ok(game.submit_command("BuildElevator", {"x": 42, "minFloor": -1, "maxFloor": 6, "stops": stops}), "ev", fails)
	for f in [-1, 2, 4]:  # a stair spans two storeys
		_ok(game.submit_command("BuildStairs", {"x": 44, "lowerFloor": f}), "stairs %d" % f, fails)
	# One floor per kind of life: plant rooms, lobby + shops, food, offices (two grades), homes, hotel.
	var layout := {
		-1: [["power", 22], ["power", 26], ["water", 30], ["water", 33], ["security", 36], ["cleaning", 39]],
		1: [["lobby", 22], ["cafe", 26], ["convenience", 31], ["retail", 36]],
		2: [["restaurant", 22], ["ramen", 30], ["bakery", 35]],
		3: [["office", 22], ["office", 28], ["office_b", 34]],
		4: [["office_a", 22], ["office", 30], ["restroom", 36], ["cleaning", 38]],
		5: [["apartment", 22], ["apartment", 27], ["apartment", 32], ["restroom", 37]],
		6: [["hotel_lobby", 22], ["hotel_room", 30], ["hotel_twin", 33], ["hotel_room", 37]],
	}
	for f in layout:
		for room in layout[f]:
			_ok(game.submit_command("PlaceFacility", {"definitionId": room[0], "x": room[1], "floor": f}), "%s@%dF" % [room[0], f], fails)
	print("built facilities=", sim.facilities.size(), " fails=", fails.keys())
	for day in 2:
		var target: int = sim.day_number() * sim.DAY_MS + 7 * 3_600_000
		while sim.time_ms < target:
			sim.step_second()
	var noon: int = (sim.day_number() - 1) * sim.DAY_MS + 12 * 3_600_000
	while sim.time_ms < noon:
		sim.step_second()
	var out_path: String = ProjectSettings.globalize_path(QA_PATH)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(sim.to_dict(), "", true, true))
	file.close()
	print("wrote: ", out_path, " day=", sim.day_number(), " facilities=", sim.facilities.size(), " pop=", sim.population())
	quit(0)


func _ok(result: Dictionary, label: String, fails: Dictionary) -> void:
	if not result.get("success", false):
		fails[label + ":" + str(result.get("reasonCode", "?"))] = true
