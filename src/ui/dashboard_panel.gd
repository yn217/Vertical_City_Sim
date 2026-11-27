extends PanelContainer
## "経営ダッシュボード" overlay. KPIs follow SCREEN_FLOW_SPEC 6 (資金・当日売上・当日営業利益・恒常人口・
## 館内人数・ランク); the daily chart shows closed reports only and draws missing days as gaps, not zero.
## Read-only: every value comes from Game.sim, nothing here submits commands.

signal closed
signal open_details(tab_index: int)
signal open_report(day: int)
signal open_traffic
signal pick_build(kind: String, id: String)

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const DAY_TAB := 4

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _kpi: Dictionary = {}
var _chart: ProfitChart
var _range_buttons: Array[Button] = []
var _ranking: VBoxContainer
var _hints: VBoxContainer
var _income_rows: VBoxContainer
var _tenant_rows: VBoxContainer
var _rating_rows: VBoxContainer
var _report_rows: VBoxContainer
var _shown_key := ""


func _ready() -> void:
	var style := UiTheme.box(Color(0.04, 0.08, 0.16, 0.96), Color(UiTheme.GOLD, 0.85), 16, 2, 14)
	style.shadow_color = Color(UiTheme.GOLD, 0.22)
	style.shadow_size = 10
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(Icons.new("chart", UiTheme.ACCENT, 40.0))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_label("経営ダッシュボード", 22, Color.WHITE))
	titles.add_child(_label("タワーの経営状況を確認し、成長の方針を決めましょう。", 14, UiTheme.MUTED))
	header.add_child(titles)
	var details := Button.new()
	details.text = Locale.translate_text("詳細データ")
	details.custom_minimum_size = Vector2(96, 36)
	details.tooltip_text = Locale.translate_text("施設別の収支・設備・交通分析・通知履歴")
	details.pressed.connect(func() -> void: open_details.emit(0))
	header.add_child(details)
	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.custom_minimum_size = Vector2(36, 36)
	close.add_theme_font_size_override("font_size", 22)
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	header.add_child(close)
	column.add_child(header)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	for spec in [["経営", "chart"], ["収支", "coins"], ["テナント", "office"], ["評価", "star"], ["日次レポート", "calendar"]]:
		var button := _tab_button(str(spec[0]), str(spec[1]))
		var index := _tabs.size()
		button.pressed.connect(func() -> void: show_tab(index))
		tab_row.add_child(button)
		_tabs.append(button)
	column.add_child(tab_row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	_pages.append(_build_overview())
	_pages.append(_build_list_page("前日の収支内訳（締め済みレポート）", "_income_rows"))
	_pages.append(_build_list_page("テナント・施設の状況", "_tenant_rows"))
	_pages.append(_build_list_page("施設評価（直近3日の実サンプル平均）", "_rating_rows"))
	_pages.append(_build_list_page("日次レポート（選ぶと「本日のビル便り」を表示）", "_report_rows"))
	for page in _pages:
		stack.add_child(page)
	show_tab(0)


func show_tab(index: int) -> void:
	for i in _tabs.size():
		_tabs[i].button_pressed = i == index
		_pages[i].visible = i == index
	_shown_key = ""
	refresh()


func current_tab() -> int:
	for i in _tabs.size():
		if _tabs[i].button_pressed:
			return i
	return 0


## Rebuilds only when the underlying values change (day, minute, report count).
func refresh() -> void:
	var sim = Game.sim
	if sim == null or not visible:
		return
	var key := "%d|%d|%d|%d|%d" % [current_tab(), sim.minute_of_day(), sim.reports.size(), sim.revision, _chart.days if _chart else 0]
	if key == _shown_key:
		return
	_shown_key = key
	_refresh_kpis(sim)
	match current_tab():
		0:
			_chart.reports = sim.reports.duplicate()
			_chart.queue_redraw()
			_refresh_ranking(sim, _ranking, 5)
			_refresh_hints(sim)
		1: _refresh_income(sim)
		2: _refresh_tenants(sim)
		3: _refresh_ranking(sim, _rating_rows, 50)
		4: _refresh_reports(sim)


# ------------------------------------------------------------------ overview

func _build_overview() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	var kpis := HFlowContainer.new()
	kpis.add_theme_constant_override("h_separation", 8)
	kpis.add_theme_constant_override("v_separation", 8)
	for spec in [["資金", "coins"], ["当日売上", "bag"], ["当日営業利益", "chart"], ["恒常人口", "people"], ["館内人数", "house"], ["ランク", "star"]]:
		kpis.add_child(_kpi_card(str(spec[0]), str(spec[1])))
	page.add_child(kpis)
	var middle := HFlowContainer.new()
	middle.add_theme_constant_override("h_separation", 10)
	middle.add_theme_constant_override("v_separation", 10)
	var chart_box := _card()
	chart_box.custom_minimum_size = Vector2(430, 220)
	chart_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chart_column := VBoxContainer.new()
	var chart_header := HBoxContainer.new()
	chart_header.add_child(Icons.new("chart", UiTheme.ACCENT, 24.0))
	var chart_title := _label("日次営業利益の推移", 17, Color.WHITE)
	chart_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_header.add_child(chart_title)
	for days in [7, 30]:
		var button := Button.new()
		button.toggle_mode = true
		button.text = Locale.translate_text("%d日") % days
		button.custom_minimum_size = Vector2(52, 30)
		button.add_theme_stylebox_override("pressed", UiTheme.box(Color("#155f80"), UiTheme.SELECTION, 8, 1, 4))
		var value: int = days
		button.pressed.connect(func() -> void: _set_range(value))
		chart_header.add_child(button)
		_range_buttons.append(button)
	chart_column.add_child(chart_header)
	_chart = ProfitChart.new()
	_chart.custom_minimum_size = Vector2(400, 160)
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart_column.add_child(_chart)
	chart_box.add_child(chart_column)
	middle.add_child(chart_box)
	var ranking_box := _card()
	ranking_box.custom_minimum_size = Vector2(300, 220)
	ranking_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ranking_column := VBoxContainer.new()
	ranking_column.add_theme_constant_override("separation", 6)
	var ranking_header := HBoxContainer.new()
	ranking_header.add_child(Icons.new("star", UiTheme.GOLD, 24.0))
	ranking_header.add_child(_label("施設評価ランキング", 17, Color.WHITE))
	ranking_column.add_child(ranking_header)
	_ranking = VBoxContainer.new()
	_ranking.add_theme_constant_override("separation", 4)
	ranking_column.add_child(_ranking)
	ranking_box.add_child(ranking_column)
	middle.add_child(ranking_box)
	page.add_child(middle)
	var hint_box := _card()
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 14)
	var hint_intro := VBoxContainer.new()
	hint_intro.custom_minimum_size.x = 170
	var hint_title := HBoxContainer.new()
	hint_title.add_child(Icons.new("target", UiTheme.GOLD, 26.0))
	hint_title.add_child(_label("改善のヒント", 18, Color("#F6DFA0")))
	hint_intro.add_child(hint_title)
	var hint_lead := _label("今の状況から、次の一手を提案します。", 14, UiTheme.MUTED)
	hint_lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_intro.add_child(hint_lead)
	hint_row.add_child(hint_intro)
	_hints = VBoxContainer.new()
	_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints.add_theme_constant_override("separation", 4)
	hint_row.add_child(_hints)
	hint_box.add_child(hint_row)
	page.add_child(hint_box)
	_set_range(7)
	return page


func _set_range(days: int) -> void:
	_chart.days = days
	for button in _range_buttons:
		button.button_pressed = button.text == Locale.translate_text("%d日") % days
	_chart.queue_redraw()
	_shown_key = ""


func _kpi_card(caption: String, icon: String) -> PanelContainer:
	var card := _card()
	card.custom_minimum_size = Vector2(140, 80)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.add_child(Icons.new(icon, Color("#BFE6FA"), 20.0))
	head.add_child(_label(caption, 14, UiTheme.MUTED))
	column.add_child(head)
	var value := _label("—", 20, Color.WHITE)
	column.add_child(value)
	var sub := _label("", 14, UiTheme.MUTED)
	column.add_child(sub)
	card.add_child(column)
	_kpi[caption] = [value, sub]
	return card


func _refresh_kpis(sim) -> void:
	var report: Dictionary = sim.day_report
	var last: Dictionary = sim.reports[-1] if not sim.reports.is_empty() else {}
	var profit_today: int = sim.economy.operating_profit(report)
	_set_kpi("資金", "¥" + _yen(int(sim.cash)), "")
	_set_kpi("当日売上", "¥" + _yen(int(report.get("sales", 0)) + int(report.get("rent", 0))), Locale.translate_text("来客 %d人") % int(report.get("customers", 0)))
	var profit_sub := Locale.translate_text("前日 —")
	if not last.is_empty():
		profit_sub = Locale.translate_text("前日 %s") % _signed_yen(int(last.get("operatingProfit", 0)))
	_set_kpi("当日営業利益", _signed_yen(profit_today), profit_sub, UiTheme.SUCCESS if profit_today >= 0 else UiTheme.DANGER)
	var population_sub := ""
	if not last.is_empty():
		population_sub = Locale.translate_text("前日締め %d人") % int(last.get("population", 0))
	_set_kpi("恒常人口", Locale.translate_text("%d人") % sim.population(), population_sub)
	_set_kpi("館内人数", Locale.translate_text("%d人") % sim.people_in_building(), Locale.translate_text("混雑度 %d%%") % roundi(sim.economy.crowding_percent()))
	_set_kpi("ランク", "★ %d" % int(sim.rank), Locale.translate_text("昇格条件 連続 %d/3日") % int(sim.rank_streak) if int(sim.rank) < 2 else "")


func _set_kpi(caption: String, value: String, sub: String, color: Color = Color.WHITE) -> void:
	var pair: Array = _kpi[caption]
	pair[0].text = value
	pair[0].add_theme_color_override("font_color", color)
	pair[1].text = sub


func _refresh_ranking(sim, container: VBoxContainer, limit: int) -> void:
	_clear(container)
	var entries: Array = []
	for facility in sim.facilities.values():
		if str(facility.state) != "Operating" or facility.samples.is_empty():
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		entries.append({"name": str(definition.get("name", definition.id)), "floor": int(facility.floor), "rating": sim.economy.rating(facility), "category": str(definition.category)})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.rating) > float(b.rating))
	if entries.is_empty():
		var empty := _label("評価サンプルはまだありません。施設が営業して来客があると表示されます。", 14, UiTheme.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		container.add_child(empty)
		return
	for index in mini(limit, entries.size()):
		var entry: Dictionary = entries[index]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var place := _label(str(index + 1), 15, UiTheme.GOLD if index < 3 else UiTheme.MUTED)
		place.custom_minimum_size.x = 22
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(place)
		row.add_child(Icons.new(_category_icon(str(entry.category)), Color("#CFEAF8"), 20.0))
		var name := _label("%s（%dF）" % [Locale.translate_text(str(entry.name)), int(entry.floor)], 14, Color.WHITE)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		row.add_child(name)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(90, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value = float(entry.rating)
		bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.GOLD if index < 3 else UiTheme.ACCENT, Color(0, 0, 0, 0), 4, 0, 0))
		bar.add_theme_stylebox_override("background", UiTheme.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 4, 0, 0))
		row.add_child(bar)
		var score := _label("%d" % roundi(float(entry.rating)), 15, Color.WHITE)
		score.custom_minimum_size.x = 30
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(score)
		container.add_child(row)


## Rule-based suggestions from real state. Each maps to a rank condition or a visible problem.
func _refresh_hints(sim) -> void:
	_clear(_hints)
	var last: Dictionary = sim.reports[-1] if not sim.reports.is_empty() else {}
	var hints: Array = []
	var operating := 0
	for facility in sim.facilities.values():
		if str(facility.state) == "Operating":
			operating += 1
	if sim.economy.revenue_categories() < 2:
		hints.append(["office", "収益カテゴリを2種類以上に", "オフィスと飲食など、異なる種類の施設を営業させるとランク条件を満たせます。", "build", "office"])
	if not last.is_empty():
		var waits := int(last.get("waits", 0))
		var severe := 0.0 if waits == 0 else float(last.get("severeWaits", 0)) / waits
		if severe > 0.15 or float(last.get("avgWaitSec", -1.0)) >= 60.0:
			hints.append(["elevator", "EVの待ち時間を短縮", "停止階を見直すか、EVを増設しましょう。深刻待ち %d%%・平均 %d秒。" % [roundi(severe * 100.0), roundi(maxf(0.0, float(last.get("avgWaitSec", 0.0))))], "traffic", ""])
		if int(last.get("operatingProfit", 0)) < 0:
			hints.append(["coins", "赤字の原因を確認", "前日は %s でした。施設別の収支で空室・原価・設備費を確認しましょう。" % _signed_yen(int(last.operatingProfit)), "details", ""])
		if float(last.get("utilityRatio", 1.0)) < 0.9:
			hints.append(["power", "設備の供給を増やす", "電力・水の供給率が %d%% です。設備タブから発電・給水設備を追加しましょう。" % roundi(float(last.utilityRatio) * 100.0), "build", "power"])
		if float(last.get("satisfaction", 70.0)) < 70.0:
			hints.append(["star", "満足度を70以上に", "前日の全館満足度は %d です。混雑と待ち時間を減らすと上がります。" % roundi(float(last.satisfaction)), "traffic", ""])
	if sim.population() < 50 and int(sim.rank) < 2:
		hints.append(["people", "恒常人口を50人以上に", "オフィスや住宅に入居者が入ると恒常人口が増えます（現在 %d人）。" % sim.population(), "build", "apartment"])
	if operating == 0:
		hints.push_front(["hammer", "施設を建てて営業を始める", "床を作り、施設を置いて、階段かEVで入口とつなぎましょう。", "build", "office"])
	if hints.is_empty():
		hints.append(["check", "順調です", "ランク条件を満たし続けると、3日連続で昇格します。", "", ""])
	for index in mini(3, hints.size()):
		var hint: Array = hints[index]
		var button := Button.new()
		button.flat = true
		button.custom_minimum_size.y = 46
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		var number := _label(str(index + 1), 16, Color.WHITE)
		number.custom_minimum_size = Vector2(28, 28)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_stylebox_override("normal", UiTheme.box(Color("#0f6d78"), Color("#6fe0e8"), 14, 1, 0))
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(number)
		var glyph := Icons.new(str(hint[0]), Color("#CFEAF8"), 26.0)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(glyph)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(_label(str(hint[1]), 15, Color.WHITE))
		var detail := _label(str(hint[2]), 14, UiTheme.MUTED)
		detail.clip_text = true
		text.add_child(detail)
		row.add_child(text)
		if not str(hint[3]).is_empty():
			row.add_child(_label("›", 20, UiTheme.MUTED))
		button.add_child(row)
		var action := str(hint[3])
		var target := str(hint[4])
		button.pressed.connect(func() -> void: _run_hint(action, target))
		_hints.add_child(button)


func _run_hint(action: String, target: String) -> void:
	match action:
		"build":
			pick_build.emit("facility", target)
		"traffic":
			open_traffic.emit()
		"details":
			open_details.emit(0)


# ------------------------------------------------------------------ list pages

func _build_list_page(caption: String, property: String) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.add_child(_label(caption, 16, Color("#F6DFA0")))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	page.add_child(rows)
	set(property, rows)
	return page


func _refresh_income(sim) -> void:
	_clear(_income_rows)
	if sim.reports.is_empty():
		_income_rows.add_child(_label("まだ締め済みの日がありません。0:00に1日分が締められます。", 14, UiTheme.MUTED))
		return
	var last: Dictionary = sim.reports[-1]
	_income_rows.add_child(_label("Day %d" % int(last.day), 15, Color.WHITE))
	var items := [["売上", int(last.sales)], ["賃料", int(last.rent)], ["変動費", int(last.variableCost)], ["固定費", int(last.fixedCost)], ["建設費（営業利益に含めない）", int(last.construction)], ["解約", int(last.termination)]]
	var scale := 1
	for item in items:
		scale = maxi(scale, absi(int(item[1])))
	for item in items:
		_income_rows.add_child(_bar_row(str(item[0]), int(item[1]), scale))
	var profit := int(last.get("operatingProfit", 0))
	var total := _label(Locale.translate_text("営業利益 %s") % _signed_yen(profit), 18, UiTheme.SUCCESS if profit >= 0 else UiTheme.DANGER)
	_income_rows.add_child(total)


func _bar_row(caption: String, amount: int, scale: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := _label(caption, 14, UiTheme.MUTED)
	name.custom_minimum_size.x = 230
	row.add_child(name)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 10
	bar.max_value = scale
	bar.value = absi(amount)
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.SUCCESS if amount >= 0 else UiTheme.DANGER, Color(0, 0, 0, 0), 4, 0, 0))
	bar.add_theme_stylebox_override("background", UiTheme.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 4, 0, 0))
	row.add_child(bar)
	var value := _label(_signed_yen(amount), 14, Color.WHITE)
	value.custom_minimum_size.x = 150
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return row


func _refresh_tenants(sim) -> void:
	_clear(_tenant_rows)
	var ids: Array = sim.facilities.keys()
	ids.sort_custom(func(a, b) -> bool:
		var fa: Dictionary = sim.facilities[a]
		var fb: Dictionary = sim.facilities[b]
		return int(fa.floor) > int(fb.floor) or (int(fa.floor) == int(fb.floor) and int(fa.x) < int(fb.x)))
	if ids.is_empty():
		_tenant_rows.add_child(_label("まだ施設がありません。", 14, UiTheme.MUTED))
		return
	var states := {"Constructing": "工事中", "BlockedAccess": "接続待ち", "Vacant": "空室", "Operating": "営業中", "Closing": "処理中", "Closed": "休業中"}
	for id in ids:
		var facility: Dictionary = sim.facilities[id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(Icons.new(_category_icon(str(definition.category)), Color("#CFEAF8"), 20.0))
		var name := _label("%dF  %s" % [int(facility.floor), Locale.translate_text(str(definition.get("name", definition.id)))], 14, Color.WHITE)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var state := str(facility.state)
		var color := UiTheme.SUCCESS if state == "Operating" else UiTheme.WARNING if state in ["Vacant", "BlockedAccess"] else UiTheme.MUTED
		row.add_child(_label(str(states.get(state, state)), 14, color))
		var contract := Locale.translate_text("契約中") if int(facility.get("contractId", 0)) != 0 else "—"
		var contract_label := _label(contract, 14, UiTheme.MUTED)
		contract_label.custom_minimum_size.x = 64
		row.add_child(contract_label)
		var rating := "—" if facility.samples.is_empty() else "%d" % roundi(sim.economy.rating(facility))
		var rating_label := _label(Locale.translate_text("評価 %s") % rating, 14, Color.WHITE)
		rating_label.custom_minimum_size.x = 72
		row.add_child(rating_label)
		_tenant_rows.add_child(row)


func _refresh_reports(sim) -> void:
	_clear(_report_rows)
	if sim.reports.is_empty():
		_report_rows.add_child(_label("まだ締め済みの日がありません。", 14, UiTheme.MUTED))
		return
	for index in range(sim.reports.size() - 1, -1, -1):
		var report: Dictionary = sim.reports[index]
		var profit := int(report.get("operatingProfit", 0))
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40
		var wait := float(report.get("avgWaitSec", -1.0))
		button.text = Locale.translate_text("Day %d    営業利益 %s    来客 %d人    人口 %d人    平均待ち %s") % [
			int(report.day), _signed_yen(profit), int(report.get("customers", 0)), int(report.get("population", 0)),
			"—" if wait < 0.0 else Locale.translate_text("%d秒") % roundi(wait),
		]
		button.add_theme_color_override("font_color", Color.WHITE)
		var day := int(report.day)
		button.pressed.connect(func() -> void: open_report.emit(day))
		_report_rows.add_child(button)


# ------------------------------------------------------------------ helpers

func _category_icon(category: String) -> String:
	return str({"office": "office", "food": "food", "retail": "bag", "residential": "house", "hotel": "bed", "public": "public", "service": "service", "utility": "power", "management": "gear"}.get(category, "layers"))


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.13, 0.24, 0.92), Color(UiTheme.BORDER, 0.85), 12, 1, 10))
	return card


func _tab_button(text: String, icon: String) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.text = "       " + Locale.translate_text(text)
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_stylebox_override("normal", UiTheme.box(Color(0.08, 0.14, 0.25, 0.9), Color(UiTheme.BORDER, 0.7), 10, 1, 6))
	button.add_theme_stylebox_override("hover", UiTheme.box(Color(0.1, 0.2, 0.32, 0.95), Color(UiTheme.ACCENT, 0.8), 10, 1, 6))
	button.add_theme_stylebox_override("pressed", UiTheme.box(Color("#0f5f73"), Color("#7FE7F0"), 10, 2, 6))
	button.add_theme_stylebox_override("hover_pressed", UiTheme.box(Color("#0f5f73"), Color("#7FE7F0"), 10, 2, 6))
	var glyph := Icons.new(icon, Color("#CFEAF8"), 20.0)
	glyph.position = Vector2(14, 11)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glyph)
	return button


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


static func _yen(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


static func _signed_yen(value: int) -> String:
	return ("+" if value > 0 else "-" if value < 0 else "") + "¥" + _yen(absi(value))


## Bars + line of closed-day operating profit. Days with no closed report are drawn as gaps.
class ProfitChart extends Control:
	var reports: Array = []
	var days := 7

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var left := 72.0
		var bottom := size.y - 24.0
		var plot := Rect2(left, 10.0, size.x - left - 10.0, bottom - 10.0)
		var by_day := {}
		var last_day := 0
		for report in reports:
			by_day[int(report.day)] = int(report.get("operatingProfit", 0))
			last_day = maxi(last_day, int(report.day))
		if by_day.is_empty():
			draw_string(font, Vector2(left, plot.get_center().y), Locale.translate_text("締め済みの日がまだありません（0:00に1日分を記録）"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#A8BBCB"))
			return
		var first_day := maxi(1, last_day - days + 1)
		var high := 0
		var low := 0
		for day in range(first_day, last_day + 1):
			if by_day.has(day):
				high = maxi(high, int(by_day[day]))
				low = mini(low, int(by_day[day]))
		if high == low:
			high = low + 1
		var span := float(high - low)
		var zero_y := plot.end.y - (0.0 - low) / span * plot.size.y
		for step in 5:
			var value := low + span * step / 4.0
			var y := plot.end.y - plot.size.y * step / 4.0
			draw_line(Vector2(left, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.08), 1.0)
			draw_string(font, Vector2(0, y + 5), _short_yen(value), HORIZONTAL_ALIGNMENT_RIGHT, left - 8.0, 12, Color("#A8BBCB"))
		draw_line(Vector2(left, zero_y), Vector2(plot.end.x, zero_y), Color(1, 1, 1, 0.35), 1.0)
		var count := last_day - first_day + 1
		var slot := plot.size.x / count
		var points := PackedVector2Array()
		var label_every := maxi(1, ceili(count / 8.0))
		for index in count:
			var day := first_day + index
			var cx := plot.position.x + slot * (index + 0.5)
			if index % label_every == 0 or day == last_day:
				draw_string(font, Vector2(cx - 30, size.y - 4), "Day %d" % day, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color("#A8BBCB"))
			if not by_day.has(day):
				draw_string(font, Vector2(cx - 10, zero_y - 4), "—", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color(1, 1, 1, 0.35))
				continue
			var value: int = by_day[day]
			var y := plot.end.y - (value - low) / span * plot.size.y
			var bar_w := minf(36.0, slot * 0.6)
			var color := Color("#3FC6D6") if value >= 0 else Color("#FF8582")
			var rect := Rect2(Vector2(cx - bar_w / 2.0, minf(y, zero_y)), Vector2(bar_w, absf(zero_y - y)))
			draw_rect(rect, Color(color, 0.55 if day != last_day else 0.9))
			draw_rect(Rect2(rect.position, Vector2(bar_w, 2)), color)
			points.append(Vector2(cx, y))
		if points.size() >= 2:
			draw_polyline(points, Color("#E8F6FF"), 2.0, true)
		for point in points:
			draw_circle(point, 3.5, Color.WHITE)
		if by_day.has(last_day):
			var tip := points[points.size() - 1]
			var text := ("+" if int(by_day[last_day]) > 0 else "") + "¥" + _comma(int(by_day[last_day]))
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			var box := Rect2(Vector2(clampf(tip.x - width / 2.0, left, size.x - width), maxf(0.0, tip.y - 32.0)), Vector2(width, 22))
			draw_rect(box, Color("#0b2a3c"))
			draw_rect(box, Color("#7FE7F0"), false, 1.0)
			draw_string(font, box.position + Vector2(8, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

	static func _comma(value: int) -> String:
		var digits := str(absi(value))
		var out := ""
		while digits.length() > 3:
			out = "," + digits.substr(digits.length() - 3) + out
			digits = digits.substr(0, digits.length() - 3)
		return ("-" if value < 0 else "") + digits + out

	static func _short_yen(value: float) -> String:
		if absf(value) >= 10_000.0:
			return Locale.translate_text("%s万") % _comma(roundi(value / 10_000.0))
		if absf(value) >= 1_000.0:
			return Locale.translate_text("%s万") % ("%.1f" % (value / 10_000.0))
		return _comma(roundi(value))
