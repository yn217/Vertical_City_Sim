extends PanelContainer
## Bottom build bar: icon tabs + horizontally scrolling picture cards (UI_DESIGN_SYSTEM "construction").
## Cards show name, size, cost and lock state from the runtime definitions; pictures are prototype
## UI illustrations (assets/ui/cards). Emits pick(kind, id): kind = "floor" | "facility" | "transport".

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")

signal pick(kind: String, id: String)

const CARD_DIR := "res://assets/ui/cards/%s.png"
const TAB_ORDER := ["basic", "office", "food", "retail", "residential", "hotel", "public", "service", "utility", "management"]
const TAB_LABELS := {
	"basic": "基本", "office": "オフィス", "food": "飲食", "retail": "商業", "residential": "住宅", "hotel": "ホテル",
	"public": "公共", "service": "サービス", "utility": "設備", "management": "管理",
}
const TAB_ICONS := {
	"basic": "layers", "office": "office", "food": "food", "retail": "bag", "residential": "house", "hotel": "bed",
	"public": "public", "service": "service", "utility": "gear", "management": "chart",
}
const CARD_SIZE := Vector2(150, 82)

## Screen navigation buttons (経営/交通/…) placed by main.gd on the right of the tab row.
var nav: HBoxContainer
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _tab_buttons := {}
var _current_tab := "basic"
var _selected_key := ""
var _sim = null
var _scroll: ScrollContainer
## Collapsed: only the tab row (icon + name) is shown so the world keeps the screen height. Clicking the
## active tab, or picking a card from code, opens the cards again.
var collapsed := true


func _ready() -> void:
	var style := UiTheme.box(Color(0.04, 0.08, 0.16, 0.9), Color(UiTheme.ACCENT, 0.35), 0, 1, 10)
	style.border_width_left = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	# Flow container: at 1280x720 / UI scale 150 % the navigation wraps under the tabs (UI-02).
	var top_row := HFlowContainer.new()
	top_row.add_theme_constant_override("h_separation", 10)
	top_row.add_theme_constant_override("v_separation", 4)
	column.add_child(top_row)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	top_row.add_child(_tabs)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	# Management/navigation is a different kind of control from building: flat secondary buttons behind a
	# divider, so the build categories read as the primary action.
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1, 44)
	divider.color = Color(UiTheme.BORDER, 0.8)
	top_row.add_child(divider)
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 2)
	top_row.add_child(nav)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = CARD_SIZE.y + 8
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_scroll = scroll
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 8)
	scroll.add_child(_cards)


## A navigation button with an icon, used by main.gd for 経営/交通/分析/…
func add_nav(title: String, icon: String, callback: Callable) -> Button:
	# Icon above a short label keeps the navigation on the same row as the tabs at 1280 px.
	var button := Button.new()
	button.custom_minimum_size = Vector2(58, 52)
	button.tooltip_text = Locale.translate_text(title)
	button.add_theme_stylebox_override("normal", UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 0, 4))
	button.add_theme_stylebox_override("hover", UiTheme.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 8, 0, 4))
	button.add_theme_stylebox_override("pressed", UiTheme.box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 8, 0, 4))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph_holder := CenterContainer.new()
	glyph_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph_holder.add_child(Icons.new(icon, Color("#9FB4C8"), 20.0))
	stack.add_child(glyph_holder)
	var label := Label.new()
	label.text = Locale.translate_text(title)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#B8C8D8"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(label)
	button.add_child(stack)
	button.pressed.connect(callback)
	nav.add_child(button)
	return button


func _icon_button(title: String, icon: String, minimum: Vector2) -> Button:
	# Tight side margins so ten category tabs and the navigation still share one row at 1280 px.
	var button := Button.new()
	button.custom_minimum_size = minimum
	button.text = "     " + Locale.translate_text(title)
	button.tooltip_text = Locale.translate_text(title)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_stylebox_override("normal", UiTheme.box(Color(0.08, 0.14, 0.25, 0.92), Color(UiTheme.BORDER, 0.9), 8, 1, 7))
	button.add_theme_stylebox_override("hover", UiTheme.box(Color(0.12, 0.2, 0.34, 0.95), UiTheme.ACCENT, 8, 1, 7))
	button.add_theme_stylebox_override("pressed", UiTheme.box(Color(0.1, 0.36, 0.5, 0.95), Color("#80D9FF"), 8, 2, 7))
	button.add_theme_stylebox_override("hover_pressed", UiTheme.box(Color(0.12, 0.42, 0.56, 0.95), Color("#80D9FF"), 8, 2, 7))
	var glyph := Icons.new(icon, Color("#CFEAF8"), 20.0)
	glyph.position = Vector2(8, 9)
	button.add_child(glyph)
	return button


func bind(sim) -> void:
	_sim = sim
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	var group := ButtonGroup.new()
	group.allow_unpress = true
	var present := {"basic": true}
	for definition in sim.definitions.values():
		if str(definition.lifecycleKind) != "transport":
			present[str(definition.category)] = true
	for tab_id in TAB_ORDER:
		if not present.has(tab_id):
			continue
		var button := _icon_button(str(TAB_LABELS.get(tab_id, tab_id)), str(TAB_ICONS.get(tab_id, "grid")), Vector2(0, 38))
		# Each category has its accent: a coloured underline always, and a coloured frame when selected.
		var accent: Color = UiTheme.CATEGORY_COLORS.get(tab_id, UiTheme.ACCENT)
		var normal := UiTheme.box(Color(0.08, 0.14, 0.25, 0.92), Color(UiTheme.BORDER, 0.6), 8, 1, 7)
		normal.border_width_bottom = 3
		normal.border_color = Color(accent, 0.55)
		button.add_theme_stylebox_override("normal", normal)
		var selected := UiTheme.box(Color(accent.darkened(0.55), 0.95), accent, 8, 2, 7)
		selected.border_width_bottom = 3
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = tab_id == _current_tab
		button.pressed.connect(func() -> void:
			if tab_id == _current_tab and not collapsed:
				set_collapsed(true)
			else:
				show_tab(tab_id))
		_tabs.add_child(button)
		_tab_buttons[tab_id] = button
	var was_collapsed := collapsed
	show_tab(_current_tab)
	set_collapsed(was_collapsed)


func set_collapsed(value: bool) -> void:
	collapsed = value
	if _scroll != null:
		_scroll.visible = not value
	for id in _tab_buttons:
		(_tab_buttons[id] as Button).set_pressed_no_signal(not value and id == _current_tab)


func show_tab(tab_id: String) -> void:
	_current_tab = tab_id
	set_collapsed(false)
	if _tab_buttons.has(tab_id):
		(_tab_buttons[tab_id] as Button).set_pressed_no_signal(true)
	if _sim == null:
		return
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	if tab_id == "basic":
		_add_card("floor", "floor", "床", "ドラッグで範囲指定", "basic", false, "")
		var transports: Array = []
		for definition in _sim.definitions.values():
			if str(definition.lifecycleKind) == "transport":
				transports.append(definition)
		transports.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.id) < str(b.id))
		for definition in transports:
			_add_card("transport", str(definition.id), str(definition.get("name", definition.id)), _cost_text(definition), "transport", false, "")
		for definition in _sorted_facilities():
			if str(definition.id) in ["office", "cafe", "apartment"]:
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
	var key := "%s:%s" % [kind, id]
	var selected := _selected_key == key
	var accent: Color = UiTheme.CATEGORY_COLORS.get(color_key, UiTheme.ACCENT)
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.disabled = locked
	card.tooltip_text = lock_text if locked else Locale.translate_text(title)
	card.clip_contents = true
	var edge := Color("#F2C96B") if selected else Color(accent, 0.85)
	var normal := UiTheme.box(Color(0.05, 0.09, 0.16, 1.0), edge, 10, 3 if selected else 1, 0)
	if selected:
		normal.shadow_color = Color(1.0, 0.8, 0.35, 0.45)
		normal.shadow_size = 8
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", UiTheme.box(Color(0.05, 0.09, 0.16, 1.0), Color("#FFFFFF"), 10, 2, 0))
	card.add_theme_stylebox_override("pressed", UiTheme.box(Color(0.05, 0.09, 0.16, 1.0), Color("#F2C96B"), 10, 3, 0))
	card.add_theme_stylebox_override("disabled", UiTheme.box(Color(0.05, 0.08, 0.12, 1.0), Color(UiTheme.BORDER, 0.5), 10, 1, 0))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var picture := TextureRect.new()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_left = 2
	picture.offset_top = 2
	picture.offset_right = -2
	picture.offset_bottom = -2
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var picture_path := CARD_DIR % id
	if ResourceLoader.exists(picture_path):
		picture.texture = load(picture_path)
	picture.modulate = Color(0.45, 0.45, 0.5) if locked else Color.WHITE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(picture)
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(accent.darkened(0.6), 0.0))
	gradient.set_color(1, Color(accent.darkened(0.7), 0.95))
	gradient.add_point(0.45, Color(accent.darkened(0.6), 0.1))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	shade.texture = gradient_texture
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 6
	stack.offset_right = -6
	stack.offset_bottom = -4
	stack.alignment = BoxContainer.ALIGNMENT_END
	stack.add_theme_constant_override("separation", 0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stack)
	stack.add_child(_card_label(Locale.translate_text(title), 16, Color.WHITE))
	stack.add_child(_card_label(lock_text if locked else Locale.translate_text(detail), 14, UiTheme.WARNING if locked else Color("#E6EEF6")))
	card.pressed.connect(func() -> void:
		_selected_key = key
		_rebuild_keep_state.call_deferred()  # rebuild after this button's signal finishes
		pick.emit(kind, id))
	_cards.add_child(card)


func _card_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _rebuild_keep_state() -> void:
	var was_collapsed := collapsed
	show_tab(_current_tab)
	set_collapsed(was_collapsed)


## Called by main.gd when the active tool changes elsewhere (e.g. Esc → select) to clear highlights.
func clear_selection() -> void:
	if _selected_key.is_empty():
		return
	_selected_key = ""
	var was_collapsed := collapsed
	show_tab(_current_tab)
	set_collapsed(was_collapsed)


## Select a card by kind/id from code (the guide's "やってみる"); switches tab when needed.
func highlight(kind: String, id: String, tab_id: String) -> void:
	_selected_key = "%s:%s" % [kind, id] if not kind.is_empty() else ""
	show_tab(tab_id)
