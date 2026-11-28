extends Control
## Event CG popup (presentation only). Watches Game.sim.notifications and, when a confirmed world event with a
## matching illustration is raised during play, shows that CG with a short line from Koharu. Closing it (or never
## opening it) does not touch the simulation. Notifications that already existed when a world was loaded are
## not replayed. Each CG is shown at most once per session.
## The CGs under assets/events/cg are owner-approved for in-game use (2026-11-28); character rights are unresolved (CG-08: do not
## distribute); missing files are skipped.

const UiTheme := preload("res://src/ui/ui_theme.gd")
const CG_PATH := "res://assets/events/cg/%s.png"

## notification code -> [cg id, title, line]. Lines follow data/spec/event_cg_production_v08.json dialogueJa.
const BY_CODE := {
	"FIRST_CONTRACT": ["first_tenant", "最初の入居者", "最初のテナントが決まりました！ ここからビルが動き出します。"],
	"FIRST_PROFIT": ["first_profit", "初めての黒字", "初めての黒字です！ この調子で収支を見ていきましょう。"],
	"RANK_UP": ["rank_up", "ランク昇格", "ランクが上がりました！ 建てられる施設が増えています。"],
	"CONGESTION": ["elevator_congestion", "エレベーターに大行列", "エレベーターが混んでいます。台数や停止階を見直しましょう。"],
	"LONG_EV_WAIT": ["elevator_congestion", "エレベーターに大行列", "エレベーターが混んでいます。台数や停止階を見直しましょう。"],
}
## EVENT_STARTED target.eventId -> [cg id, title, line].
const BY_EVENT := {
	"seasonal_market": ["seasonal_market", "季節の商業キャンペーン", "商業キャンペーンの機会です。広告の規模を選びましょう。"],
	"typhoon": ["typhoon", "台風の接近", "台風が接近しています。屋上施設と設備の状況を確認しましょう。"],
}

## Emitted when a new illustrated event is ready; main shows a small button that calls open_pending().
## The CG never opens by itself, so it never covers the world or other notices uninvited.
signal available(title: String)

var _pending: Array = []
var _sim: Object = null
var _seen_ms := -1
var _shown := {}
var _image: TextureRect
var _title: Label
var _line: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, Color("#F2C96B"), 14, 2, 10))
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", UiTheme.GOLD)
	column.add_child(_title)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.custom_minimum_size = Vector2(768, 432)
	column.add_child(_image)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.add_theme_font_size_override("font_size", 16)
	row.add_child(_line)
	var close := Button.new()
	close.text = Locale.translate_text("閉じる")
	close.custom_minimum_size = Vector2(110, 36)
	close.pressed.connect(hide)
	row.add_child(close)
	resized.connect(_fit)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		hide()
		accept_event()


func _fit() -> void:
	if _image == null:
		return
	var width := clampf(size.x * 0.62, 480.0, 1100.0)
	_image.custom_minimum_size = Vector2(width, width * 9.0 / 16.0)


## Called from main._refresh_overlay_panels. Never mutates the simulation.
func refresh() -> void:
	var sim = Game.sim
	if sim == null:
		return
	if sim != _sim:
		# New or loaded world: start after the newest existing notification so nothing is replayed.
		_sim = sim
		_seen_ms = -1
		for entry in sim.notifications:
			_seen_ms = maxi(_seen_ms, int(entry.get("timeMs", -1)))
		return
	for entry in sim.notifications:
		var at := int(entry.get("timeMs", -1))
		if at <= _seen_ms:
			continue
		_seen_ms = at
		var pick: Array = BY_CODE.get(str(entry.get("code", "")), [])
		if str(entry.get("code", "")) == "EVENT_STARTED":
			# The notice carries the event instance id; look up which event definition it is.
			var target: Variant = entry.get("target", {})
			var instance_id := int(target.get("eventId", 0)) if target is Dictionary else 0
			var definition_id := ""
			for event in sim.event_history:
				if int(event.get("id", -1)) == instance_id:
					definition_id = str(event.get("definitionId", ""))
					break
			pick = BY_EVENT.get(definition_id, [])
		if pick.is_empty() or _shown.has(pick[0]) or not ResourceLoader.exists(CG_PATH % str(pick[0])):
			continue
		_shown[pick[0]] = true
		_pending.append(pick)
		available.emit(Locale.translate_text(str(pick[1])))


func has_pending() -> bool:
	return not _pending.is_empty()


func pending_title() -> String:
	return Locale.translate_text(str(_pending[0][1])) if not _pending.is_empty() else ""


## Opens the oldest waiting event illustration (called from the event button).
func open_pending() -> void:
	if _pending.is_empty():
		return
	_show(_pending.pop_front())


func _show(pick: Array) -> bool:
	var path := CG_PATH % str(pick[0])
	if not ResourceLoader.exists(path):
		return false
	_image.texture = load(path)
	_title.text = Locale.translate_text(str(pick[1]))
	_line.text = Locale.translate_text(str(pick[2]))
	_fit()
	show()
	move_to_front()
	return true
