extends SceneTree
## Capture the actual startup/title UI through Godot's viewport renderer.
## This does not synthesize or edit the captured game image.

const SCENE_PATH := "res://scenes/main.tscn"
const OUTPUT_PATH := "res://mockups/screenshots/01_title_runtime_1280x720.png"
const EXPECTED_SIZE := Vector2i(1280, 720)


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Could not load main scene: %s" % SCENE_PATH)
		quit(1)
		return
	root.add_child(packed.instantiate())
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != EXPECTED_SIZE:
		push_error("Unexpected rendered size: %s" % image.get_size())
		quit(1)
		return
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_PATH)
	var directory := absolute_output.get_base_dir()
	var directory_error := DirAccess.make_dir_recursive_absolute(directory)
	if directory_error != OK:
		push_error("Could not create screenshot directory: %s" % directory)
		quit(1)
		return
	var save_error := image.save_png(absolute_output)
	if save_error != OK:
		push_error("Could not save screenshot: %s" % absolute_output)
		quit(1)
		return
	print("Captured %s (%s)" % [OUTPUT_PATH, image.get_size()])
	quit()
