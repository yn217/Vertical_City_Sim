extends SceneTree
## Render the walk baseline and two review-only seated pose candidates in Godot.

const OUTPUT_PATH := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_candidate_v2/sit_pose_office_godot_1920x1080.png"
const MANIFEST_PATH := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_candidate_v2/sit_pose_office_godot_manifest.json"
const OFFICE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png"
const WALK_PATH := "res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_00.png"
const SIT_V1_PATH := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_candidate_v1/koharu_sit_right_00.png"
const SIT_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_candidate_v2/koharu_sit_right_00.png"
const OUTPUT_SIZE := Vector2i(1920, 1080)
const ROOM_SIZE := Vector2i(768, 160)
const DISPLAY_SCALE := 1.8
const DISPLAY_X := 64.0
const FIRST_Y := 110.0
const ROW_STEP := 320.0
const ACTIVITY_CENTER_X := 198.0
const FOOTLINE_Y := 144.0
const SPRITE_FOOT_ANCHOR_Y := 88.0


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f2efe8"))
	_add_label(board, "VC-12 seated sprite candidates | Godot 2D renderer", Vector2(36, 18), 28)
	_add_label(board, "Office furniture is a ChatGPT ImageGen candidate; character frames use the ComfyUI Anima/Koharu workflow.", Vector2(36, 54), 15)

	var office := _load_image_texture(OFFICE_PATH, ROOM_SIZE)
	var walk := _load_image_texture(WALK_PATH, Vector2i(96, 96))
	var sit_v1 := _load_image_texture(SIT_V1_PATH, Vector2i(96, 96))
	var sit_v2 := _load_image_texture(SIT_V2_PATH, Vector2i(96, 96))
	if office == null or walk == null or sit_v1 == null or sit_v2 == null:
		quit(1)
		return

	var rows := [
		{"id": "walk_v7", "label": "Walk v7 baseline", "texture": walk, "path": WALK_PATH},
		{"id": "sit_v1", "label": "Sit v1 / rejected deep squat", "texture": sit_v1, "path": SIT_V1_PATH},
		{"id": "sit_v2", "label": "Sit v2 / upright pose candidate", "texture": sit_v2, "path": SIT_V2_PATH},
	]
	var records: Array[Dictionary] = []
	for index in rows.size():
		var row: Dictionary = rows[index]
		var row_y := FIRST_Y + float(index) * ROW_STEP
		_add_label(board, row["label"], Vector2(DISPLAY_X, row_y - 24.0), 16)
		_add_texture(board, office, Vector2(DISPLAY_X, row_y), Vector2(ROOM_SIZE) * DISPLAY_SCALE)
		var sprite: Texture2D = row["texture"]
		var character_origin := Vector2(
			DISPLAY_X + (ACTIVITY_CENTER_X - 48.0) * DISPLAY_SCALE,
			row_y + (FOOTLINE_Y - SPRITE_FOOT_ANCHOR_Y) * DISPLAY_SCALE
		)
		_add_texture(board, sprite, character_origin, Vector2(96, 96) * DISPLAY_SCALE)
		records.append({
			"id": row["id"],
			"source": row["path"],
			"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(row["path"])),
			"facilityCandidate": OFFICE_PATH,
			"sourceRoomSizePx": [ROOM_SIZE.x, ROOM_SIZE.y],
			"displayScale": DISPLAY_SCALE,
			"characterCenterXPx": ACTIVITY_CENTER_X,
			"footlineWorldPx": FOOTLINE_Y,
			"spriteFootAnchorY": SPRITE_FOOT_ANCHOR_Y,
			"layerOrder": ["office_candidate_background_furniture", "character_candidate"],
		})

	_add_label(board, "Review fixture only | no runtime registry | sit/rest loop, chair mask, and rights remain open", Vector2(36, 1060), 13)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered.get_size() != OUTPUT_SIZE:
		push_error("Unexpected render size: %s" % rendered.get_size())
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_PATH)
	DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if rendered.save_png(output_absolute) != OK:
		push_error("Could not save seated pose capture")
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "Godot-rendered office context review for walk/sit candidates; candidate only",
		"status": "candidate_review_only",
		"captureSizePx": [OUTPUT_SIZE.x, OUTPUT_SIZE.y],
		"output": OUTPUT_PATH.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"renderer": "Godot 4.7.2 2D renderer",
		"rows": records,
		"limitations": [
			"Office artwork is a generated review candidate, not runtime facility art.",
			"Seated v2 is one frame; the specified 4-frame sit/rest loop is not produced.",
			"No dedicated chair foreground mask or facility furniture assignment is accepted.",
			"Koharu Rikka and the exact character LoRA rights remain uncleared for distribution.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if file == null:
		push_error("Could not write seated pose manifest")
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	file.close()
	print("Captured %s; rows=%d; manifest=%s" % [OUTPUT_PATH, records.size(), MANIFEST_PATH])
	quit()


func _load_image_texture(path: String, expected_size: Vector2i) -> ImageTexture:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	if error != OK or image.get_size() != expected_size:
		push_error("Image mismatch %s actual=%s expected=%s error=%s" % [path, image.get_size(), expected_size, error])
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
