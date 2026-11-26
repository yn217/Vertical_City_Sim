extends SceneTree
## Headless UI acceptance for UI-01, UI-03 and SCN-01, driving the real main scene and the Game autoload.
## Run: Godot --headless --path . -s res://tests/ui_acceptance.gd
## UI-02 (1280x720 / 1920x1080 legibility), PLAY-01 and ART-01 need human review and are not covered.

var passed: Array = []
var failed: Array = []
var main: Node
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func check(id: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed.append(id)
		print("PASS %s %s" % [id, detail])
	else:
		failed.append("%s %s" % [id, detail])
		print("FAIL %s %s" % [id, detail])


func frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	await _enter_game()
	await test_ui_01()
	await test_ui_03()
	await test_scn_01()
	print("")
	print("PASSED %d / FAILED %d" % [passed.size(), failed.size()])
	for entry in failed:
		print("  FAIL ", entry)
	main.queue_free()
	await frames(2)
	quit(0 if failed.is_empty() else 1)


func _enter_game() -> void:
	main._clear_title()
	main._build_ui()
	var error: String = game.new_game({})
	assert(error.is_empty(), error)
	await frames(5)


func _world_point(screen: Vector2) -> Vector2:
	return (screen - main._camera_offset) / main._camera_zoom


func _mouse_button(button: MouseButton, pressed: bool, position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = position
	event.global_position = position
	return event


func _key(keycode: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	return event


## UI-01: wheel zoom keeps the world point under the cursor fixed; a click on a UI panel does not act on the world.
func test_ui_01() -> void:
	var view: Control = main._world_view
	var cursor: Vector2 = view.size * Vector2(0.3, 0.6)
	var before := _world_point(cursor)
	var zoom_before: float = main._camera_zoom
	main._on_world_input(_mouse_button(MOUSE_BUTTON_WHEEL_UP, true, cursor))
	var zoom_in: float = main._camera_zoom
	var after_in := _world_point(cursor)
	main._on_world_input(_mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true, cursor))
	main._on_world_input(_mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true, cursor))
	var after_out := _world_point(cursor)
	var anchored: bool = after_in.distance_to(before) < 0.01 and after_out.distance_to(before) < 0.01 and zoom_in > zoom_before

	# Click a UI control (the status label area) through the real viewport input path.
	var sim = game.sim
	var hash_before: String = sim.state_hash()
	var target: Control = main._status_label
	var ui_point: Vector2 = target.get_global_rect().get_center()
	var outside_world: bool = not view.get_global_rect().has_point(ui_point)
	main._set_tool("floor")
	root.push_input(_mouse_button(MOUSE_BUTTON_LEFT, true, ui_point))
	root.push_input(_mouse_button(MOUSE_BUTTON_LEFT, false, ui_point))
	await frames(2)
	main._set_tool("select")
	var untouched: bool = sim.state_hash() == hash_before and not main._dragging_floor
	check("UI-01", anchored and outside_world and untouched, "zoom %.2f->%.2f anchorDrift=%.4f uiClickOutsideWorld=%s worldUnchanged=%s" % [zoom_before, zoom_in, after_out.distance_to(before), outside_world, untouched])


## UI-03: Space + left drag pans the camera and does not change the time speed (Space alone still toggles pause).
func test_ui_03() -> void:
	var view: Control = main._world_view
	game.set_speed(2)
	var time_before: int = game.sim.time_ms
	main._camera_zoom = 1.0
	main._camera_offset = view.size / 2.0
	var start: Vector2 = view.size / 2.0
	var offset_before: Vector2 = main._camera_offset
	main._unhandled_key_input(_key(KEY_SPACE, true))
	main._on_world_input(_mouse_button(MOUSE_BUTTON_LEFT, true, start))
	var motion := InputEventMouseMotion.new()
	motion.position = start + Vector2(30, 12)
	motion.relative = Vector2(30, 12)
	main._on_world_input(motion)
	main._on_world_input(_mouse_button(MOUSE_BUTTON_LEFT, false, start + Vector2(30, 12)))
	main._unhandled_key_input(_key(KEY_SPACE, false))
	var panned: Vector2 = main._camera_offset - offset_before
	var speed_kept: bool = game.speed == 2 and game.sim.time_ms == time_before
	# Control: a bare Space tap is the pause shortcut, so the drag above must be what suppressed it.
	main._unhandled_key_input(_key(KEY_SPACE, true))
	main._unhandled_key_input(_key(KEY_SPACE, false))
	var tap_paused: bool = game.speed == 0
	game.set_speed(0)
	check("UI-03", panned.distance_to(Vector2(30, 12)) < 0.01 and speed_kept and tap_paused, "pan=%s speedKept=%s bareSpacePauses=%s" % [str(panned), speed_kept, tap_paused])


func _complete_construction() -> void:
	var sim = game.sim
	for i in 200_000:
		var busy := false
		for facility in sim.facilities.values():
			if str(facility.state) == "Constructing":
				busy = true
		for shaft in sim.shafts.values():
			if str(shaft.lifecycle) == "Constructing":
				busy = true
		for stair in sim.stairs.values():
			if str(stair.get("lifecycle", "Operating")) == "Constructing":
				busy = true
		if not busy:
			return
		sim.step_second()


func _tutorial_run(build: Callable) -> Array:
	var error: String = game.new_game({})
	assert(error.is_empty(), error)
	game.start_tutorial()
	build.call(game.sim)
	_complete_construction()
	main._update_tutorial_world_steps(game.tutorial_progress())
	return game.tutorial_progress().get("completed", [])


## SCN-01: tutorial steps T01-T03 advance for alternative solutions, not one forced button sequence:
## floor built in two drags on the opposite side, office placed before any connection, stairs or EV.
func test_scn_01() -> void:
	var via_stairs := _tutorial_run(func(sim) -> void:
		game.submit_command("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
		game.submit_command("PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2})
		game.submit_command("BuildStairs", {"x": 26, "lowerFloor": 1}))
	var via_ev := _tutorial_run(func(sim) -> void:
		game.submit_command("BuildFloor", {"floor": 2, "xStart": 32, "xEnd": 39})
		game.submit_command("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 31})
		game.submit_command("PlaceFacility", {"definitionId": "office", "x": 24, "floor": 2})
		game.submit_command("BuildElevator", {"x": 36, "minFloor": 1, "maxFloor": 2, "stops": [1, 2]}))
	var unconnected := _tutorial_run(func(sim) -> void:
		game.submit_command("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
		game.submit_command("PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2}))
	var all_three := func(done: Array) -> bool: return done.has("T01") and done.has("T02") and done.has("T03")
	var ok_unconnected: bool = unconnected.has("T01") and unconnected.has("T02") and not unconnected.has("T03")
	check("SCN-01", all_three.call(via_stairs) and all_three.call(via_ev) and ok_unconnected, "stairs=%s ev=%s unconnected=%s" % [str(via_stairs), str(via_ev), str(unconnected)])
