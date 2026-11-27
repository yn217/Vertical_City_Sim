extends SceneTree
## Capture the production UI with a deterministic 2F floor drag preview.

const SCENE_PATH := "res://scenes/main.tscn"
const CAPTURE_SIZE := Vector2i(1280, 720)

var main_ui
var game


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	game = root.get_node_or_null("Game")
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
	if not _verify_drag_commits():
		return
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit(0)


func _verify_drag_commits() -> bool:
	main_ui._dragging_floor = false
	main_ui._drag_start_cell = -1
	main_ui._preview_cell = -1
	main_ui._preview_result.clear()
	var forward_cash := int(game.sim.cash)
	var forward_revision := int(game.sim.revision)
	_send_drag(30, 33)
	var forward_cells_ok := true
	for cell in range(30, 34):
		forward_cells_ok = forward_cells_ok and game.sim.has_floor(2, cell)
	forward_cells_ok = forward_cells_ok and not game.sim.has_floor(2, 34)
	if not forward_cells_ok or forward_cash - int(game.sim.cash) != 400_000 or int(game.sim.revision) != forward_revision + 1:
		_fail("Forward UI drag did not commit exactly four cells: cells=%s spent=%d revisionDelta=%d" % [str(forward_cells_ok), forward_cash - int(game.sim.cash), int(game.sim.revision) - forward_revision])
		return false
	var reverse_cash := int(game.sim.cash)
	var reverse_revision := int(game.sim.revision)
	_send_drag(39, 36)
	var reverse_cells_ok := true
	for cell in range(36, 40):
		reverse_cells_ok = reverse_cells_ok and game.sim.has_floor(2, cell)
	reverse_cells_ok = reverse_cells_ok and not game.sim.has_floor(2, 35) and not game.sim.has_floor(2, 40)
	if not reverse_cells_ok or reverse_cash - int(game.sim.cash) != 400_000 or int(game.sim.revision) != reverse_revision + 1:
		_fail("Reverse UI drag did not commit exactly four cells: cells=%s spent=%d revisionDelta=%d" % [str(reverse_cells_ok), reverse_cash - int(game.sim.cash), int(game.sim.revision) - reverse_revision])
		return false
	print("PASS UI-FLOOR-DRAG-COMMIT forward=[30,34) reverse=[36,40) cost=400000 each")
	return true


func _send_drag(first_cell: int, last_cell: int) -> void:
	var start_position := _mouse_position_for_cell(first_cell)
	var end_position := _mouse_position_for_cell(last_cell)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start_position
	main_ui._on_world_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = end_position
	motion.relative = end_position - start_position
	main_ui._on_world_input(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = end_position
	main_ui._on_world_input(release)


func _mouse_position_for_cell(cell: int) -> Vector2:
	var center_x: float = main_ui._world_view.size.x / 2.0
	var world_point := Vector2(center_x + float(cell - 32) * 24.0 + 12.0, main_ui._world_view.size.y / 2.0)
	return world_point * main_ui._camera_zoom + main_ui._camera_offset


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
