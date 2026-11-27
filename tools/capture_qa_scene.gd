extends SceneTree
## Captures the quality-check scene (data/demo/qa_tower_save.json) with fixed cameras so before/after
## comparisons use the same save, time, camera, zoom and UI scale. Real game screen; no post-processing.
## Usage (needs a window, not --headless):
##   Godot --path . --script tools/capture_qa_scene.gd -- <out_dir> [tag]
## Shots per resolution (1280x720, 1920x1080): overview, offices (3-4F), food (2F), elevator, night.
const QA_PATH := "res://data/demo/qa_tower_save.json"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1920, 1080)]

var main: Node
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://qa_scene"
	var tag: String = args[1] if args.size() > 1 else "qa"
	DirAccess.make_dir_recursive_absolute(out_dir)
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	for resolution in RESOLUTIONS:
		DisplayServer.window_set_size(resolution)
		await frames(4)
		await _load()
		var name := "%s/%s_%dx%d" % [out_dir, tag, resolution.x, resolution.y]
		main._fit_building()
		await _shot(name + "_overview.png")
		await _focus(3.5, 29.0, 2.6)
		await _shot(name + "_offices.png")
		await _focus(2.0, 30.0, 2.8)
		await _shot(name + "_food.png")
		await _focus(1.5, 40.0, 2.4)
		await _shot(name + "_elevator.png")
		var sim = game.sim
		var night: int = (sim.day_number() - 1) * sim.DAY_MS + 20 * 3_600_000
		while sim.time_ms < night:
			sim.step_second()
		main._fit_building()
		await _shot(name + "_night.png")
	print("qa scene captured: ", ProjectSettings.globalize_path(out_dir))
	quit(0)


func _load() -> void:
	var text := FileAccess.get_file_as_string(QA_PATH)
	var document: Variant = JSON.parse_string(text)
	main._clear_game_ui()
	main._clear_title()
	main._build_ui()
	game.load_document(document)
	await frames(8)
	main._on_world_replaced()
	await frames(4)


func _focus(floor_center: float, cell: float, zoom: float) -> void:
	var view: Control = main._world_view
	main._camera_zoom = zoom
	var base: float = main._floor_base_line(1) - (floor_center - 1.0) * main._world_floor_step()
	var world := Vector2(view.size.x / 2.0 + (cell - 32.0) * 24.0, base - 15.0)
	main._camera_offset = view.size / 2.0 - world * zoom
	view.queue_redraw()
	await frames(2)


func _shot(path: String) -> void:
	main._refresh()
	await frames(6)
	root.get_texture().get_image().save_png(path)
