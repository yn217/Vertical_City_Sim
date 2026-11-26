extends PanelContainer
## "本日のビル便り" (daily report). Built only from a closed entry of sim.reports and the notifications
## stamped inside that day, never from live state, so showing or skipping it cannot change the world.
## 明日に進む only closes the panel; it does not touch the speed.

signal closed
signal open_events
signal open_traffic

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const BUST_PATH := "res://assets/characters/koharu_rikka/title_present.png"
const BUST_FALLBACK := "res://assets/characters/koharu_rikka/standing_front_smile.png"
const DAY_MS := 86_400_000
const NOTABLE := ["RANK_UP", "FIRST_PROFIT", "FIRST_CONTRACT", "NEW_TENANT", "EVENT_STARTED", "TENANT_LEFT", "TENANT_NOTICE", "CONSTRUCTION_DONE", "ELEVATOR_DONE"]

var shown_day := 0
var _speech: Label
var _day_label: Label
var _cards: VBoxContainer


func _ready() -> void:
	var style := UiTheme.box(Color(0.04, 0.08, 0.16, 0.95), Color(UiTheme.GOLD, 0.85), 16, 2, 12)
	style.shadow_color = Color(UiTheme.GOLD, 0.25)
	style.shadow_size = 10
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var bust := TextureRect.new()
	bust.custom_minimum_size = Vector2(104, 112)
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(BUST_PATH):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(BUST_PATH)
		atlas.region = Rect2(40, 60, 900, 1000)
		bust.texture = atlas
	elif ResourceLoader.exists(BUST_FALLBACK):
		bust.texture = load(BUST_FALLBACK)
	top.add_child(bust)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	heading.add_child(Icons.new("book", UiTheme.GOLD, 30.0))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := _label("本日のビル便り", 22, Color("#F6DFA0"))
	titles.add_child(title)
	_day_label = _label("DAILY REPORT", 14, UiTheme.MUTED)
	titles.add_child(_day_label)
	heading.add_child(titles)
	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.custom_minimum_size = Vector2(32, 32)
	close.add_theme_font_size_override("font_size", 20)
	close.pressed.connect(_close)
	heading.add_child(close)
	right.add_child(heading)
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UiTheme.box(Color(0.08, 0.15, 0.27, 0.95), Color(UiTheme.ACCENT, 0.6), 14, 1, 10))
	_speech = _label("", 14, Color.WHITE)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.add_child(_speech)
	right.add_child(bubble)
	right.add_child(_label("六花（管理アシスタント）", 14, UiTheme.MUTED))
	top.add_child(right)
	column.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_cards = VBoxContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 6)
	scroll.add_child(_cards)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	var events := _button("イベントを見る", "star", UiTheme.ACCENT, func() -> void: open_events.emit())
	actions.add_child(events)
	var traffic := _button("混雑を確認", "people", UiTheme.ACCENT, func() -> void: open_traffic.emit())
	actions.add_child(traffic)
	var next := _button("明日に進む  »", "", UiTheme.GOLD, _close)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next.add_theme_font_size_override("font_size", 18)
	actions.add_child(next)
	column.add_child(actions)


## Fills the panel for a closed day. Returns false when that day is no longer in sim.reports.
func show_day(day: int) -> bool:
	var sim = Game.sim
	if sim == null:
		return false
	var index := -1
	for i in sim.reports.size():
		if int(sim.reports[i].day) == day:
			index = i
	if index < 0:
		return false
	shown_day = day
	var report: Dictionary = sim.reports[index]
	var previous: Dictionary = sim.reports[index - 1] if index > 0 and int(sim.reports[index - 1].day) == day - 1 else {}
	_day_label.text = "DAILY REPORT  ·  DAY %d" % day
	var profit := int(report.get("operatingProfit", 0))
	var revenue := int(report.get("sales", 0)) + int(report.get("rent", 0))
	var speech := ""
	if profit > 0:
		speech = "Day %d の締めです。営業利益は %s、黒字でした！ この調子で続けましょう。" % [day, _signed_yen(profit)]
	elif revenue > 0:
		speech = "Day %d の締めです。売上は ¥%s ありましたが、営業利益は %s でした。費用の内訳を確認しましょう。" % [day, _yen(revenue), _signed_yen(profit)]
	else:
		speech = "Day %d の締めです。まだ売上がありません。施設を営業させて、来客を呼び込みましょう。" % day
	_speech.text = Locale.translate_text(speech)
	_clear(_cards)
	_cards.add_child(_revenue_card(report, previous))
	_cards.add_child(_traffic_card(report))
	_cards.add_child(_news_card(sim, report, previous))
	visible = true
	return true


func _revenue_card(report: Dictionary, previous: Dictionary) -> Control:
	var revenue := int(report.get("sales", 0)) + int(report.get("rent", 0))
	var badge := "—"
	var badge_color := UiTheme.MUTED
	var title := "売上の記録"
	if not previous.is_empty():
		var before := int(previous.get("sales", 0)) + int(previous.get("rent", 0))
		if before > 0:
			var change := 100.0 * (revenue - before) / before
			badge = "%+.1f%%" % change
			badge_color = UiTheme.SUCCESS if change >= 0.0 else UiTheme.DANGER
			title = "売上アップ" if change > 0.0 else "売上ダウン" if change < 0.0 else "売上は横ばい"
	var detail := "売上 ¥%s（来客 %d人）・賃料 ¥%s。営業利益 %s。" % [
		_yen(int(report.get("sales", 0))), int(report.get("customers", 0)), _yen(int(report.get("rent", 0))), _signed_yen(int(report.get("operatingProfit", 0))),
	]
	return _card("cafe", "coins", title, detail, "前日比", badge, badge_color)


func _traffic_card(report: Dictionary) -> Control:
	var waits := int(report.get("waits", 0))
	var average := float(report.get("avgWaitSec", -1.0))
	var p95 := float(report.get("p95WaitSec", -1.0))
	if waits == 0 or average < 0.0:
		return _card("elevator_standard", "elevator", "EVの利用記録なし", "この日はEVの待ちが記録されませんでした。", "平均待ち", "—", UiTheme.MUTED)
	var severe := int(report.get("severeWaits", 0))
	var color := UiTheme.DANGER if average >= 100.0 else UiTheme.WARNING if average >= 60.0 else UiTheme.SUCCESS
	var title := "EVの待ち時間が長め" if average >= 60.0 or severe > 0 else "EVは順調に運行"
	var detail := "平均 %d秒・P95 %d秒。%d回の待ちのうち100秒以上の深刻待ちは %d回。" % [roundi(average), roundi(maxf(p95, 0.0)), waits, severe]
	return _card("elevator_standard", "elevator", title, detail, "平均待ち", Locale.translate_text("%d秒") % roundi(average), color)


func _news_card(sim, report: Dictionary, previous: Dictionary) -> Control:
	var day := int(report.day)
	var start := (day - 1) * DAY_MS
	var finish := day * DAY_MS
	var best: Dictionary = {}
	var best_rank := NOTABLE.size()
	for notification in sim.notifications:
		var at := int(notification.get("timeMs", -1))
		if at < start or at > finish:
			continue
		var rank := NOTABLE.find(str(notification.get("code", "")))
		if rank >= 0 and rank < best_rank:
			best_rank = rank
			best = notification
	if not best.is_empty():
		var titles := {
			"RANK_UP": "ランクが上がりました", "FIRST_PROFIT": "初めての黒字", "FIRST_CONTRACT": "初めての契約",
			"NEW_TENANT": "新規テナントが入居", "EVENT_STARTED": "イベント開催", "TENANT_LEFT": "テナントが退去",
			"TENANT_NOTICE": "退去予告が届きました", "CONSTRUCTION_DONE": "施設が完成", "ELEVATOR_DONE": "EVが完成",
		}
		var code := str(best.code)
		var color := UiTheme.WARNING if code in ["TENANT_LEFT", "TENANT_NOTICE"] else UiTheme.GOLD
		var badge := "%dF" % int(best.target.floor) if best.get("target", {}) is Dictionary and best.target.has("floor") else "Day %d" % day
		return _card("office", "office", str(titles.get(code, code)), Locale.translate_text(str(best.get("text", ""))), "お知らせ", badge, color)
	var population := int(report.get("population", 0))
	var change := "—" if previous.is_empty() else "%+d" % (population - int(previous.get("population", 0)))
	return _card("apartment", "people", "恒常人口 %d人" % population, "全館満足度 %d・必要設備の供給率 %d%%。" % [roundi(float(report.get("satisfaction", 70.0))), roundi(float(report.get("utilityRatio", 1.0)) * 100.0)], "前日比", change, UiTheme.ACCENT)


func _card(thumb: String, icon: String, title: String, detail: String, badge_caption: String, badge: String, badge_color: Color) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.13, 0.24, 0.92), Color(UiTheme.BORDER, 0.85), 12, 1, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(92, 62)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var path := "res://assets/ui/cards/%s.png" % thumb
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	var badge_icon := Icons.new(icon, UiTheme.GOLD, 20.0)
	badge_icon.position = Vector2(4, 4)
	picture.add_child(badge_icon)
	row.add_child(picture)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	text.add_child(_label(title, 16, Color("#F6DFA0")))
	var body := _label(detail, 14, Color("#D5E2EE"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(body)
	row.add_child(text)
	var badge_box := PanelContainer.new()
	badge_box.custom_minimum_size = Vector2(84, 0)
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_box.add_theme_stylebox_override("panel", UiTheme.box(Color(badge_color, 0.12), Color(badge_color, 0.85), 10, 1, 6))
	var badge_column := VBoxContainer.new()
	badge_column.add_theme_constant_override("separation", 0)
	var caption := _label(badge_caption, 14, badge_color)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_column.add_child(caption)
	var value := _label(badge, 17, badge_color)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_column.add_child(value)
	badge_box.add_child(badge_column)
	row.add_child(badge_box)
	card.add_child(row)
	return card


func _close() -> void:
	hide()
	closed.emit()


func _button(text: String, icon: String, color: Color, callback: Callable) -> Button:
	var button := Button.new()
	button.text = ("      " if not icon.is_empty() else "") + Locale.translate_text(text)
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", UiTheme.box(Color(color.r * 0.2, color.g * 0.2, color.b * 0.28, 0.95), Color(color, 0.9), 10, 1, 8))
	button.add_theme_stylebox_override("hover", UiTheme.box(Color(color.r * 0.3, color.g * 0.3, color.b * 0.38, 0.95), color.lightened(0.2), 10, 2, 8))
	button.add_theme_color_override("font_color", color.lightened(0.5))
	if not icon.is_empty():
		var glyph := Icons.new(icon, color.lightened(0.3), 20.0)
		glyph.position = Vector2(10, 11)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(glyph)
	button.pressed.connect(callback)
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
