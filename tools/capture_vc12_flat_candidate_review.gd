extends SceneTree
## Render VC-12 facility candidates with Godot's actual 2D texture filtering.
## This is an isolated review board; candidate art is not registered at runtime.

const OUTPUT_PATH := "res://mockups/screenshots/vc12_flat_candidates_godot_1920x1080.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_flat_candidates_godot_1920x1080_manifest.json"
const EXPECTED_SIZE := Vector2i(1920, 1080)
const CANDIDATE_DIR := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates"
const FACILITY_IDS := ["lobby", "office", "apartment", "convenience", "cafe"]
const LABELS := {
	"lobby": "Lobby",
	"office": "Office",
	"apartment": "Apartment",
	"convenience": "Convenience",
	"cafe": "Cafe",
}
const SCALE_COLUMNS := [
	{"label": "100%", "scale": 1.0, "x": 36.0},
	{"label": "50%", "scale": 0.5, "x": 900.0},
	{"label": "25%", "scale": 0.25, "x": 1435.0},
]


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = EXPECTED_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(EXPECTED_SIZE)), Color("#f4f1ea"))
	_add_label(board, "VC-12 Flat 2D facility candidates | Godot texture sampling", Vector2(36, 22), 30, Color("#1d2b31"))
	_add_label(board, "Candidate review only — isolated preview, not runtime assets or style approval", Vector2(36, 62), 16, Color("#526a79"))

	var source_records: Array[Dictionary] = []
	for column in SCALE_COLUMNS:
		var scale := float(column.scale)
		var column_x := float(column.x)
		_add_label(board, "%s  (%s px per source pixel)" % [column.label, _scale_description(scale)], Vector2(column_x, 102), 22, Color("#253b48"))
		for row_index in FACILITY_IDS.size():
			var facility_id: String = FACILITY_IDS[row_index]
			var source_path := "%s/%s_flat_candidate_v1.png" % [CANDIDATE_DIR, facility_id]
			if facility_id == "lobby":
				source_path = "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"
			var definition_path := "res://data/facilities/%s.json" % facility_id
			var definition_data := FileAccess.get_file_as_string(definition_path)
			var parsed: Variant = JSON.parse_string(definition_data)
			if not parsed is Dictionary:
				push_error("Could not parse runtime facility definition: %s" % definition_path)
				quit(1)
				return
			var expected_source_size := Vector2i(int(parsed.get("widthCells", 0)) * 128, int(parsed.get("heightFloors", 0)) * 160)
			var image := Image.new()
			var image_error := image.load(ProjectSettings.globalize_path(source_path))
			if image_error != OK or image.get_size() != expected_source_size:
				push_error("Candidate source mismatch: %s actual=%s expected=%s error=%s" % [source_path, image.get_size(), expected_source_size, image_error])
				quit(1)
				return
			var texture := ImageTexture.create_from_image(image)
			var display_size := Vector2(expected_source_size) * scale
			var row_y := 142.0 + float(row_index) * 184.0
			_add_label(board, "%s  %d×%d → %d×%d px" % [LABELS[facility_id], expected_source_size.x, expected_source_size.y, roundi(display_size.x), roundi(display_size.y)], Vector2(column_x, row_y), 14, Color("#526a79"))
			var preview := TextureRect.new()
			preview.texture = texture
			preview.position = Vector2(column_x, row_y + 22.0)
			preview.size = Vector2(expected_source_size)
			preview.scale = Vector2.ONE * scale
			preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			board.add_child(preview)
			source_records.append({
				"facilityId": facility_id,
				"scalePercent": roundi(scale * 100.0),
				"runtimeDefinition": definition_path,
				"sourceImage": source_path,
				"sourceSizePx": [expected_source_size.x, expected_source_size.y],
				"renderedSizePx": [roundi(display_size.x), roundi(display_size.y)],
				"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
			})

	_add_label(board, "Godot 4.7.2 | 2D linear filtering | previews loaded from mockups/; no changes to runtime asset registry", Vector2(36, 1064), 12, Color("#526a79"))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != EXPECTED_SIZE:
		push_error("Unexpected rendered size: %s" % image.get_size())
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_PATH)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if mkdir_error != OK:
		push_error("Could not create output directory: %s" % output_absolute.get_base_dir())
		quit(1)
		return
	var save_error := image.save_png(output_absolute)
	if save_error != OK:
		push_error("Could not save preview capture: %s" % output_absolute)
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "VC-12 Godot-rendered flat facility candidate scale review; isolated from runtime assets",
		"status": "candidate_review_only",
		"captureTool": "Godot 4.7.2 SceneTree viewport capture",
		"textureFilter": "linear",
		"captureSizePx": [image.get_width(), image.get_height()],
		"output": OUTPUT_PATH.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"sourceRecords": source_records,
		"scales": [100, 50, 25],
		"limitations": [
			"Standalone candidate review board, not the main gameplay viewport or a runtime asset integration.",
			"Does not verify character occlusion, gameplay zoom behavior, day/night layers, or rights acceptance.",
			"Godot texture sampling is used; candidate art style and distribution remain unaccepted.",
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
	print("Captured %s (%s); manifest=%s" % [OUTPUT_PATH, image.get_size(), MANIFEST_PATH])
	quit()


func _scale_description(scale: float) -> String:
	return "%.2f" % scale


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
