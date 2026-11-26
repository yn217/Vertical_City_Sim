extends SceneTree
## Windowed screenshot helper (not --headless): Godot --path . -s res://tools/ui/ui_snapshot.gd -- out_dir [WxH]
## Saves title.png (title screen) and game.png (first frame after New Game with default settings).

func _initialize() -> void:
	_run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://ui_snapshot"
	var size := Vector2i(1280, 720)
	if args.size() > 1:
		var parts := args[1].split("x")
		size = Vector2i(int(parts[0]), int(parts[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(size)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(12)
	root.get_texture().get_image().save_png(out_dir + "/title.png")
	main._clear_title()
	main._build_ui()
	root.get_node("Game").new_game({})
	if main.has_method("_after_new_game"):
		main._after_new_game(true)
	await frames(20)
	root.get_texture().get_image().save_png(out_dir + "/game.png")
	if args.size() > 2 and args[2] == "flow":
		await capture_flow(main, out_dir)
	elif args.size() > 2 and args[2] == "screens":
		await capture_screens(main, out_dir)
	print("saved ", ProjectSettings.globalize_path(out_dir))
	quit(0)


## Optional guided-flow captures: "-- out_dir WxH flow" also saves guide_try.png, after_t01.png, after_t03.png.
func capture_flow(main: Node, out_dir: String) -> void:
	var game: Node = root.get_node("Game")
	main._on_guide_try("T01")
	main._follow_cursor_floor(main._world_view.size * Vector2(0.5, 0.45))
	await frames(6)
	root.get_texture().get_image().save_png(out_dir + "/guide_try.png")
	game.submit_command("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	main._set_tool("select")
	main._refresh()
	await frames(6)
	root.get_texture().get_image().save_png(out_dir + "/after_t01.png")
	game.submit_command("PlaceFacility", {"definitionId": "office", "x": 30, "floor": 2})
	game.submit_command("BuildStairs", {"x": 26, "lowerFloor": 1})
	for i in 3000:
		game.sim.step_second()
	main._refresh()
	await frames(6)
	root.get_texture().get_image().save_png(out_dir + "/after_t03.png")


## "-- out_dir WxH screens": builds a small tower, runs three in-game days plus a morning rush headlessly
## and saves report.png (daily report popped by the day close), ev.png and dashboard.png with real data.
func capture_screens(main: Node, out_dir: String) -> void:
	var game: Node = root.get_node("Game")
	game.skip_tutorial()
	main._refresh_guide()
	for f in range(2, 7):
		game.submit_command("BuildFloor", {"floor": f, "xStart": 24, "xEnd": 39})
	game.submit_command("BuildElevator", {"x": 36, "minFloor": 1, "maxFloor": 6, "stops": [1, 2, 3, 4, 5, 6]})
	for placement in [["office", 2], ["office", 3], ["cafe", 4], ["office", 5], ["apartment", 6]]:
		game.submit_command("PlaceFacility", {"definitionId": placement[0], "x": 24, "floor": placement[1]})
	game.submit_command("PlaceFacility", {"definitionId": "power", "x": 30, "floor": 2})
	main._refresh()
	var sim = game.sim
	var target_ms: int = 3 * sim.DAY_MS + 8 * 3_600_000 + 30 * 60_000
	while sim.time_ms < target_ms:
		sim.step_second()
	main._fit_initial_site()
	main._refresh()
	await frames(4)
	main._refresh()
	await frames(6)
	root.get_texture().get_image().save_png(out_dir + "/report.png")
	main._daily_report.hide()
	main._show_ev_panel()
	main._refresh()
	await frames(10)
	root.get_texture().get_image().save_png(out_dir + "/ev.png")
	main._ev_panel.hide()
	main._open_dashboard(0)
	main._refresh()
	await frames(4)
	main._refresh()
	await frames(6)
	root.get_texture().get_image().save_png(out_dir + "/dashboard.png")
