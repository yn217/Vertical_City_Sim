extends SceneTree
## Captures the quality-check scene (data/demo/qa_tower_save.json) with fixed cameras so before/after
## comparisons use the same save, time, camera, zoom and UI scale. Real game screen; no post-processing.
## Usage (needs a window, not --headless):
##   Godot --path . --script tools/capture_qa_scene.gd -- <out_dir> [tag]
## Shots per resolution (1280x720, 1920x1080): 6F tower day / offices / food+retail / elevator / dusk / night,
## 28F tower day / night (data/demo/qa_tall_tower_save.json).
const QA_PATH := "res://data/demo/qa_tower_save.json"
const QA_TALL_PATH := "res://data/demo/qa_tall_tower_save.json"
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
		var name := "%s/%s_%dx%d" % [out_dir, tag, resolution.x, resolution.y]
		await _load(QA_PATH)
		main._fit_building()
		await _shot(name + "_6f_day.png")
		await _focus(4.0, 29.0, 2.6)
		await _shot(name + "_6f_offices.png")
		await _focus(2.5, 30.0, 2.6)
		await _shot(name + "_6f_food_retail.png")
		await _focus(1.5, 40.0, 2.4)
		await _shot(name + "_6f_elevator.png")
		await _advance_to(17 * 60 + 30)
		main._fit_building()
		await _shot(name + "_6f_dusk.png")
		await _advance_to(20 * 60)
		main._fit_building()
		await _shot(name + "_6f_night.png")
		await _load(QA_TALL_PATH)
		main._fit_building()
		await _shot(name + "_28f_day.png")
		await _advance_to(20 * 60)
		main._fit_building()
		await _shot(name + "_28f_night.png")
	print("qa scene captured: ", ProjectSettings.globalize_path(out_dir))
	quit(0)


func _advance_to(minute_of_day: int) -> void:
	var sim = game.sim
	var target: int = (sim.day_number() - 1) * sim.DAY_MS + minute_of_day * 60_000
	while sim.time_ms < target:
		sim.step_second()


func _load(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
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
