extends SceneTree
## Render all four sit/rest candidate frames over the same office fixture.

const CANDIDATE_ROOT := "res://mockups/art_candidates/vc12_method_a_v1"
const OFFICE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"
const DEFAULT_CANDIDATE := "character_sit_loop_candidate_v1"
const OUTPUT_SIZE := Vector2i(1920, 1080)
const ROOM_SIZE := Vector2i(768, 160)
const DISPLAY_SCALE := 1.3
const DISPLAY_X := 64.0
const FIRST_Y := 100.0
const ROW_STEP := 236.0
const ACTIVITY_CENTER_X := 198.0
const FOOTLINE_Y := 144.0
const SPRITE_FOOT_ANCHOR_Y := 88.0


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var candidate_name := DEFAULT_CANDIDATE
	var user_args := OS.get_cmdline_user_args()
	if not user_args.is_empty():
		candidate_name = user_args[0]
	var candidate_dir := "%s/%s" % [CANDIDATE_ROOT, candidate_name]
	var output_path := "%s/sit_loop_office_godot_1920x1080.png" % candidate_dir
	var manifest_path := "%s/sit_loop_office_godot_manifest.json" % candidate_dir
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f2efe8"))
	_add_label(board, "VC-12 four-frame sit/rest candidate | Godot 2D renderer", Vector2(36, 16), 27)
	_add_label(board, "Same office candidate, activity point, floorline and 4 fps poses in every row.", Vector2(36, 50), 15)

	var office := _load_texture(OFFICE_PATH, ROOM_SIZE)
	if office == null:
		quit(1)
		return
	var records: Array[Dictionary] = []
	for index in range(4):
		var sprite_path := "%s/sit_right_%02d.png" % [candidate_dir, index]
		var sprite := _load_texture(sprite_path, Vector2i(96, 96))
		if sprite == null:
			quit(1)
			return
		var row_y := FIRST_Y + float(index) * ROW_STEP
		_add_label(board, "Sit/rest frame %d / 4" % (index + 1), Vector2(DISPLAY_X, row_y - 21.0), 14)
		_add_texture(board, office, Vector2(DISPLAY_X, row_y), Vector2(ROOM_SIZE) * DISPLAY_SCALE)
		var origin := Vector2(
			DISPLAY_X + (ACTIVITY_CENTER_X - 48.0) * DISPLAY_SCALE,
			row_y + (FOOTLINE_Y - SPRITE_FOOT_ANCHOR_Y) * DISPLAY_SCALE
		)
		_add_texture(board, sprite, origin, Vector2(96, 96) * DISPLAY_SCALE)
		records.append({
			"frame": index,
			"sprite": sprite_path,
			"spriteSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(sprite_path)),
			"displayScale": DISPLAY_SCALE,
			"activityCenterXPx": ACTIVITY_CENTER_X,
			"facilityFootlineYPx": FOOTLINE_Y,
			"spriteFootAnchorY": SPRITE_FOOT_ANCHOR_Y,
			"layerOrder": ["office_candidate_background_furniture", "seated_character_candidate"],
		})

	_add_label(board, "Review fixture only | no runtime registration | chair mask, identity-loop acceptance and rights remain open", Vector2(36, 1060), 12)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered.get_size() != OUTPUT_SIZE:
		push_error("Unexpected capture size: %s" % rendered.get_size())
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(output_path)
	DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if rendered.save_png(output_absolute) != OK:
		push_error("Could not save sit loop capture")
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "Godot-rendered office context review of the 4-frame sit/rest candidate",
		"status": "candidate_review_only",
		"captureSizePx": [OUTPUT_SIZE.x, OUTPUT_SIZE.y],
		"candidate": candidate_name,
		"output": output_path.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"renderer": "Godot 4.7.2 2D renderer",
		"officeCandidate": OFFICE_PATH,
		"officeCandidateSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(OFFICE_PATH)),
		"rows": records,
		"limitations": [
			"Office art is a generated candidate, not runtime facility art.",
			"The character sprites are independently generated; identity, costume and animation-loop continuity remain unaccepted.",
			"No chair foreground mask or simulated Using-state is shown.",
			"Character and LoRA distribution rights remain unresolved.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(manifest_path)
	var file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if file == null:
		push_error("Could not write sit loop manifest")
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	file.close()
	print("Captured %s; rows=%d; manifest=%s" % [output_path, records.size(), manifest_path])
	quit()


func _load_texture(path: String, expected_size: Vector2i) -> ImageTexture:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	if error != OK or image.get_size() != expected_size:
		push_error("Texture mismatch %s actual=%s expected=%s error=%s" % [path, image.get_size(), expected_size, error])
		return null
	return ImageTexture.create_from_image(image)


func _add_texture(parent: Control, texture: Texture2D, position: Vector2, size: Vector2) -> void:
	var view := TextureRect.new()
	view.texture = texture
	view.position = position
	view.size = size
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(view)


func _add_color_rect(parent: Control, rect: Rect2, color: Color) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color
	parent.add_child(panel)


func _add_label(parent: Control, value: String, position: Vector2, font_size: int) -> void:
	var label := Label.new()
	label.text = value
	label.position = position
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#26363b"))
	parent.add_child(label)
