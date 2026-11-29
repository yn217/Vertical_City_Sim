extends SceneTree
## Quality-check scene (品質確認用): one representative 6-storey tower plus B1, built to be judged as a whole
## game screen (architecture + interiors + people + elevator + background + lighting + UI together) rather than
## asset by asset. SANDBOX world, simulated to Day 3 noon. Writes res://data/demo/qa_tower_save.json only.
## Usage: Godot --headless --path . --script tools/generate_qa_tower.gd [-- tall]   (tall = 28F + B2 tower)
## Capture: Godot --path . --script tools/capture_qa_scene.gd -- <out_dir>
const QA_PATH := "res://data/demo/qa_tower_save.json"
const QA_TALL_PATH := "res://data/demo/qa_tall_tower_save.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tall := "tall" in OS.get_cmdline_user_args()
	var game: Node = root.get_node("Game")
	game.new_game({"sandbox": true})
	game.skip_tutorial()
	var sim = game.sim
	var fails := {}
	var top := 28 if tall else 6
	var bottom := -2 if tall else -1
	for x in range(22, 45):
		game.submit_command("BuildFloor", {"floor": 1, "xStart": x, "xEnd": x})
	for f in range(2, top + 1):
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 22, "xEnd": 44}), "floor %d" % f, fails)
	for f in range(-1, bottom - 1, -1):
		_ok(game.submit_command("BuildFloor", {"floor": f, "xStart": 22, "xEnd": 44}), "B%d" % -f, fails)
	# A general elevator serves at most 25 stops: the tall tower uses a low-zone car (B2-20F) and a high-zone
	# car (1F + 17F-28F) in a full-height shaft.
	var low: Array = []
	for f in range(bottom, (20 if tall else top) + 1):
		if f != 0:
			low.append(f)
	_ok(game.submit_command("BuildElevator", {"x": 42, "minFloor": bottom, "maxFloor": 20 if tall else top, "stops": low}), "ev", fails)
	if tall:
		var high: Array = [1]
		for f in range(17, top + 1):
			high.append(f)
		_ok(game.submit_command("BuildElevator", {"x": 40, "minFloor": 1, "maxFloor": top, "stops": high}), "ev2", fails)
	var f_stair := bottom
	while f_stair < top:
		_ok(game.submit_command("BuildStairs", {"x": 44, "lowerFloor": f_stair}), "stairs %d" % f_stair, fails)
		f_stair += 2 if f_stair != -1 else 3
		if f_stair == 0:
			f_stair = 1
	# Spec floor order (QA only; normal play never fixes floor uses):
	# 6F hotel / 5F homes / 4F offices / 3F food / 2F retail / 1F lobby + public / B1 plant rooms.
	var plant := [["power", 22], ["power", 26], ["water", 30], ["water", 33], ["security", 36]]
	var lobby := [["lobby", 22], ["restroom", 26], ["cafe", 28], ["convenience", 33], ["restroom", 37]]
	var retail := [["retail", 22], ["apparel", 28], ["florist", 34], ["restroom", 37]]
	var food := [["restaurant", 22], ["ramen", 30], ["bakery", 35]]
	var offices := [["office_a", 22], ["office", 30], ["cleaning", 36]]
	var offices2 := [["office", 22], ["office", 28], ["office_b", 34]]
	var homes := [["apartment", 22], ["apartment", 27], ["apartment", 32], ["restroom", 37]]
	var hotel := [["hotel_room", 22], ["hotel_twin", 25], ["hotel_room", 29], ["hotel_twin", 32], ["hotel_room", 36]]
	var layout := {}
	if tall:
		layout[-2] = plant
		layout[-1] = [["water", 22], ["power", 25], ["cleaning", 29], ["security", 32]]
		layout[1] = lobby
		for f in range(2, 5):
			layout[f] = retail if f != 3 else [["convenience", 22], ["bookstore", 27], ["sweets_shop", 34]]
		for f in range(5, 8):
			layout[f] = food if f != 6 else [["izakaya", 22], ["cafe", 30], ["bakery", 35]]
		for f in range(8, 18):
			layout[f] = offices if f % 2 == 0 else offices2
		for f in range(18, 24):
			layout[f] = homes
		layout[24] = [["hotel_lobby", 22], ["hotel_suite", 30]]
		for f in range(25, 29):
			layout[f] = hotel
	else:
		layout = {-1: plant, 1: lobby, 2: retail, 3: food, 4: offices, 5: homes,
			6: [["hotel_lobby", 22], ["hotel_room", 30], ["hotel_twin", 33], ["hotel_room", 37]]}
	for f in layout:
		for room in layout[f]:
			_ok(game.submit_command("PlaceFacility", {"definitionId": room[0], "x": room[1], "floor": f}), "%s@%dF" % [room[0], f], fails)
	# Rooftop deck above the top storey: roof garden + solar (roof-only facilities, 2026-11-28).
	var roof := top + 1
	_ok(game.submit_command("BuildFloor", {"floor": roof, "xStart": 22, "xEnd": 44}), "roof floor", fails)
	if not game.submit_command("BuildStairs", {"x": 44, "lowerFloor": top}).get("success", false):
		_ok(game.submit_command("BuildStairs", {"x": 42, "lowerFloor": top}), "roof stairs", fails)
	_ok(game.submit_command("PlaceFacility", {"definitionId": "roof_garden", "x": 22, "floor": roof}), "roof_garden", fails)
	_ok(game.submit_command("PlaceFacility", {"definitionId": "solar", "x": 34, "floor": roof}), "solar", fails)
	print("built facilities=", sim.facilities.size(), " fails=", fails.keys())
	for day in 2:
		var target: int = sim.day_number() * sim.DAY_MS + 7 * 3_600_000
		while sim.time_ms < target:
			sim.step_second()
	var noon: int = (sim.day_number() - 1) * sim.DAY_MS + 12 * 3_600_000
	while sim.time_ms < noon:
		sim.step_second()
	var out_path: String = ProjectSettings.globalize_path(QA_TALL_PATH if tall else QA_PATH)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(sim.to_dict(), "", true, true))
	file.close()
	print("wrote: ", out_path, " day=", sim.day_number(), " facilities=", sim.facilities.size(), " pop=", sim.population())
	quit(0)


func _ok(result: Dictionary, label: String, fails: Dictionary) -> void:
	if not result.get("success", false):
		fails[label + ":" + str(result.get("reasonCode", "?"))] = true
