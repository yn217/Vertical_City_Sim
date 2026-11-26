extends PanelContainer
## Docked "EV管理" panel (SCREEN_FLOW_SPEC 5): shaft selector, live status, stop-floor chips edited as a
## draft and applied explicitly through the same preview/isolation path as the detailed editor.
## The panel never changes the world on its own: only 適用 submits SetStops.

signal message(text: String)
signal build_more
signal open_details(shaft_id: int)
signal focus_shaft(shaft_id: int)
signal closed

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const SEVERE_WAIT_SEC := 100.0  # economy_system.SEVERE_WAIT_MS
const WARN_WAIT_SEC := 60.0

var reason_labeler: Callable  ## main.gd's _reason_label, so codes read the same as elsewhere
var selected_shaft_id := 0
var draft_stops: Array = []
var _draft_dirty := false
var _chips_key := ""
var _shaft_name: Label
var _illustration: TextureRect
var _rows: Dictionary = {}
var _load_bar: ProgressBar
var _load_caption: Label
var _problem_box: PanelContainer
var _problem_text: Label
var _stops_title: Label
var _chips: GridContainer
var _validation: Label
var _apply_button: Button


func _ready() -> void:
	var style := UiTheme.box(Color(0.05, 0.1, 0.19, 0.94), Color(UiTheme.ACCENT, 0.8), 14, 1, 12)
	style.shadow_color = Color(UiTheme.ACCENT, 0.2)
	style.shadow_size = 8
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.add_child(Icons.new("elevator", Color("#F2C96B"), 30.0))
	var title := _label("EV管理", 20, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.custom_minimum_size = Vector2(32, 32)
	close.tooltip_text = Locale.translate_text("閉じる")
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	header.add_child(close)
	column.add_child(header)
	column.add_child(_rule())
	var selector := HBoxContainer.new()
	selector.add_theme_constant_override("separation", 6)
	var prev := _small_button("‹", func() -> void: _step_shaft(-1))
	selector.add_child(prev)
	var name_box := PanelContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_theme_stylebox_override("panel", UiTheme.box(Color("#0f3a52"), Color(UiTheme.ACCENT, 0.9), 16, 1, 6))
	_shaft_name = _label("", 16, Color.WHITE)
	_shaft_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_box.add_child(_shaft_name)
	selector.add_child(name_box)
	selector.add_child(_small_button("›", func() -> void: _step_shaft(1)))
	column.add_child(selector)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 10)
	_illustration = TextureRect.new()
	_illustration.custom_minimum_size = Vector2(72, 108)
	_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/ui/cards/elevator_standard.png"):
		var atlas := AtlasTexture.new()
		atlas.atlas = load("res://assets/ui/cards/elevator_standard.png")
		atlas.region = Rect2(120, 0, 144, 256)
		_illustration.texture = atlas
	info.add_child(_illustration)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	for key in ["状態", "現在階", "停止階", "定員", "平均待ち", "P95待ち"]:
		var caption := _label(key, 14, UiTheme.MUTED)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(caption)
		var value := _label("—", 14, Color.WHITE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value)
		_rows[key] = value
	info.add_child(grid)
	column.add_child(info)
	_load_caption = _label("", 14, UiTheme.MUTED)
	column.add_child(_load_caption)
	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size.y = 8
	column.add_child(_load_bar)
	_problem_box = PanelContainer.new()
	_problem_box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.35, 0.12, 0.1, 0.55), Color(UiTheme.WARNING, 0.9), 10, 1, 8))
	var problem_row := HBoxContainer.new()
	problem_row.add_theme_constant_override("separation", 8)
	var warn := _label("⚠", 22, UiTheme.WARNING)
	warn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	problem_row.add_child(warn)
	_problem_text = _label("", 14, Color("#FFE7C2"))
	_problem_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	problem_row.add_child(_problem_text)
	_problem_box.add_child(problem_row)
	_problem_box.visible = false
	column.add_child(_problem_box)
	var stops_box := PanelContainer.new()
	stops_box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.13, 0.24, 0.9), Color(UiTheme.BORDER, 0.8), 10, 1, 8))
	var stops_column := VBoxContainer.new()
	stops_column.add_theme_constant_override("separation", 6)
	_stops_title = _label("停止階", 15, Color("#F6DFA0"))
	stops_column.add_child(_stops_title)
	_chips = GridContainer.new()
	_chips.columns = 5
	_chips.add_theme_constant_override("h_separation", 5)
	_chips.add_theme_constant_override("v_separation", 5)
	stops_column.add_child(_chips)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 5)
	for preset in [["全階", "all"], ["低層", "low"], ["高層", "high"]]:
		var mode: String = preset[1]
		var button := _small_button(str(preset[0]), func() -> void: _set_preset(mode))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		presets.add_child(button)
	stops_column.add_child(presets)
	_validation = _label("", 14, UiTheme.MUTED)
	_validation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stops_column.add_child(_validation)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	_apply_button = _pill_button("適用", "check", UiTheme.ACCENT, _apply)
	_apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_apply_button)
	var cancel := _small_button("取消", _reset_draft)
	cancel.custom_minimum_size = Vector2(64, 40)
	actions.add_child(cancel)
	stops_column.add_child(actions)
	stops_box.add_child(stops_column)
	column.add_child(stops_box)
	var more := _pill_button("増設を検討", "hammer", UiTheme.GOLD, func() -> void: build_more.emit())
	column.add_child(more)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 6)
	var details := _small_button("詳細・待ち人数", func() -> void: open_details.emit(selected_shaft_id))
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.add_child(details)
	var focus := _small_button("位置へ移動", func() -> void: focus_shaft.emit(selected_shaft_id))
	focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.add_child(focus)
	column.add_child(links)


## Re-reads the selected shaft. Chips are rebuilt only when the shaft, its range or its stops change.
func refresh() -> void:
	var sim = Game.sim
	if sim == null:
		return
	var ids := _shaft_ids()
	if ids.is_empty():
		selected_shaft_id = 0
		_shaft_name.text = Locale.translate_text("EVがありません")
		for value in _rows.values():
			value.text = "—"
		_load_caption.text = Locale.translate_text("下の「増設を検討」からEVを建設します。")
		_load_bar.value = 0
		_problem_box.visible = false
		_stops_title.text = Locale.translate_text("停止階")
		_clear(_chips)
		_chips_key = ""
		_validation.text = ""
		_apply_button.disabled = true
		return
	if not ids.has(selected_shaft_id):
		selected_shaft_id = int(ids[0])
		_draft_dirty = false
	var shaft: Dictionary = sim.shafts[selected_shaft_id]
	var stats: Dictionary = sim.transport.shaft_stats(selected_shaft_id)
	var live_stops: Array = shaft.pendingStops if not shaft.pendingStops.is_empty() else shaft.stops
	if not _draft_dirty:
		draft_stops = live_stops.duplicate()
	_shaft_name.text = "EV-%d  （%dF～%dF）" % [ids.find(selected_shaft_id) + 1, int(shaft.bottom), int(shaft.top)]
	var direction := "上昇" if int(shaft.dir) > 0 else "下降" if int(shaft.dir) < 0 else "待機"
	var state := "運休" if str(shaft.state) == "Suspended" else "建設中" if str(shaft.lifecycle) != "Operating" else direction
	_rows["状態"].text = Locale.translate_text(state)
	_rows["現在階"].text = "%dF" % int(shaft.floor)
	_rows["停止階"].text = _floor_list(live_stops)
	var occupants: int = shaft.passengers.size() + shaft.boarding.size() + shaft.alighting.size()
	_rows["定員"].text = Locale.translate_text("%d人（乗車 %d）") % [int(shaft.capacity), occupants]
	var average := float(stats.averageSec)
	var p95 := float(stats.p95Sec)
	_rows["平均待ち"].text = "—" if average < 0.0 else Locale.translate_text("%d秒") % roundi(average)
	_rows["平均待ち"].add_theme_color_override("font_color", _wait_color(average))
	_rows["P95待ち"].text = "—" if p95 < 0.0 else Locale.translate_text("%d秒") % roundi(p95)
	_rows["P95待ち"].add_theme_color_override("font_color", _wait_color(p95))
	var waiting := int(stats.waiting)
	_load_caption.text = Locale.translate_text("乗り場の待ち %d人 ／ かご定員 %d人") % [waiting, int(shaft.capacity)]
	_load_bar.max_value = maxi(1, int(shaft.capacity) * 2)
	_load_bar.value = mini(waiting, int(_load_bar.max_value))
	var fill := UiTheme.box(_wait_color(float(stats.currentMaxSec)) if waiting > 0 else UiTheme.SUCCESS, Color(0, 0, 0, 0), 4, 0, 0)
	_load_bar.add_theme_stylebox_override("fill", fill)
	_load_bar.add_theme_stylebox_override("background", UiTheme.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 4, 0, 0))
	var worst_floor := 0
	var worst_count := 0
	for floor_number in stats.perFloor:
		var entry: Dictionary = stats.perFloor[floor_number]
		var count := int(entry.get("up", 0)) + int(entry.get("down", 0))
		if count > worst_count:
			worst_count = count
			worst_floor = int(floor_number)
	var problem := maxf(average, float(stats.currentMaxSec)) >= WARN_WAIT_SEC
	_problem_box.visible = problem
	if problem:
		_problem_text.text = Locale.translate_text("待ち時間が長くなっています（最長 %d秒、%dFで%d人待ち）。停止階を見直すか、EVの増設を検討しましょう。") % [roundi(float(stats.currentMaxSec)), worst_floor, worst_count]
	var key := "%d|%d|%d|%s|%s|%s" % [selected_shaft_id, int(shaft.bottom), int(shaft.top), str(live_stops), str(draft_stops), str(stats.perFloor)]
	if key != _chips_key:
		_chips_key = key
		_rebuild_chips(shaft, stats.perFloor)
	_apply_button.disabled = not _draft_dirty


func select_shaft(shaft_id: int) -> void:
	if selected_shaft_id != shaft_id:
		selected_shaft_id = shaft_id
		_draft_dirty = false
		_chips_key = ""
	refresh()
	if not _draft_dirty:
		_validation.text = Locale.translate_text("停止階を選んで「適用」を押すまで運行は変わりません。")


func _shaft_ids() -> Array:
	var ids: Array = Game.sim.shafts.keys()
	ids.sort()
	return ids


func _step_shaft(delta: int) -> void:
	var ids := _shaft_ids()
	if ids.is_empty():
		return
	var index := (ids.find(selected_shaft_id) + delta + ids.size()) % ids.size()
	select_shaft(int(ids[index]))


func _rebuild_chips(shaft: Dictionary, per_floor: Dictionary) -> void:
	_clear(_chips)
	var floors: Array = []
	for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
		if floor_number != 0:
			floors.append(floor_number)
	_stops_title.text = Locale.translate_text("停止階（%d/%d）") % [draft_stops.size(), floors.size()]
	for floor_number in floors:
		var on := draft_stops.has(floor_number)
		var queue: Dictionary = per_floor.get(floor_number, {"up": 0, "down": 0})
		var waiting := int(queue.get("up", 0)) + int(queue.get("down", 0))
		var chip := Button.new()
		chip.toggle_mode = true
		chip.button_pressed = on
		chip.custom_minimum_size = Vector2(48, 36)
		chip.text = ("%dF ✓" if on else "%dF") % floor_number
		chip.add_theme_font_size_override("font_size", 14)
		chip.tooltip_text = Locale.translate_text("%dF  上り待ち%d / 下り待ち%d") % [floor_number, int(queue.get("up", 0)), int(queue.get("down", 0))]
		var normal := UiTheme.box(Color(0.12, 0.18, 0.27, 0.9), Color(UiTheme.BORDER, 0.7), 8, 1, 4)
		var pressed := UiTheme.box(Color("#0f4560"), Color(UiTheme.SELECTION, 1.0), 8, 2, 4)
		if waiting > 0 and not on:
			normal.border_color = UiTheme.WARNING
		chip.add_theme_stylebox_override("normal", normal)
		chip.add_theme_stylebox_override("hover", normal)
		chip.add_theme_stylebox_override("pressed", pressed)
		chip.add_theme_stylebox_override("hover_pressed", pressed)
		chip.add_theme_color_override("font_color", UiTheme.MUTED)
		chip.add_theme_color_override("font_pressed_color", Color.WHITE)
		var value: int = floor_number
		chip.toggled.connect(func(state: bool) -> void: _toggle_stop(value, state))
		_chips.add_child(chip)


func _toggle_stop(floor_number: int, state: bool) -> void:
	if state and not draft_stops.has(floor_number):
		draft_stops.append(floor_number)
	elif not state:
		draft_stops.erase(floor_number)
	draft_stops.sort()
	_draft_dirty = true
	_preview()
	refresh()


func _set_preset(mode: String) -> void:
	if selected_shaft_id == 0:
		return
	var shaft: Dictionary = Game.sim.shafts[selected_shaft_id]
	var floors: Array = []
	for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
		if floor_number != 0:
			floors.append(floor_number)
	draft_stops.clear()
	for index in floors.size():
		if mode == "all" or (mode == "low" and index < ceili(floors.size() / 2.0)) or (mode == "high" and index >= floori(floors.size() / 2.0)):
			draft_stops.append(floors[index])
	_draft_dirty = true
	_preview()
	refresh()


func _reset_draft() -> void:
	_draft_dirty = false
	_chips_key = ""
	refresh()
	_validation.text = Locale.translate_text("変更を取り消しました。")


func _preview() -> bool:
	var result: Dictionary = Game.sim.preview("SetStops", {"shaftId": selected_shaft_id, "stops": draft_stops})
	if not bool(result.get("ok", false)):
		var targets: Array[String] = []
		for value in result.get("affected", []):
			if int(value) == 0:
				targets.append(Locale.translate_text("人物"))
			elif Game.sim.facilities.has(int(value)):
				var facility: Dictionary = Game.sim.facilities[int(value)]
				var definition: Dictionary = Game.sim.definitions[str(facility.definitionId)]
				targets.append("%s (%dF)" % [Locale.translate_text(str(definition.get("name", "施設"))), int(facility.floor)])
		_validation.text = Locale.translate_text("適用できません: %s") % _reason(str(result.get("reason", "")))
		if not targets.is_empty():
			_validation.text += Locale.translate_text(" / 孤立対象: ") + ", ".join(PackedStringArray(targets))
		_validation.add_theme_color_override("font_color", UiTheme.DANGER)
		return false
	_validation.add_theme_color_override("font_color", UiTheme.MUTED)
	_validation.text = Locale.translate_text("変更案: %s") % _floor_list(result.get("stops", draft_stops))
	if bool(result.get("pending", false)):
		_validation.text += Locale.translate_text("（運行中のため、EVが待機してから適用）")
	return true


func _apply() -> void:
	if selected_shaft_id == 0 or not _preview():
		return
	var result: Dictionary = Game.submit_command("SetStops", {"shaftId": selected_shaft_id, "stops": draft_stops.duplicate(), "expectedRevision": Game.sim.revision})
	if not result.success:
		_validation.text = Locale.translate_text("適用できません: %s") % _reason(str(result.reasonCode))
		_validation.add_theme_color_override("font_color", UiTheme.DANGER)
		return
	_draft_dirty = false
	_chips_key = ""
	var text := "停止階を更新しました。" if not bool(result.get("pending", false)) else "乗客の降車後に停止階を更新します。"
	_validation.text = Locale.translate_text(text)
	message.emit(text)
	refresh()


func _reason(code: String) -> String:
	if reason_labeler.is_valid():
		return str(reason_labeler.call(code))
	return code


func _wait_color(seconds: float) -> Color:
	if seconds < 0.0:
		return UiTheme.MUTED
	if seconds >= SEVERE_WAIT_SEC:
		return UiTheme.DANGER
	if seconds >= WARN_WAIT_SEC:
		return UiTheme.WARNING
	return Color.WHITE


func _floor_list(floors: Array) -> String:
	if floors.is_empty():
		return "—"
	var labels: Array[String] = []
	for floor_number in floors:
		labels.append("%dF" % int(floor_number))
	return ", ".join(PackedStringArray(labels))


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(UiTheme.GOLD, 0.5)
	return rule


func _small_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = Locale.translate_text(text)
	button.custom_minimum_size = Vector2(36, 36)
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(callback)
	return button


func _pill_button(text: String, icon: String, color: Color, callback: Callable) -> Button:
	var button := Button.new()
	button.text = "      " + Locale.translate_text(text)
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 16)
	var normal := UiTheme.box(Color(color.r * 0.25, color.g * 0.25, color.b * 0.3, 0.95), color, 21, 2, 8)
	var hover := UiTheme.box(Color(color.r * 0.35, color.g * 0.35, color.b * 0.4, 0.95), color.lightened(0.2), 21, 2, 8)
	var disabled := UiTheme.box(Color(0.1, 0.13, 0.18, 0.9), Color(UiTheme.BORDER, 0.6), 21, 1, 8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", color.lightened(0.45))
	var glyph := Icons.new(icon, color.lightened(0.3), 22.0)
	glyph.position = Vector2(14, 10)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glyph)
	button.pressed.connect(callback)
	return button


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
