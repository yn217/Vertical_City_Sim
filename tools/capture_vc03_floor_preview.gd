extends SceneTree
## Capture the production UI with a deterministic 2F floor drag preview.

const SCENE_PATH := "res://scenes/main.tscn"
const CAPTURE_SIZE := Vector2i(1280, 720)

var main_ui


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var game = root.get_node_or_null("Game")
	var packed := load(SCENE_PATH) as PackedScene
	if game == null or packed == null:
		_fail("Game autoload or main scene is unavailable")
		return
	main_ui = packed.instantiate()
	root.add_child(main_ui)
	await process_frame
	await process_frame
	if game.sim != null:
		_fail("Expected title screen before starting the capture game")
		return
	main_ui._start_new_game()
	main_ui._new_game_seed.text = "314159"
	main_ui._launch_new_game()
	await process_frame
	await process_frame
	if game.sim == null or main_ui._world_view == null:
		_fail("Could not start game through the title flow")
		return
	game.set_speed(0)
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	main_ui._floor_selector.value = 2
	main_ui._active_tool = "floor"
	main_ui._dragging_floor = true
	main_ui._drag_start_cell = 30
	main_ui._preview_cell = 33
	main_ui._refresh_preview()
	if not bool(main_ui._preview_result.get("ok", false)):
		_fail("The deterministic floor-preview fixture was rejected: %s" % str(main_ui._preview_result.get("reason", "unknown")))
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != CAPTURE_SIZE:
		_fail("Unexpected capture size: %s" % str(image.get_size()))
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Pass an absolute output PNG path after --")
		return
	var output_path := args[0]
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if image.save_png(output_path) != OK:
		_fail("Could not save floor-preview capture: %s" % output_path)
		return
	print("CAPTURE_OK size=%s floor=2 xStart=30 xEnd=34 cells=4 cost=%s output=%s" % [str(image.get_size()), str(main_ui._preview_result.get("cost", 0)), output_path])
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
