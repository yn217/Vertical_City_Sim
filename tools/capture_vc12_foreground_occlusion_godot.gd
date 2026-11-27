extends SceneTree
## Render candidate bg -> character -> fg layers with Godot's 2D renderer.
## This is an isolated review board, not a runtime asset integration.

const OUTPUT_PATH := "res://mockups/screenshots/vc12_foreground_occlusion_godot_1920x1080.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_foreground_occlusion_godot_1920x1080_manifest.json"
const SOURCE_DIR := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review"
const OUTPUT_SIZE := Vector2i(1920, 1080)
const FACILITY_IDS := ["lobby", "office", "apartment", "convenience", "cafe"]
const LEFT_X := 36.0
const RIGHT_X := 900.0
const TOP_Y := 104.0
const ROW_STEP := 184.0
const LABELS := {
	"lobby": "Lobby / sofa",
	"office": "Office / desk",
	"apartment": "Apartment / sofa",
	"convenience": "Convenience / checkout counter",
	"cafe": "Cafe / counter",
}


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f4f1ea"))
	_add_label(board, "VC-12 foreground occlusion candidates | Godot 2D renderer", Vector2(36, 20), 28, Color("#1d2b31"))
	_add_label(board, "Left: current data (all furniture bg) + walker in front  |  Right: proposed bg -> walker -> fg split", Vector2(36, 58), 15, Color("#526a79"))

	var records: Array[Dictionary] = []
	for index in FACILITY_IDS.size():
		var facility_id: String = FACILITY_IDS[index]
		var row_y := TOP_Y + float(index) * ROW_STEP
		var full_bg_path := "%s/%s_full_background_furniture.png" % [SOURCE_DIR, facility_id]
		var bg_path := "%s/%s_background_for_character.png" % [SOURCE_DIR, facility_id]
		var person_path := "%s/%s_character_layer.png" % [SOURCE_DIR, facility_id]
		var fg_path := "%s/%s_foreground_candidate.png" % [SOURCE_DIR, facility_id]
		var definition_path := "res://data/facilities/%s.json" % facility_id
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
		if not parsed is Dictionary:
			push_error("Could not parse runtime facility definition: %s" % definition_path)
			quit(1)
			return
		var expected_size := Vector2i(int(parsed.get("widthCells", 0)) * 128, int(parsed.get("heightFloors", 0)) * 160)
		var full_bg := _load_layer(full_bg_path, expected_size)
		var bg := _load_layer(bg_path, expected_size)
		var person := _load_layer(person_path, expected_size)
		var foreground := _load_layer(fg_path, expected_size)
		if full_bg == null or bg == null or person == null or foreground == null:
			quit(1)
			return

		_add_label(board, "%s / current bg furniture + front walker" % LABELS[facility_id], Vector2(LEFT_X, row_y - 22.0), 14, Color("#526a79"))
		_add_label(board, "%s / candidate bg + walker + fg" % LABELS[facility_id], Vector2(RIGHT_X, row_y - 22.0), 14, Color("#526a79"))
		_add_layer(board, full_bg, Vector2(LEFT_X, row_y))
		_add_layer(board, person, Vector2(LEFT_X, row_y))
		_add_layer(board, bg, Vector2(RIGHT_X, row_y))
		_add_layer(board, person, Vector2(RIGHT_X, row_y))
		_add_layer(board, foreground, Vector2(RIGHT_X, row_y))
		records.append({
			"facilityId": facility_id,
			"runtimeDefinition": definition_path,
			"sourceSizePx": [expected_size.x, expected_size.y],
			"beforeOriginPx": [roundi(LEFT_X), roundi(row_y)],
			"afterOriginPx": [roundi(RIGHT_X), roundi(row_y)],
			"baselineLayerOrder": ["full_background_including_all_furniture", "character_in_front_walking_lane"],
			"candidateLayerOrder": ["background_for_character", "character_layer", "foreground_candidate"],
			"sources": [
				{"path": full_bg_path, "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(full_bg_path))},
				{"path": bg_path, "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(bg_path))},
				{"path": person_path, "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(person_path))},
				{"path": fg_path, "sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(fg_path))},
			],
		})

	_add_label(board, "Godot 4.7.2 | linear filtering | isolated candidate layers; runtime registry unchanged", Vector2(36, 1060), 13, Color("#526a79"))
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
		push_error("Could not save review capture: %s" % output_absolute)
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "Godot-rendered VC-12 foreground layer ordering review; candidate only",
		"status": "candidate_review_only",
		"captureTool": "Godot 4.7.2 SceneTree viewport capture",
		"textureFilter": "linear",
		"captureSizePx": [rendered.get_width(), rendered.get_height()],
		"output": OUTPUT_PATH.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"rows": records,
		"limitations": [
			"Standalone review board, not the main gameplay viewport or runtime asset registry.",
			"The left baseline follows current furnitureZones bg assignments; only the right panel hypothesizes fg furniture.",
			"Foreground split lines and furniture assignments remain unapproved candidates.",
			"Character layer is a static walking-frame fixture, not a simulated agent or seated pose.",
			"Does not verify pathfinding, collisions, daylight transitions, character or source-model rights.",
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
	print("Captured %s; rows=%d; manifest=%s" % [OUTPUT_PATH, records.size(), MANIFEST_PATH])
	quit()


func _load_layer(path: String, expected_size: Vector2i) -> ImageTexture:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	if error != OK or image.get_size() != expected_size:
		push_error("Layer mismatch %s actual=%s expected=%s error=%s" % [path, image.get_size(), expected_size, error])
		return null
	return ImageTexture.create_from_image(image)


func _add_layer(parent: Control, texture: Texture2D, position: Vector2) -> void:
	var view := TextureRect.new()
	view.texture = texture
	view.position = position
	view.size = texture.get_size()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(view)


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
