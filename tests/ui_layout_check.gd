extends SceneTree
## UI-02 layout check (needs a real window, not --headless):
##   Godot --path . -s res://tests/ui_layout_check.gd [-- out_dir]
## For 1280x720 and 1920x1080 at UI scale 80/100/125/150 %, enters the game screen and checks every
## visible Button / Label: inside the window (or a scroll container), button text not clipped, click
## targets >= 32 px and text >= 14 px at 100 % (SCREEN_FLOW_SPEC 5). Saves a screenshot per case.

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1920, 1080)]
const SCALES := [80, 100, 125, 150]

var main: Node
var game: Node
var out_dir := "user://ui_layout"
var failures: Array = []
var case_prefix := ""


func _initialize() -> void:
	_run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main._clear_title()
	main._build_ui()
	game.new_game({})
	if main.has_method("_after_new_game"):
		main._after_new_game(true)  # check the first-play layout with the docked guide visible
	await frames(5)
	for resolution in RESOLUTIONS:
		for scale in SCALES:
			await _check_case(resolution, scale)
	# Mockup screens: daily report (needs one closed day), EV panel and dashboard.
	if main.has_method("_open_dashboard"):
		while game.sim.reports.is_empty():
			game.sim.step_second()
		main._refresh()
		# Facility detail card: a selected office in the right column.
		game.submit_command("BuildFloor", {"floor": 2, "xStart": 24, "xEnd": 39})
		var placed: Dictionary = game.submit_command("PlaceFacility", {"definitionId": "office", "x": 24, "floor": 2})
		var office_id: int = int(placed.affectedIds[0]) if placed.get("success", false) else 0
		for overlay in ["report", "ev", "dashboard", "facility"]:
			main._daily_report.visible = overlay == "report"
			main._ev_panel.visible = overlay == "ev"
			main._dashboard.visible = overlay == "dashboard"
			main._selected_facility_id = office_id if overlay == "facility" else 0
			if overlay == "facility" and is_instance_valid(main._right_panel_scroll):
				# Auto-fit collapses the right column when the world view gets narrow; keep the card's
				# column open (left column folded) so its layout is actually checked.
				main._left_panel_scroll.visible = false
				main._right_panel_scroll.visible = true
			main._refresh()
			if overlay == "facility" and is_instance_valid(main._facility_card) and not main._facility_card.visible:
				failures.append("facility card not shown for selected office %d" % office_id)
			if overlay == "ev":
				main._show_ev_panel()
			elif overlay == "dashboard":
				main._open_dashboard(0)
			case_prefix = overlay + " "
			for resolution in RESOLUTIONS:
				for scale in SCALES:
					await _check_case(resolution, scale)
		case_prefix = ""
	print("")
	if failures.is_empty():
		print("PASS UI-02 all %d cases" % (RESOLUTIONS.size() * SCALES.size() * (5 if main.has_method("_open_dashboard") else 1)))
	else:
		print("FAIL UI-02 %d problems" % failures.size())
		for entry in failures.slice(0, 60):
			print("  ", entry)
	print("screenshots: ", ProjectSettings.globalize_path(out_dir))
	quit(0 if failures.is_empty() else 1)


func _inside_scroll(control: Control) -> bool:
	var node := control.get_parent()
	while node != null:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


func _label_text(control: Control) -> String:
	if control is Button:
		return str((control as Button).text)
	if control is Label:
		return str((control as Label).text)
	return ""


func _check_case(resolution: Vector2i, scale: int) -> void:
	DisplayServer.window_set_size(resolution)
	main._apply_ui_scale(scale)
	await frames(8)
	var visible_rect: Rect2 = root.get_visible_rect()
	var case_name := case_prefix + "%dx%d@%d%%" % [resolution.x, resolution.y, scale]
	var problems := 0
	var stack: Array = [main]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if not node is Control:
			continue
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_window() != root:
			continue
		if not (control is Button or control is Label) or _label_text(control).strip_edges().is_empty():
			continue
		var rect := control.get_global_rect()
		var name := "%s '%s'" % [control.get_class(), _label_text(control).left(24)]
		if not _inside_scroll(control) and not visible_rect.grow(1.0).encloses(rect):
			failures.append("%s offscreen %s rect=%s" % [case_name, name, str(rect)])
			problems += 1
		if control is Button:
			var button := control as Button
			if button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				pass
			elif button.get_combined_minimum_size().x > button.size.x + 1.0:
				failures.append("%s clipped %s min=%s size=%s" % [case_name, name, str(button.get_combined_minimum_size()), str(button.size)])
				problems += 1
			if scale == 100 and minf(button.size.x, button.size.y) < 32.0 and not _inside_scroll(control):
				failures.append("%s small-target %s size=%s" % [case_name, name, str(button.size)])
				problems += 1
		if scale == 100:
			var font_size := control.get_theme_font_size("font_size")
			if font_size > 0 and font_size < 14:
				failures.append("%s small-text %s %dpx" % [case_name, name, font_size])
				problems += 1
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png("%s/%s%dx%d_%d.png" % [out_dir, case_prefix.strip_edges() + ("_" if not case_prefix.is_empty() else ""), resolution.x, resolution.y, scale])
	print("%s problems=%d" % [case_name, problems])
