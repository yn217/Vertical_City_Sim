extends SceneTree
## Assemble matched main-game viewport crops for three VC-12 scale reviews.

const OUTPUT_PATH := "res://mockups/screenshots/vc12_scale_mapping_comparison_1920x580.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_scale_mapping_comparison_1920x580_manifest.json"
const OUTPUT_SIZE := Vector2i(1920, 580)
const CROP_RECT := Rect2i(234, 55, 826, 620)
const PANEL_X := [20.0, 660.0, 1300.0]
const PANEL_LABELS := [
	{"title": "Fit current floor slot", "subtitle": "64 px floor step / x 0.1875 / y 0.325"},
	{"title": "Preserve image ratio", "subtitle": "64 px floor step / x = y = 0.1875"},
	{"title": "Match asset floor scale", "subtitle": "30 px floor step / x = y = 0.1875"},
]
const INPUTS := [
	"res://mockups/screenshots/vc12_main_view_candidate_art_1280x720.png",
	"res://mockups/screenshots/vc12_main_view_candidate_art_preserve_aspect_1280x720.png",
	"res://mockups/screenshots/vc12_main_view_candidate_art_match_floor_scale_1280x720.png",
]


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f4f1ea"))
	_add_label(board, "VC-12 candidate art: actual main-game viewport scale comparison", Vector2(20.0, 10.0), 26, Color("#1d2b31"))
	var sources: Array[Dictionary] = []
	for index in INPUTS.size():
		var input_path: String = INPUTS[index]
		var absolute_path := ProjectSettings.globalize_path(input_path)
		var source := Image.new()
		var load_error := source.load(absolute_path)
		if load_error != OK or source.get_size() != Vector2i(1280, 720):
			_fail("Could not load matched source image: %s size=%s error=%s" % [input_path, source.get_size(), load_error])
			return
		var crop := Image.create(CROP_RECT.size.x, CROP_RECT.size.y, false, Image.FORMAT_RGBA8)
		crop.blit_rect(source, CROP_RECT, Vector2i.ZERO)
		crop.resize(600, 450, Image.INTERPOLATE_LANCZOS)
		var texture := ImageTexture.create_from_image(crop)
		var panel_x: float = PANEL_X[index]
		var title: String = str(PANEL_LABELS[index].title)
		var subtitle: String = str(PANEL_LABELS[index].subtitle)
		_add_label(board, title, Vector2(panel_x, 48.0), 18, Color("#253b48"))
		_add_label(board, subtitle, Vector2(panel_x, 74.0), 13, Color("#526a79"))
		var preview := TextureRect.new()
		preview.position = Vector2(panel_x, 104.0)
		preview.size = Vector2(600.0, 450.0)
		preview.texture = texture
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		board.add_child(preview)
		sources.append({
			"sourceScreenshot": input_path,
			"sourceSha256": FileAccess.get_sha256(absolute_path),
			"sourceSizePx": [1280, 720],
			"viewportCropPx": [CROP_RECT.position.x, CROP_RECT.position.y, CROP_RECT.size.x, CROP_RECT.size.y],
			"comparisonImagePx": [600, 450],
		})
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != OUTPUT_SIZE:
		_fail("Unexpected comparison board size: %s" % image.get_size())
		return
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_PATH)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
	if mkdir_error != OK:
		_fail("Could not create screenshot directory: %s" % absolute_output.get_base_dir())
		return
	var save_error := image.save_png(absolute_output)
	if save_error != OK:
		_fail("Could not save comparison board: %s" % save_error)
		return
	var manifest := {
		"schemaVersion": 1,
		"status": "candidate_scale_review_only",
		"captureSizePx": [OUTPUT_SIZE.x, OUTPUT_SIZE.y],
		"captureTool": "tools/capture_vc12_scale_mode_comparison.gd",
		"output": OUTPUT_PATH,
		"outputSha256": FileAccess.get_sha256(absolute_output),
		"sources": sources,
		"limitations": [
			"Each panel is a crop of the same 1280x720 Godot main-game viewport fixture.",
			"Candidate art is not approved and remains outside the runtime asset registry.",
			"The 30 px floor step is derived from 24 display px / 128 source px * 160 source px per floor; it is preview-only in this capture.",
			"This board does not establish art approval, rights, gameplay acceptance, or final UI floor spacing.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write comparison manifest: %s" % MANIFEST_PATH)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured three matched actual-viewport scale modes: %s" % OUTPUT_PATH)
	quit()


func _add_rect(parent: Control, rect: Rect2, color: Color) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color
	parent.add_child(panel)


func _add_label(parent: Control, text: String, position: Vector2, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = position
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
