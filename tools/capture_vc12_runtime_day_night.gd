extends SceneTree
## Capture daylight changes from the real game view without loading candidate art.

const SCENE_PATH := "res://scenes/main.tscn"
const CAPTURE_SIZE := Vector2i(1280, 720)
const DAY_PATH := "res://mockups/screenshots/vc12_runtime_day_1280x720.png"
const NIGHT_PATH := "res://mockups/screenshots/vc12_runtime_night_1280x720.png"
const WORLD_COMPARE_PATH := "res://mockups/screenshots/vc12_runtime_day_night_world_compare.png"
const MANIFEST_PATH := "res://mockups/screenshots/vc12_runtime_day_night_manifest.json"
const FACILITIES := [
	{"id": "lobby", "floor": 1, "x": 24},
	{"id": "office", "floor": 1, "x": 28},
	{"id": "apartment", "floor": 1, "x": 34},
	{"id": "convenience", "floor": 2, "x": 24},
	{"id": "cafe", "floor": 2, "x": 28},
]
const DAY_MS := 43_200_000
const NIGHT_MS := 79_200_000

var game
var main_ui


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	game = root.get_node_or_null("Game")
	var packed := load(SCENE_PATH) as PackedScene
	if game == null or packed == null:
		_fail("Game autoload or main scene is unavailable")
		return
	main_ui = packed.instantiate()
	root.add_child(main_ui)
	await process_frame
	await process_frame
	if game.sim != null:
		_fail("Expected title screen before starting the capture game")
		return
	main_ui._start_new_game()
	main_ui._new_game_seed.text = "314159"
	main_ui._launch_new_game()
	await process_frame
	await process_frame
	if game.sim == null or main_ui._world_view == null:
		_fail("Could not start a new game through the title flow")
		return
	game.set_speed(0)
	var sim = game.sim
	var floor_result: Dictionary = sim.submit("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
	if not bool(floor_result.get("success", false)):
		_fail("Could not build capture floor: %s" % str(floor_result.get("reasonCode", "unknown")))
		return
	var placements: Array[Dictionary] = []
	for record in FACILITIES:
		var result: Dictionary = sim.submit("PlaceFacility", {"definitionId": record.id, "floor": record.floor, "x": record.x})
		if not bool(result.get("success", false)):
			_fail("Could not place %s: %s" % [str(record.id), str(result.get("reasonCode", "unknown"))])
			return
		placements.append({"facilityId": record.id, "floor": record.floor, "xCell": record.x})
	for preview_window in [main_ui._management_window, main_ui._elevator_window, main_ui._new_game_window, main_ui._settings_window, main_ui._exit_dialog, main_ui._facility_close_dialog]:
		if is_instance_valid(preview_window):
			preview_window.hide()
	if is_instance_valid(main_ui._toast_panel):
		main_ui._toast_panel.hide()
	var center_x: float = main_ui._world_view.size.x / 2.0
	var top_line: float = main_ui._floor_base_line(2)
	var bottom_line: float = main_ui._floor_base_line(1)
	var left_x := center_x + (24.0 - 32.0) * 24.0
	main_ui._fit_camera_to_rect(Rect2(Vector2(left_x, top_line - main_ui._world_floor_step()), Vector2(20.0 * 24.0, bottom_line - top_line + main_ui._world_floor_step())))
	main_ui._refresh()
	var structure_snapshot := {
		"floors": sim.floors.duplicate(true),
		"facilities": sim.facilities.duplicate(true),
		"stairs": sim.stairs.duplicate(true),
		"shafts": sim.shafts.duplicate(true),
	}
	var day_image := await _capture_frame(sim, DAY_MS)
	if day_image.is_empty():
		return
	var night_image := await _capture_frame(sim, NIGHT_MS)
	if night_image.is_empty():
		return
	var structure_unchanged: bool = sim.floors == structure_snapshot.floors and sim.facilities == structure_snapshot.facilities and sim.stairs == structure_snapshot.stairs and sim.shafts == structure_snapshot.shafts
	if not structure_unchanged:
		_fail("Structure changed between day and night captures")
		return
	var world_rect: Rect2 = main_ui._world_view.get_global_rect()
	var crop_rect := Rect2i(Vector2i(roundi(world_rect.position.x), roundi(world_rect.position.y)), Vector2i(roundi(world_rect.size.x), roundi(world_rect.size.y)))
	if not Rect2i(Vector2i.ZERO, CAPTURE_SIZE).encloses(crop_rect):
		_fail("World viewport exceeds screenshot bounds: %s" % str(crop_rect))
		return
	var day_world := _crop(day_image, crop_rect)
	var night_world := _crop(night_image, crop_rect)
	var different_pixels := _difference_count(day_world, night_world)
	var warm_window_pixels := _warm_window_pixel_count(night_world)
	if different_pixels <= 0:
		_fail("Day/night world views are identical")
		return
	if warm_window_pixels <= 0:
		_fail("Night view has no warm window-light pixels")
		return
	var compare := Image.create(day_world.get_width() * 2, day_world.get_height(), false, Image.FORMAT_RGBA8)
	compare.blit_rect(day_world, Rect2i(Vector2i.ZERO, day_world.get_size()), Vector2i.ZERO)
	compare.blit_rect(night_world, Rect2i(Vector2i.ZERO, night_world.get_size()), Vector2i(day_world.get_width(), 0))
	var day_absolute := ProjectSettings.globalize_path(DAY_PATH)
	var night_absolute := ProjectSettings.globalize_path(NIGHT_PATH)
	var compare_absolute := ProjectSettings.globalize_path(WORLD_COMPARE_PATH)
	DirAccess.make_dir_recursive_absolute(day_absolute.get_base_dir())
	for item in [[day_image, day_absolute], [night_image, night_absolute], [compare, compare_absolute]]:
		var save_error: Error = item[0].save_png(item[1])
		if save_error != OK:
			_fail("Could not save runtime day/night capture: %s" % str(save_error))
			return
	var manifest := {
		"schemaVersion": 1,
		"status": "runtime_day_night_review",
		"captureTool": "tools/capture_vc12_runtime_day_night.gd",
		"renderer": "Godot %s main game UI / Compatibility renderer" % str(Engine.get_version_info().get("string", "unknown")),
		"captureSizePx": [CAPTURE_SIZE.x, CAPTURE_SIZE.y],
		"worldViewportPx": [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y],
		"sameSimulationSeed": 314159,
		"runtimeCandidateTexturesLoaded": false,
		"structureUnchanged": structure_unchanged,
		"differentWorldPixels": different_pixels,
		"warmWindowPixels": warm_window_pixels,
		"floorMapping": {"stepPx": main_ui._world_floor_step(), "bandPx": main_ui._world_floor_thickness()},
		"placements": placements,
		"views": {
			"day": {"timeMs": DAY_MS, "hour": 12, "image": DAY_PATH, "sha256": FileAccess.get_sha256(day_absolute)},
			"night": {"timeMs": NIGHT_MS, "hour": 22, "image": NIGHT_PATH, "sha256": FileAccess.get_sha256(night_absolute)},
			"worldCompare": {"image": WORLD_COMPARE_PATH, "sha256": FileAccess.get_sha256(compare_absolute)},
		},
		"limitations": [
			"Uses the production main UI with its current code-drawn placeholder facilities; no candidate art or runtime registry asset is loaded.",
			"Confirms time-driven placeholder tint/window lighting and fixed structure only; candidate night masks, approved art, night readability, and UI acceptance remain unverified.",
		],
	}
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest_file := FileAccess.open(manifest_absolute, FileAccess.WRITE)
	if manifest_file == null:
		_fail("Could not write runtime day/night manifest")
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	print("Captured runtime day/night views with unchanged structures: %s" % MANIFEST_PATH)
	main_ui.queue_free()
	game._replace_simulation(null)
	await process_frame
	quit()


func _capture_frame(sim, time_ms: int) -> Image:
	sim.time_ms = time_ms
	main_ui._refresh()
	main_ui._world_view.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != CAPTURE_SIZE:
		_fail("Unexpected game capture size: %s" % str(image.get_size()))
		return Image.new()
	return image


func _crop(image: Image, rect: Rect2i) -> Image:
	var result := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	result.blit_rect(image, rect, Vector2i.ZERO)
	return result


func _difference_count(first: Image, second: Image) -> int:
	if first.get_size() != second.get_size():
		return -1
	var different := 0
	for y in first.get_height():
		for x in first.get_width():
			if first.get_pixel(x, y) != second.get_pixel(x, y):
				different += 1
	return different


func _warm_window_pixel_count(image: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.r > 0.45 and color.g > 0.35 and color.b < 0.45 and color.r > color.g and color.g > color.b:
				count += 1
	return count


func _fail(message: String) -> void:
	push_error("VC12_RUNTIME_DAY_NIGHT: " + message)
	quit(1)
