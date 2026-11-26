extends PanelContainer
## Bottom build bar: category tabs + horizontally scrolling cards (UI_DESIGN_SYSTEM "construction").
## Cards show name, size, cost and lock state from the runtime definitions; colour is a secondary cue.
## Emits pick(kind, id) with kind = "floor" | "facility" | "transport"; main.gd owns the tools.

const UiTheme := preload("res://src/ui/ui_theme.gd")

signal pick(kind: String, id: String)

const TAB_ORDER := ["basic", "office", "food", "retail", "residential", "public", "utility", "management"]
const TAB_LABELS := {
	"basic": "基本", "office": "オフィス", "food": "飲食", "retail": "商業", "residential": "住宅",
	"public": "公共", "utility": "設備", "management": "管理",
}

## Screen navigation buttons (経営/交通/…) placed by main.gd on the right of the tab row.
var nav: HBoxContainer
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _tab_group := ButtonGroup.new()
var _card_group := ButtonGroup.new()
var _current_tab := "basic"
var _selected_key := ""
var _sim = null


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BACKGROUND, 0.97), UiTheme.BORDER, 0, 1, 8))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	# Flow container: at 1280x720 / UI scale 150 % the navigation wraps under the tabs (UI-02).
	var top_row := HFlowContainer.new()
	top_row.add_theme_constant_override("h_separation", 8)
	top_row.add_theme_constant_override("v_separation", 4)
	column.add_child(top_row)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	top_row.add_child(_tabs)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 4)
	top_row.add_child(nav)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 96
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 6)
	scroll.add_child(_cards)


func bind(sim) -> void:
	_sim = sim
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_tab_group = ButtonGroup.new()
	var present := {"basic": true}
	for definition in sim.definitions.values():
		if str(definition.lifecycleKind) != "transport":
			present[str(definition.category)] = true
	for tab_id in TAB_ORDER:
		if not present.has(tab_id):
			continue
		var button := Button.new()
		button.text = Locale.translate_text(str(TAB_LABELS.get(tab_id, tab_id)))
		button.toggle_mode = true
		button.button_group = _tab_group
		button.custom_minimum_size = Vector2(76, 32)
		button.button_pressed = tab_id == _current_tab
		button.pressed.connect(func() -> void: show_tab(tab_id))
		_tabs.add_child(button)
	show_tab(_current_tab)


func show_tab(tab_id: String) -> void:
	_current_tab = tab_id
	if _sim == null:
		return
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	_card_group = ButtonGroup.new()
	if tab_id == "basic":
		_add_card("floor", "floor", "床を作る", "ドラッグで範囲", "basic", false, "")
		var transports: Array = []
		for definition in _sim.definitions.values():
			if str(definition.lifecycleKind) == "transport":
				transports.append(definition)
		transports.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.id) < str(b.id))
		for definition in transports:
			_add_card("transport", str(definition.id), str(definition.get("name", definition.id)), _cost_text(definition), "transport", false, "")
		for definition in _sorted_facilities():
			if bool(definition.get("starter", false)) or str(definition.id) in ["office", "cafe", "apartment"]:
				_add_facility(definition)
		return
	for definition in _sorted_facilities():
		if str(definition.category) == tab_id:
			_add_facility(definition)


func _sorted_facilities() -> Array:
	var list: Array = []
	for definition in _sim.definitions.values():
		if str(definition.lifecycleKind) != "transport":
			list.append(definition)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("unlockRank", 1)) * 100000000 + int(a.buildCostYen) < int(b.get("unlockRank", 1)) * 100000000 + int(b.buildCostYen))
	return list


func _add_facility(definition: Dictionary) -> void:
	var unlock_rank := int(definition.get("unlockRank", 1))
	var locked: bool = int(_sim.rank) < unlock_rank and not bool(_sim.all_unlocked)
	var lock_text := Locale.translate_text("ランク%dで解放") % unlock_rank if locked else ""
	var size_text := "%d×%d  %s" % [int(definition.widthCells), int(definition.heightFloors), _cost_text(definition)]
	_add_card("facility", str(definition.id), str(definition.get("name", definition.id)), size_text, str(definition.category), locked, lock_text)


func _cost_text(definition: Dictionary) -> String:
	var multiplier := float(_sim.scenario.get("constructionCostMultiplier", 1.0))
	var yen := int(round(float(definition.get("buildCostYen", 0)) * multiplier))
	if yen >= 100000000:
		return "¥%.1f億" % (yen / 100000000.0)
	if yen >= 10000:
		return "¥%d万" % int(round(yen / 10000.0))
	return "¥%d" % yen


func _add_card(kind: String, id: String, title: String, detail: String, color_key: String, locked: bool, lock_text: String) -> void:
	var card := Button.new()
	card.toggle_mode = true
	card.button_group = _card_group
	card.custom_minimum_size = Vector2(132, 92)
	card.disabled = locked
	card.tooltip_text = lock_text if locked else Locale.translate_text(title)
	card.button_pressed = _selected_key == "%s:%s" % [kind, id]
	var accent: Color = UiTheme.CATEGORY_COLORS.get(color_key, UiTheme.ACCENT)
	card.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PANEL, Color(accent, 0.6), 8, 1, 6))
	card.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PANEL_RAISED, accent, 8, 2, 6))
	card.add_theme_stylebox_override("pressed", UiTheme.box(accent.darkened(0.55), UiTheme.WARNING, 8, 3, 6))
	card.add_theme_stylebox_override("hover_pressed", UiTheme.box(accent.darkened(0.45), UiTheme.WARNING, 8, 3, 6))
	card.add_theme_stylebox_override("disabled", UiTheme.box(Color(UiTheme.PANEL, 0.5), Color(UiTheme.BORDER, 0.4), 8, 1, 6))
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 6
	stack.offset_right = -6
	stack.offset_top = 6
	stack.offset_bottom = -4
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 1)
	card.add_child(stack)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(0, 26)
	swatch.color = Color(accent, 0.35 if locked else 0.85)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var initial := Label.new()
	initial.text = Locale.translate_text(_badge(kind, id, color_key))
	initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initial.add_theme_font_size_override("font_size", 16)
	initial.add_theme_color_override("font_color", Color.WHITE)
	swatch.add_child(initial)
	stack.add_child(swatch)
	var name_label := Label.new()
	name_label.text = Locale.translate_text(title)
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", UiTheme.TEXT if not locked else UiTheme.MUTED)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(name_label)
	var detail_label := Label.new()
	detail_label.text = lock_text if locked else Locale.translate_text(detail)
	detail_label.add_theme_font_size_override("font_size", 14)
	detail_label.add_theme_color_override("font_color", UiTheme.WARNING if locked else UiTheme.MUTED)
	detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_label.clip_text = true
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(detail_label)
	card.pressed.connect(func() -> void:
		_selected_key = "%s:%s" % [kind, id]
		pick.emit(kind, id))
	_cards.add_child(card)


func _badge(kind: String, id: String, color_key: String) -> String:
	if kind == "floor":
		return "床"
	if kind == "transport":
		return "階段" if id == "stairs" else "EV"
	return str(TAB_LABELS.get(color_key, color_key))


## Called by main.gd when the active tool changes elsewhere (e.g. Esc → select) to clear highlights.
func clear_selection() -> void:
	_selected_key = ""
	for card in _cards.get_children():
		if card is Button:
			(card as Button).set_pressed_no_signal(false)


## Select a card by kind/id from code (the guide's "やってみる"); switches tab when needed.
func highlight(kind: String, id: String, tab_id: String) -> void:
	_selected_key = "%s:%s" % [kind, id]
	if tab_id != _current_tab:
		for button in _tabs.get_children():
			if button is Button and (button as Button).text == Locale.translate_text(str(TAB_LABELS.get(tab_id, tab_id))):
				(button as Button).set_pressed_no_signal(true)
	show_tab(tab_id)
