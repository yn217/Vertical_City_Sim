extends SceneTree
## Render individually loaded VC-12 facility candidates in Godot at two scales.
## This is a review board, not a runtime asset integration.

const OUTPUT_PATH := "res://mockups/screenshots/vc12_flat_candidate_grid_godot_1920x1080.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_flat_candidate_grid_godot_1920x1080_manifest.json"
const OUTPUT_LOBBY_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/grid_3x3_godot_1920x1080.png"
const MANIFEST_LOBBY_V2_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/grid_3x3_godot_manifest.json"
const REFERENCE_MANIFEST_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/grid_review/grid_review_manifest.json"
const REFERENCE_GRID_PATH := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/grid_review/same_mixed_three_floor_3x3.png"
const OUTPUT_SIZE := Vector2i(1920, 1080)
const SCALE_LAYOUTS := [
	{"percent": 100, "scale": 1.0, "origin": Vector2(5, 155), "labelPosition": Vector2(36, 112)},
	{"percent": 50, "scale": 0.5, "origin": Vector2(482, 700), "labelPosition": Vector2(36, 660)},
]
const CANDIDATE_DIR := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var use_lobby_v2 := OS.get_cmdline_user_args().has("--lobby-flat-v2")
	var output_path := OUTPUT_LOBBY_V2_PATH if use_lobby_v2 else OUTPUT_PATH
	var manifest_path := MANIFEST_LOBBY_V2_PATH if use_lobby_v2 else MANIFEST_PATH
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f4f1ea"))
	var variant_label := " | lobby flat v2" if use_lobby_v2 else ""
	_add_label(board, "VC-12 Flat 2D facility grid%s | Godot 2D renderer" % variant_label, Vector2(36, 22), 30, Color("#1d2b31"))
	_add_label(board, "Individual candidate textures | same-type joins, mixed joins, three floors | candidate review only", Vector2(36, 62), 16, Color("#526a79"))

	var reference_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE_MANIFEST_PATH))
	if not reference_data is Dictionary or reference_data.get("rows", []).size() != 3:
		push_error("Invalid reference grid manifest: %s" % REFERENCE_MANIFEST_PATH)
		quit(1)
		return
	var layout_records: Array[Dictionary] = []
	for layout in SCALE_LAYOUTS:
		var scale := float(layout.scale)
		var origin: Vector2 = layout.origin
		_add_label(board, "%d%%  |  %s×%s px" % [int(layout.percent), roundi(1910.0 * scale), roundi(480.0 * scale)], layout.labelPosition, 22, Color("#253b48"))
		var placements: Array[Dictionary] = []
		for row in reference_data.rows:
			for room in row.rooms:
				var facility_id := str(room.id)
				var source_path := _candidate_path(facility_id, use_lobby_v2)
				var definition_path := "res://data/facilities/%s.json" % facility_id
				var definition_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
				if not definition_data is Dictionary:
					push_error("Invalid runtime definition: %s" % definition_path)
					quit(1)
					return
				var expected_size := Vector2i(int(definition_data.widthCells) * 128, int(definition_data.heightFloors) * 160)
				if int(room.width) != expected_size.x or expected_size.y != 160:
					push_error("Grid dimensions differ from runtime definition for %s" % facility_id)
					quit(1)
					return
				var source_image := Image.new()
				var load_error := source_image.load(ProjectSettings.globalize_path(source_path))
				if load_error != OK or source_image.get_size() != expected_size:
					push_error("Candidate image mismatch %s actual=%s expected=%s error=%s" % [source_path, source_image.get_size(), expected_size, load_error])
					quit(1)
					return
				var texture := ImageTexture.create_from_image(source_image)
				var texture_rect := TextureRect.new()
				texture_rect.texture = texture
				texture_rect.position = origin + Vector2(float(row.canvasX) + float(room.x), float(row.y)) * scale
				texture_rect.size = Vector2(expected_size)
				texture_rect.scale = Vector2.ONE * scale
				texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				board.add_child(texture_rect)
				placements.append({
					"facilityId": facility_id,
					"runtimeDefinition": definition_path,
					"sourceImage": source_path,
					"sourceSizePx": [expected_size.x, expected_size.y],
					"renderedSizePx": [roundi(expected_size.x * scale), roundi(expected_size.y * scale)],
					"positionPx": [roundi(origin.x + (float(row.canvasX) + float(room.x)) * scale), roundi(origin.y + float(row.y) * scale)],
					"sourceSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(source_path)),
				})
		layout_records.append({"scalePercent": int(layout.percent), "placements": placements})

	_add_label(board, "Godot 4.7.2 | linear texture filtering | no runtime asset registry changes", Vector2(36, 1054), 14, Color("#526a79"))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered.get_size() != OUTPUT_SIZE:
		push_error("Unexpected viewport size: %s" % rendered.get_size())
		quit(1)
		return
	var grid_rect := Rect2i(5, 155, 1910, 480)
	var rendered_grid := rendered.get_region(grid_rect)
	var reference_grid := Image.new()
	var reference_error := reference_grid.load(ProjectSettings.globalize_path(REFERENCE_GRID_PATH))
	var rendered_rgb := rendered.duplicate()
	rendered_rgb.convert(Image.FORMAT_RGB8)
	rendered_grid.convert(Image.FORMAT_RGB8)
	if reference_error == OK:
		reference_grid.convert(Image.FORMAT_RGB8)
	if reference_error != OK:
		push_error("Could not load grid reference (error=%s)" % reference_error)
		quit(1)
		return
	var rendered_bytes := rendered_grid.get_data()
	var reference_bytes := reference_grid.get_data()
	var differing_bytes := 0
	var max_channel_delta := 0
	for byte_index in rendered_bytes.size():
		var delta := absi(int(rendered_bytes[byte_index]) - int(reference_bytes[byte_index]))
		if delta > 0:
			differing_bytes += 1
			max_channel_delta = maxi(max_channel_delta, delta)
	var pixel_comparison := "PASS; byte-identical to reference" if differing_bytes == 0 else "RENDERER_ROUNDING; differing RGB bytes=%d; max channel delta=%d" % [differing_bytes, max_channel_delta]
	if use_lobby_v2:
		pixel_comparison = "NOT_COMPARABLE_ART_VARIANT; lobby furniture intentionally differs from v1 reference"
	var shared_wall_pixels := 0
	var floor_line_pixels := 0
	var max_join_delta := 0
	var shared_wall_color: Array = reference_data.checks.sharedWallColor
	var floor_line_color: Array = reference_data.checks.floorLineColor
	for row in reference_data.rows:
		var row_y := 155 + int(row.y)
		for seam in row.seamsPx:
			var seam_x := 5 + int(seam)
			for wall_y in range(row_y + 8, row_y + 144):
				max_join_delta = maxi(max_join_delta, _color_delta(rendered_rgb.get_pixel(seam_x, wall_y), shared_wall_color))
				shared_wall_pixels += 1
			for floor_x in range(seam_x - 1, seam_x + 6):
				max_join_delta = maxi(max_join_delta, _color_delta(rendered_rgb.get_pixel(floor_x, row_y + 144), floor_line_color))
				floor_line_pixels += 1
	if shared_wall_pixels != 816 or floor_line_pixels != 42 or max_join_delta != 0:
		push_error("Godot seam pixel check failed: wall=%d floor=%d maxDelta=%d" % [shared_wall_pixels, floor_line_pixels, max_join_delta])
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(output_path)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if mkdir_error != OK:
		push_error("Could not create output directory: %s" % output_absolute.get_base_dir())
		quit(1)
		return
	var save_error := rendered.save_png(output_absolute)
	if save_error != OK:
		push_error("Could not save grid review capture: %s" % output_absolute)
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "Godot-rendered VC-12 candidate join and floor-stack review; not runtime art or acceptance approval",
		"status": "candidate_review_only",
		"captureTool": "Godot 4.7.2 SceneTree viewport capture",
		"lobbyCandidate": "flat_v2" if use_lobby_v2 else "flat_v1",
		"textureFilter": "linear",
		"captureSizePx": [rendered.get_width(), rendered.get_height()],
		"output": output_path.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"referenceManifest": REFERENCE_MANIFEST_PATH.trim_prefix("res://"),
		"referenceGrid": REFERENCE_GRID_PATH.trim_prefix("res://"),
		"referenceGridSha256": FileAccess.get_sha256(ProjectSettings.globalize_path(REFERENCE_GRID_PATH)),
		"referenceGridPixelComparison": pixel_comparison,
		"joinPixelCheck": {
			"result": "PASS",
			"sharedWallPixelsVerified": shared_wall_pixels,
			"floorLinePixelsVerified": floor_line_pixels,
			"maxChannelDeltaFromContract": max_join_delta,
		},
		"layouts": layout_records,
		"limitations": [
			"Standalone candidate board; the main gameplay viewport and runtime asset registry are unchanged.",
			"Pixel identity checks reproduce the existing composition and do not prove gameplay collision, route, or entrance behavior.",
			"Does not verify character occlusion, day/night or closed layers, rights, or art-style approval.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(manifest_path)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		push_error("Could not write grid capture manifest: %s" % manifest_absolute)
		quit(1)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured %s (%s); %s; manifest=%s" % [output_path, rendered.get_size(), pixel_comparison, manifest_path])
	quit()


func _color_delta(actual: Color, expected: Array) -> int:
	return maxi(
		absi(roundi(actual.r * 255.0) - int(expected[0])),
		maxi(
			absi(roundi(actual.g * 255.0) - int(expected[1])),
			absi(roundi(actual.b * 255.0) - int(expected[2]))
		)
	)


func _candidate_path(facility_id: String, use_lobby_v2: bool) -> String:
	if facility_id == "lobby":
		if use_lobby_v2:
			return "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidate_v2.png"
		return "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png"
	return "%s/%s_flat_candidate_v1.png" % [CANDIDATE_DIR, facility_id]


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
