extends PanelContainer
## Docked first-play guide (SCENARIO_DETAIL_SPEC 1): the assistant explains the current tutorial step,
## "やってみる" prepares the right tool and camera, steps still complete by world state (other valid
## solutions count), and every step can be skipped. Lives inside the game UI, never a separate Window.

const UiTheme := preload("res://src/ui/ui_theme.gd")

signal try_requested(step_id: String)
signal skip_requested(step_id: String)
signal finish_requested

const PORTRAITS := {
	"normal": "res://assets/characters/koharu_rikka/reaction_b.png",
	"happy": "res://assets/characters/koharu_rikka/reaction_s.png",
	"done": "res://assets/characters/koharu_rikka/reaction_sss.png",
}
## Short spoken lines per step; the formal step title/help still come from main.gd TUTORIAL_STEPS.
const LINES := {
	"T01": "まずは2階の床を作りましょう。「やってみる」を押して、2Fの横一列をドラッグしてください（16マス）。",
	"T02": "床ができましたね。次はオフィスを置きます。下の建設バーで「オフィス」を選んで、2Fの床をクリックです。",
	"T03": "オフィスに人が来られるよう、1Fからつなぎます。「階段」か「エレベーター」を1Fの床の上に置いてください。",
	"T04": "準備ができたら時間を進めましょう。入居が決まると会社員が出勤してきます。専用の練習ビルでも確認できます。",
	"T05": "人が増えるとエレベーターが混みます。交通の画面で待ち時間を見てみましょう。",
	"T06": "同じ人数で待ち時間を減らせるか試します。エレベーターを増やすか、階段を足してみてください。",
	"T07": "収入を増やしましょう。飲食店と住宅をひとつずつ建てると、ビルがにぎやかになります。",
	"T08": "経営の画面で、売上・賃料・費用の内訳を確認しましょう。",
	"T09": "最後にセーブしておきましょう。これで基本はおしまいです！",
}

var _portrait: TextureRect
var _heading: Label
var _speech: Label
var _try_button: Button
var _skip_button: Button
var _steps_box: VBoxContainer
var _current_step := ""
var _signature := ""


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.96), UiTheme.ACCENT, 10, 1, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(76, 76)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.texture = load(PORTRAITS.normal)
	header.add_child(_portrait)
	var title_stack := VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", 0)
	header.add_child(title_stack)
	var name_label := _label("六花（管理アシスタント）", 14, UiTheme.MUTED)
	title_stack.add_child(name_label)
	_heading = _label("最初の手順", 16, UiTheme.TEXT)
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_heading)
	_speech = _label("", 14, Color("#e3eefa"))
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size.x = 200
	var speech_box := PanelContainer.new()
	speech_box.add_theme_stylebox_override("panel", UiTheme.box(Color("#13253a"), Color(UiTheme.ACCENT, 0.45), 8, 1, 8))
	speech_box.add_child(_speech)
	column.add_child(speech_box)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	column.add_child(actions)
	_try_button = Button.new()
	_try_button.text = Locale.translate_text("やってみる")
	_try_button.custom_minimum_size = Vector2(0, 40)
	_try_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_try_button.add_theme_stylebox_override("normal", UiTheme.box(Color("#1f7a4d"), UiTheme.SUCCESS, 8))
	_try_button.add_theme_stylebox_override("hover", UiTheme.box(Color("#27935d"), Color.WHITE, 8))
	_try_button.pressed.connect(func() -> void: try_requested.emit(_current_step))
	actions.add_child(_try_button)
	_skip_button = Button.new()
	_skip_button.text = Locale.translate_text("飛ばす")
	_skip_button.custom_minimum_size = Vector2(64, 40)
	_skip_button.tooltip_text = Locale.translate_text("この手順を飛ばす")
	_skip_button.pressed.connect(func() -> void: skip_requested.emit(_current_step))
	actions.add_child(_skip_button)
	column.add_child(_label("目標", 14, UiTheme.MUTED))
	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 2)
	column.add_child(_steps_box)
	var finish := Button.new()
	finish.text = Locale.translate_text("ガイドを閉じる")
	finish.custom_minimum_size = Vector2(0, 32)
	finish.pressed.connect(func() -> void: finish_requested.emit())
	column.add_child(finish)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## steps: main.gd TUTORIAL_STEPS. Rebuilds only when progress changes.
func refresh(steps: Array, progress: Dictionary) -> void:
	var completed: Array = progress.get("completed", [])
	var skipped: Array = progress.get("skipped", [])
	var signature := "%s|%s|%s" % [str(progress.get("enabled", false)), str(completed), str(skipped)]
	if signature == _signature:
		return
	_signature = signature
	_current_step = ""
	for step in steps:
		if not completed.has(str(step.id)) and not skipped.has(str(step.id)):
			_current_step = str(step.id)
			break
	for child in _steps_box.get_children():
		_steps_box.remove_child(child)
		child.queue_free()
	var shown := 0
	for step in steps:
		var step_id := str(step.id)
		var done := completed.has(step_id)
		var mark := "✓" if done else ("–" if skipped.has(step_id) else ("▶" if step_id == _current_step else "・"))
		var color := UiTheme.SUCCESS if done else (UiTheme.TEXT if step_id == _current_step else UiTheme.MUTED)
		var row := _label("%s %s" % [mark, Locale.translate_text(str(step.title))], 14, color)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_steps_box.add_child(row)
		shown += 1
		if shown >= 4 and step_id != _current_step and not done and not skipped.has(step_id):
			break
	if _current_step.is_empty():
		_heading.text = Locale.translate_text("基本の手順はおしまい！")
		_speech.text = Locale.translate_text("おつかれさまでした。あとは自由にビルを育ててください。困ったら「遊び方」を開いてくださいね。")
		_portrait.texture = load(PORTRAITS.done)
		_try_button.visible = false
		_skip_button.visible = false
		return
	var current: Dictionary = {}
	for step in steps:
		if str(step.id) == _current_step:
			current = step
	_heading.text = Locale.translate_text(str(current.get("title", "")))
	_speech.text = Locale.translate_text(str(LINES.get(_current_step, current.get("help", ""))))
	_portrait.texture = load(PORTRAITS.happy if completed.size() > 0 and completed.size() % 3 == 0 else PORTRAITS.normal)
	_try_button.visible = true
	_skip_button.visible = true
