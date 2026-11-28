extends VBoxContainer
## Left-column assistant card (mockup: アシスタント + 経営目標). Read-only view of Game.sim.
## The speech bubble shows the latest notification of the current day, or a hint derived from live state.
## The goal list is the next-rank promotion check in economy_system._evaluate_rank (population per rank,
## satisfaction >= 70, operating profit >= 0, severe waits <= 15 %, utilities >= 90 %, 2+ revenue categories,
## three consecutive days). Nothing here is a mockup value; missing data shows "—".

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const BUST_PATH := "res://assets/characters/koharu_rikka/title_present.png"

var _bubble: Label
var _goals_box: PanelContainer
var _goals_title: Label
var _goal_rows: VBoxContainer
var _streak_label: Label
var _last_key := ""
## Compact: a small chip floating over the world (portrait + two-line bubble). Clicking it shows the
## rank goals. Set by main.gd before the node enters the tree.
var compact := false
var _goals_open := false
var _notices: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_GLASS, Color(UiTheme.BORDER, 0.9), 14, 1, 8))
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var bust := TextureRect.new()
	bust.custom_minimum_size = Vector2(52, 58) if compact else Vector2(92, 104)
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(BUST_PATH):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(BUST_PATH)
		atlas.region = Rect2(150, 40, 620, 700)
		bust.texture = atlas
	row.add_child(bust)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	row.add_child(column)
	var caption := Label.new()
	caption.text = Locale.translate_text("アシスタント")
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", UiTheme.GOLD)
	column.add_child(caption)
	var bubble_box := PanelContainer.new()
	bubble_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_RAISED, Color("#cfe0ef"), 12, 1, 8))
	bubble_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(bubble_box)
	_bubble = Label.new()
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.add_theme_font_size_override("font_size", 14)
	_bubble.add_theme_color_override("font_color", UiTheme.TEXT)
	_bubble.custom_minimum_size.x = 150
	if compact:
		custom_minimum_size.x = 360
		_bubble.max_lines_visible = 2
		_bubble.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.text = Locale.translate_text("アシスタント（クリックで目標）")
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_goals_open = not _goals_open
				_last_key = ""
				refresh())
	bubble_box.add_child(_bubble)
	# Notice list: the latest notifications of today in one place (✓ / ! / i), replacing repeated toasts.
	_notices = VBoxContainer.new()
	_notices.add_theme_constant_override("separation", 2)
	add_child(_notices)
	_goals_box = PanelContainer.new()
	_goals_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_GLASS, Color(UiTheme.BORDER, 0.9), 14, 1, 10))
	add_child(_goals_box)
	var goals_column := VBoxContainer.new()
	goals_column.add_theme_constant_override("separation", 4)
	_goals_box.add_child(goals_column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	goals_column.add_child(header)
	header.add_child(Icons.new("target", UiTheme.GOLD, 20.0))
	_goals_title = Label.new()
	_goals_title.add_theme_font_size_override("font_size", 16)
	header.add_child(_goals_title)
	_goal_rows = VBoxContainer.new()
	_goal_rows.add_theme_constant_override("separation", 2)
	goals_column.add_child(_goal_rows)
	_streak_label = Label.new()
	_streak_label.add_theme_font_size_override("font_size", 14)
	_streak_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_streak_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goals_column.add_child(_streak_label)


func refresh() -> void:
	var sim = Game.sim
	if sim == null or _bubble == null:
		return
	var report: Dictionary = sim.reports[-1] if not sim.reports.is_empty() else {}
	var key := "%d|%d|%d|%d|%d" % [sim.notifications.size(), sim.reports.size(), sim.population(), int(sim.rank), sim.facilities.size()]
	if key == _last_key:
		return
	_last_key = key
	_bubble.text = _message(sim)
	_refresh_notices(sim)
	var show_goals: bool = int(sim.rank) < int(sim.MAX_RANK) and not bool(sim.sandbox) and (_goals_open or not compact)
	_goals_box.visible = show_goals
	if not show_goals:
		return
	var next_rank: int = int(sim.rank) + 1
	var population_needed: int = int(sim.RANK_POPULATION[next_rank])
	var categories_needed := 2 if next_rank <= 3 else 3
	_goals_title.text = Locale.translate_text("ランク%dへの条件（3日連続）") % next_rank
	for child in _goal_rows.get_children():
		child.queue_free()
	var waits := int(report.get("waits", 0))
	var severe := float(report.get("severeWaits", 0)) / float(waits) if waits > 0 else 0.0
	var has_report := not report.is_empty()
	_goal_row_text(Locale.translate_text("人口 %d人以上（%d/%d）") % [population_needed, sim.population(), population_needed], sim.population() >= population_needed)
	_goal_row("満足度 70以上（%s）" % (str(int(float(report.satisfaction))) if has_report else "—"), has_report and float(report.satisfaction) >= 70.0)
	_goal_row("営業利益 黒字（%s）" % (_yen(int(report.operatingProfit)) if has_report else "—"), has_report and int(report.operatingProfit) >= 0)
	_goal_row("深刻な待ち 15%%以下（%s）" % ("%d%%" % roundi(severe * 100.0) if has_report else "—"), has_report and severe <= 0.15)
	_goal_row("電力・水道 90%%以上（%s）" % ("%d%%" % roundi(float(report.utilityRatio) * 100.0) if has_report else "—"), has_report and float(report.utilityRatio) >= 0.9)
	_goal_row_text(Locale.translate_text("収益カテゴリ %d種類以上（%s）") % [categories_needed, str(int(report.revenueCategories)) if has_report else "—"], has_report and int(report.revenueCategories) >= categories_needed)
	_streak_label.text = Locale.translate_text("達成日数 %d/3日（前日の日報で判定）") % int(sim.rank_streak)


## Already-translated text (the format string is translated before the numbers go in).
func _goal_row_text(text: String, done: bool) -> void:
	_goal_row(text, done)


func _goal_row(text: String, done: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(Icons.new("check" if done else "grid", UiTheme.SUCCESS if done else Color(UiTheme.MUTED, 0.7), 16.0))
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UiTheme.SUCCESS if done else UiTheme.TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_goal_rows.add_child(row)


func _message(sim) -> String:
	var today: int = sim.day_number()
	# Compact chip: notifications are listed under the bubble, so the bubble itself gives advice only.
	for index in range(sim.notifications.size() - 1 if not compact else -1, -1, -1):
		var entry: Dictionary = sim.notifications[index]
		# ASSET_PLACEHOLDER is a developer-facing registry notice; the art view draws interiors anyway.
		if str(entry.get("code", "")) == "ASSET_PLACEHOLDER":
			continue
		# Warnings already appear once in the alert toast; the assistant gives advice instead of repeating them.
		if str(entry.get("severity", "")) in ["warning", "serious"]:
			continue
		if int(entry.get("day", -1)) == today and not str(entry.get("text", "")).is_empty():
			return Locale.translate_text(str(entry.text))
	var vacant := []
	for facility in sim.facilities.values():
		if str(facility.state) == "Vacant":
			vacant.append(facility)
	if not vacant.is_empty():
		var facility: Dictionary = vacant[0]
		var name := str(sim.definitions[str(facility.definitionId)].get("name", "施設"))
		return Locale.translate_text("%dFの%sが空室です。入居者が決まるまで賃料は入りません。") % [int(facility.floor), Locale.translate_text(name)]
	if sim.facilities.is_empty():
		return Locale.translate_text("まずは床を広げて、オフィスやカフェを建てましょう。")
	return Locale.translate_text("ビルは順調です。混雑や満足度をチェックしていきましょう。")


static func _yen(value: int) -> String:
	var sign := "-" if value < 0 else "+"
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return sign + "¥" + digits + out


func _refresh_notices(sim) -> void:
	for child in _notices.get_children():
		child.queue_free()
	var today: int = sim.day_number()
	var shown := 0
	var seen := {}
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.pill(UiTheme.PANEL_GLASS, 14, 10.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	box.add_child(column)
	var header := Label.new()
	header.text = Locale.translate_text("お知らせ")
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", UiTheme.ACCENT_DARK)
	column.add_child(header)
	for index in range(sim.notifications.size() - 1, -1, -1):
		var entry: Dictionary = sim.notifications[index]
		if int(entry.get("day", -1)) < today - 1 or str(entry.get("code", "")) == "ASSET_PLACEHOLDER":
			continue
		# One line per issue: repeated notices about the same thing show only the newest.
		var key := "%s|%s" % [str(entry.get("code", "")), str(entry.get("targetKey", entry.get("target", "")))]
		if seen.has(key):
			continue
		seen[key] = true
		var severity := str(entry.get("severity", "info"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var mark := Label.new()
		mark.text = "!" if severity in ["warning", "serious"] else "i"
		mark.custom_minimum_size = Vector2(20, 20)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", 14)
		mark.add_theme_color_override("font_color", Color.WHITE)
		var color := UiTheme.DANGER if severity == "serious" else (UiTheme.WARNING if severity == "warning" else UiTheme.ACCENT)
		mark.add_theme_stylebox_override("normal", UiTheme.box(color, Color(0, 0, 0, 0), 10, 0, 0))
		row.add_child(mark)
		var text := Label.new()
		text.text = Locale.translate_text(str(entry.get("text", "")))
		text.add_theme_font_size_override("font_size", 14)
		text.add_theme_color_override("font_color", UiTheme.TEXT)
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.clip_text = true
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.tooltip_text = text.text
		text.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(text)
		column.add_child(row)
		shown += 1
		if shown >= 3:
			break
	if shown > 0:
		_notices.add_child(box)
