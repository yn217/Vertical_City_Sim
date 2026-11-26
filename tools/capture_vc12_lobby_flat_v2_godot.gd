extends SceneTree
## Compare current method A, flat candidate v1, and flat candidate v2 through Godot's 2D renderer.
## Review fixture only; no runtime asset registry is changed.

const OUTPUT_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidates_v1_v2_godot_1920x720.png"
const MANIFEST_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/godot_capture_manifest.json"
const OUTPUT_SIZE := Vector2i(1920, 720)
const EXPECTED_SOURCE_SIZE := Vector2i(512, 160)
const DISPLAY_SCALE := 1.75
const ROW_HEIGHT := 280.0
const FIRST_ROW_Y := 112.0
const SECOND_ROW_Y := 430.0
const SOURCES := [
	{
		"id": "current_method_a",
		"label": "Current method A",
		"path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_method_a.png",
		"position": Vector2(36.0, FIRST_ROW_Y),
	},
	{
		"id": "flat_candidate_v1",
		"label": "Flat candidate v1",
		"path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png",
		"position": Vector2(988.0, FIRST_ROW_Y),
	},
	{
		"id": "flat_candidate_v2",
		"label": "Flat candidate v2",
		"path": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidate_v2.png",
		"position": Vector2(512.0, SECOND_ROW_Y),
	},
]


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f4f1ea"))
	_add_label(board, "VC-12 lobby furniture candidates | Godot 2D renderer", Vector2(36.0, 20.0), 28, Color("#1d2b31"))
	_add_label(board, "Same 175% scale and existing lobby shell | review candidates only", Vector2(36.0, 60.0), 15, Color("#526a79"))

	var source_records: Array[Dictionary] = []
	for source in SOURCES:
		var path: String = source.path
		var image := Image.new()
		var image_error := image.load(ProjectSettings.globalize_path(path))
		if image_error != OK or image.get_size() != EXPECTED_SOURCE_SIZE:
			push_error("Lobby preview mismatch: %s actual=%s expected=%s error=%s" % [path, image.get_size(), EXPECTED_SOURCE_SIZE, image_error])
			quit(1)
			return
		var texture := ImageTexture.create_from_image(image)
		var label_pos := Vector2(source.position.x, source.position.y - 25.0)
		_add_label(board, source.label, label_pos, 16, Color("#253b48"))
		var view := TextureRect.new()
		view.texture = texture
		view.position = source.position
		view.size = Vector2(EXPECTED_SOURCE_SIZE)
		view.scale = Vector2.ONE * DISPLAY_SCALE
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		board.add_child(view)
		source_records.append({
			"id": source.id,
			"label": source.label,
			"path": path,
			"sourceSizePx": [image.get_width(), image.get_height()],
			"displaySizePx": [roundi(EXPECTED_SOURCE_SIZE.x * DISPLAY_SCALE), roundi(EXPECTED_SOURCE_SIZE.y * DISPLAY_SCALE)],
			"positionPx": [roundi(source.position.x), roundi(source.position.y)],
			"sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(path)),
		})

	_add_label(board, "Godot 4.7.2 | linear texture filtering | candidate images remain outside runtime registry", Vector2(36.0, 694.0), 13, Color("#526a79"))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered.get_size() != OUTPUT_SIZE:
		push_error("Unexpected render size: %s" % rendered.get_size())
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_PATH)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if mkdir_error != OK:
		push_error("Could not create output directory: %s" % output_absolute.get_base_dir())
		quit(1)
		return
	var save_error := rendered.save_png(output_absolute)
	if save_error != OK:
		push_error("Could not save Godot capture: %s" % output_absolute)
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "Godot-rendered lobby candidate scale/layout review; no runtime registration",
		"status": "candidate_review_only",
		"captureTool": "Godot 4.7.2 SceneTree viewport capture",
		"captureSizePx": [rendered.get_width(), rendered.get_height()],
		"textureFilter": "linear",
		"displayScale": DISPLAY_SCALE,
		"output": OUTPUT_PATH.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sources": source_records,
		"limitations": [
			"Standalone review board, not the main gameplay viewport.",
			"Does not prove owner approval, semantic foreground masks, gameplay zoom/LOD, runtime asset loading, or rights clearance.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		push_error("Could not write capture manifest: %s" % manifest_absolute)
		quit(1)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured %s; sources=%d; manifest=%s" % [OUTPUT_PATH, source_records.size(), MANIFEST_PATH])
	quit()


func _add_color_rect(parent: Control, rect: Rect2, color: Color) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color
	parent.add_child(panel)


func _add_label(parent: Control, value: String, position: Vector2, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = value
	label.position = position
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
