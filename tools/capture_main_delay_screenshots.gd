extends SceneTree
## Capture the same paused simulation with and without retained game-time backlog.

const SCENE_PATH := "res://scenes/main.tscn"
const NORMAL_OUTPUT := "res://mockups/screenshots/02_main_normal_1280x720.png"
const DELAY_OUTPUT := "res://mockups/screenshots/02_main_overload_1280x720.png"
const EXPECTED_SIZE := Vector2i(1280, 720)

var main_ui
var game


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	game = root.get_node_or_null("Game")
	if game == null:
		push_error("Game autoload is unavailable")
		quit(1)
		return
	var start_error: String = game.new_game({"seed": 314159})
	if not start_error.is_empty() or game.sim == null:
		push_error("Could not start capture scenario: %s" % start_error)
		quit(1)
		return

	# Create the backlog through the real game clock's frame-overrun path.
	game.submit_command("SetSpeed", {"speed": 8})
	game._process(1.3)
	if not game.slowed or not is_equal_approx(float(game.accumulator), 24.0):
		push_error("Expected a retained 24-second backlog after the 600-step frame")
		quit(1)
		return
	game.submit_command("Pause", {"paused": true})

	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Could not load main scene: %s" % SCENE_PATH)
		quit(1)
		return
	main_ui = packed.instantiate()
	root.add_child(main_ui)
	await process_frame
	await process_frame

	# Capture a matched baseline, then restore the real backlog without advancing the world.
	game.accumulator = 0.0
	game.slowed = false
	main_ui._refresh()
	if not await _save_viewport(NORMAL_OUTPUT):
		quit(1)
		return

	game.accumulator = 24.0
	game.slowed = true
	main_ui._refresh()
	if not await _save_viewport(DELAY_OUTPUT):
		quit(1)
		return

	print("Captured matched normal and delayed main-screen states at %s" % EXPECTED_SIZE)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _save_viewport(resource_path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != EXPECTED_SIZE:
		push_error("Unexpected rendered size: %s" % image.get_size())
		return false
	var absolute_output := ProjectSettings.globalize_path(resource_path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
	if directory_error != OK:
		push_error("Could not create screenshot directory: %s" % absolute_output.get_base_dir())
		return false
	var save_error := image.save_png(absolute_output)
	if save_error != OK:
		push_error("Could not save screenshot: %s" % absolute_output)
		return false
	print("Captured %s" % resource_path)
	return true
