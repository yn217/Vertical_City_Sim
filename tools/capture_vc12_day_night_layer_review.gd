extends SceneTree
## Render the same five candidate room backgrounds as day and layered night.
## This is a Godot review board, not a runtime asset integration.

const OUTPUT_PATH := "res://mockups/screenshots/vc12_day_night_layers_godot_1920x1080.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_day_night_layers_godot_1920x1080_manifest.json"
const LAYER_MANIFEST_PATH := "res://mockups/art_candidates/vc12_method_a_v1/layered_previews/manifest.json"
const LAYER_ROOT := "res://mockups/art_candidates/vc12_method_a_v1/"
const OUTPUT_SIZE := Vector2i(1920, 1080)
const FACILITY_IDS := ["lobby", "office", "apartment", "convenience", "cafe"]
const FACILITY_LABELS := {
	"lobby": "Lobby",
	"office": "Office",
	"apartment": "Apartment",
	"convenience": "Convenience",
	"cafe": "Cafe",
}
const DAY_X := 36.0
const NIGHT_X := 1000.0
const ROW_START_Y := 130.0
const ROW_PITCH_Y := 180.0
const NIGHT_SHADER_CODE := """
shader_type canvas_item;
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec3 tint = vec3(24.0 / 255.0, 43.0 / 255.0, 76.0 / 255.0);
	vec3 night_color = mix(base.rgb, tint, 0.40) * 0.90;
	COLOR = vec4(night_color, base.a) * COLOR;
}
"""


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = OUTPUT_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Control.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(board)
	_add_color_rect(board, Rect2(Vector2.ZERO, Vector2(OUTPUT_SIZE)), Color("#f4f1ea"))
	_add_label(board, "VC-12 Day / Night candidate layers | Godot 2D renderer", Vector2(36, 20), 30, Color("#1d2b31"))
	_add_label(board, "Same base texture and positions; cool tint then transparent window-light mask", Vector2(36, 58), 16, Color("#526a79"))
	_add_label(board, "DAY | bg", Vector2(DAY_X, 98), 22, Color("#253b48"))
	_add_label(board, "NIGHT | bg + tint + night mask", Vector2(NIGHT_X, 98), 22, Color("#253b48"))

	var layer_manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYER_MANIFEST_PATH))
	if not layer_manifest is Dictionary or not bool(layer_manifest.get("allReconstructionsExact", false)):
		push_error("Layer candidate manifest missing or reconstruction checks are not exact")
		quit(1)
		return
	var facilities_by_id: Dictionary = {}
	for entry in layer_manifest.get("facilities", []):
		facilities_by_id[str(entry.get("id", ""))] = entry
	var records: Array[Dictionary] = []
	var night_shader := Shader.new()
	night_shader.code = NIGHT_SHADER_CODE
	var night_material := ShaderMaterial.new()
	night_material.shader = night_shader
	for row_index in FACILITY_IDS.size():
		var facility_id: String = FACILITY_IDS[row_index]
		if not facilities_by_id.has(facility_id):
			push_error("Layer manifest missing facility: %s" % facility_id)
			quit(1)
			return
		var entry: Dictionary = facilities_by_id[facility_id]
		var definition_path := "res://data/facilities/%s.json" % facility_id
		var definition: Variant = JSON.parse_string(FileAccess.get_file_as_string(definition_path))
		if not definition is Dictionary:
			push_error("Invalid runtime definition: %s" % definition_path)
			quit(1)
			return
		var expected_size := Vector2i(int(definition.widthCells) * 128, int(definition.heightFloors) * 160)
		var manifest_size: Dictionary = entry.get("sizePx", {})
		if expected_size != Vector2i(int(manifest_size.get("width", 0)), int(manifest_size.get("height", 0))):
			push_error("Layer dimensions do not match runtime definition: %s" % facility_id)
			quit(1)
			return
		var layer_checks: Dictionary = entry.get("checks", {})
		if not bool(layer_checks.get("bgFullyOpaque", false)) or not bool(layer_checks.get("fgFullyTransparent", false)) or bool(layer_checks.get("nightFullyOpaque", true)) or int(layer_checks.get("reconstructionPixelMismatchCount", -1)) != 0:
			push_error("Layer candidate checks are not acceptable for review rendering: %s" % facility_id)
			quit(1)
			return
		var bg_path := LAYER_ROOT + str(entry.layers.bg.path)
		var night_path := LAYER_ROOT + str(entry.layers.night.path)
		var bg_texture := _load_texture(bg_path, expected_size, str(entry.layers.bg.sha256))
		var night_texture := _load_texture(night_path, expected_size, str(entry.layers.night.sha256))
		if bg_texture == null or night_texture == null:
			quit(1)
			return
		var row_y := ROW_START_Y + float(row_index) * ROW_PITCH_Y
		var label_text := "%s  %d×%d px" % [FACILITY_LABELS[facility_id], expected_size.x, expected_size.y]
		_add_label(board, label_text, Vector2(DAY_X, row_y), 14, Color("#526a79"))
		_add_label(board, label_text, Vector2(NIGHT_X, row_y), 14, Color("#526a79"))
		_add_texture(board, bg_texture, Vector2(DAY_X, row_y + 22.0), expected_size, null)
		_add_texture(board, bg_texture, Vector2(NIGHT_X, row_y + 22.0), expected_size, night_material)
		_add_texture(board, night_texture, Vector2(NIGHT_X, row_y + 22.0), expected_size, null)
		records.append({
			"facilityId": facility_id,
			"runtimeDefinition": definition_path,
			"sizePx": [expected_size.x, expected_size.y],
			"dayBackground": {
				"path": bg_path,
				"sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(bg_path)),
				"positionPx": [roundi(DAY_X), roundi(row_y + 22.0)],
			},
			"nightBackground": {
				"path": bg_path,
				"sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(bg_path)),
				"positionPx": [roundi(NIGHT_X), roundi(row_y + 22.0)],
			},
			"nightMask": {
				"path": night_path,
				"sha256": FileAccess.get_sha256(ProjectSettings.globalize_path(night_path)),
			},
			"sameBackgroundHash": true,
		})

	_add_label(board, "Godot 4.7.2 | linear texture filtering | no runtime asset registry changes", Vector2(36, 1056), 14, Color("#526a79"))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered.get_size() != OUTPUT_SIZE:
		push_error("Unexpected viewport size: %s" % rendered.get_size())
		quit(1)
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_PATH)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_absolute.get_base_dir())
	if mkdir_error != OK:
		push_error("Could not create screenshot directory")
		quit(1)
		return
	var save_error := rendered.save_png(output_absolute)
	if save_error != OK:
		push_error("Could not save day/night capture")
		quit(1)
		return
	var manifest := {
		"schemaVersion": 1,
		"purpose": "VC-12 Godot-rendered day/night candidate-layer comparison; not runtime assets or acceptance",
		"status": "candidate_review_only",
		"captureTool": "Godot 4.7.2 SceneTree viewport capture",
		"captureSizePx": [rendered.get_width(), rendered.get_height()],
		"output": OUTPUT_PATH.trim_prefix("res://"),
		"outputSha256": FileAccess.get_sha256(output_absolute),
		"layerManifest": LAYER_MANIFEST_PATH.trim_prefix("res://"),
		"layerOrder": ["bg", "night tint", "night mask"],
		"nightTransform": {"tintRgb": [24, 43, 76], "tintWeight": 0.40, "brightness": 0.90},
		"renderer": {"textureFilter": "linear", "sameBackgroundForDayAndNight": true},
		"facilities": records,
		"limitations": [
			"Standalone review board, not the main gameplay viewport or runtime asset registry.",
			"Does not test switching by game clock, daytime/nighttime state, closed layers, or character occlusion.",
			"The night transform is rendered by a Godot shader and is not claimed to be pixel-identical to the Pillow candidate composite.",
			"Art approval and distribution rights remain open.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		push_error("Could not write day/night manifest")
		quit(1)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured %s (%s), %d facility pairs" % [OUTPUT_PATH, rendered.get_size(), records.size()])
	quit()


func _load_texture(path: String, expected_size: Vector2i, expected_sha256: String) -> Texture2D:
	var absolute_path := ProjectSettings.globalize_path(path)
	var image := Image.new()
	var load_error := image.load(absolute_path)
	if load_error != OK or image.get_size() != expected_size:
		push_error("Layer image mismatch %s actual=%s expected=%s error=%s" % [path, image.get_size(), expected_size, load_error])
		return null
	var actual_sha256 := FileAccess.get_sha256(absolute_path)
	if actual_sha256 != expected_sha256:
		push_error("Layer image hash mismatch %s expected=%s actual=%s" % [path, expected_sha256, actual_sha256])
		return null
	return ImageTexture.create_from_image(image)


func _add_texture(parent: Control, texture: Texture2D, position: Vector2, size: Vector2i, material: Material) -> void:
	var preview := TextureRect.new()
	preview.texture = texture
	preview.position = position
	preview.size = Vector2(size)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview.material = material
	parent.add_child(preview)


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
