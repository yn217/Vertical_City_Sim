extends PanelContainer
## Docked first-play guide (SCENARIO_DETAIL_SPEC 1): assistant bust + speech, goal, numbered how-to,
## "やってみる" (prepares tool and camera) and skip. Steps complete by world state, so other valid
## solutions count. Lives inside the game UI, never a separate Window.

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")

signal try_requested(step_id: String)
signal skip_requested(step_id: String)
signal finish_requested

const BUST_PATH := "res://assets/characters/koharu_rikka/title_present.png"
const BUST_FALLBACK := "res://assets/characters/koharu_rikka/reaction_s.png"

## Per step: speech, how-to (icon, title, detail) ×3, hints for the right panel ×3, world callout.
const STEPS := {
	"T01": {
		"speech": "はじめまして！これから一緒にタワーをつくっていきましょう！まずは2階の床からです。",
		"howto": [["layers", "「床」を選ぶ", "下の建設メニューから「床」をクリックします。"], ["mouse", "2Fの始点でドラッグする", "2Fでマウスの左ボタンを押し、右へドラッグしてください。"], ["grid", "16セル分の床を作る", "ガイドが16セルになったらマウスを離して建設します。"]],
		"hints": [["layers", "床を建設しよう", "まずは2Fに「床」を作って、フロアの土台を用意します。"], ["mouse", "ドラッグで範囲を指定", "マウスの左ボタンを押したまま右へドラッグすると、まとめて建設できます。"], ["check", "16セルで目標達成", "2Fに連続16セルの床を作れば、このステップは完了です。"]],
		"callout": {"floor": 2, "from": 24, "to": 39, "text": "2Fで左ドラッグ（16セル分）", "drag": true},
	},
	"T02": {
		"speech": "床ができましたね！次はオフィスを置いて、テナントを呼びましょう。",
		"howto": [["office", "「オフィス」を選ぶ", "下の建設メニューの「オフィス」カードをクリックします。"], ["mouse", "2Fの床をクリック", "緑の枠が出る位置でクリックすると配置されます。"], ["check", "完成を待つ", "時間を進めると工事が終わり、オフィスが完成します。"]],
		"hints": [["office", "オフィスを置こう", "オフィスは賃料で安定した収入になります。"], ["mouse", "置ける場所は緑", "赤い枠は置けない場所です。理由は右下に表示されます。"], ["play", "時間を進める", "右上の 1× / 2× で工事が進みます。"]],
		"callout": {"floor": 2, "from": 27, "to": 32, "text": "2Fの床をクリック", "drag": false},
	},
	"T03": {
		"speech": "オフィスに人が来られるように、1Fの入口とつなぎましょう。",
		"howto": [["stairs", "「階段」か「EV」を選ぶ", "基本タブの「階段」または「エレベーター」を選びます。"], ["mouse", "1Fの床をクリック", "1Fに置くと、すぐ上の2Fとつながります。"], ["check", "つながったか確認", "オフィスを選ぶと「接続可能」と表示されます。"]],
		"hints": [["stairs", "移動手段を作ろう", "つながっていない施設は営業できません。"], ["elevator", "EVは高層向け", "階段は安く、エレベーターは多くの人を速く運べます。"], ["check", "到達できれば完了", "入口からオフィスへ歩いて行ければ達成です。"]],
		"callout": {"floor": 1, "from": 25, "to": 27, "text": "1Fに階段を置いて2Fとつなぐ", "drag": false},
	},
	"T04": {
		"speech": "準備ができたら時間を進めましょう。入居が決まると会社員が出勤してきます。",
		"howto": [["play", "時間を進める", "右上の 1× / 2× / 4× を押します。"], ["people", "入居を待つ", "契約が決まると人が出勤してきます。"], ["book", "練習ビルでも確認", "ガイド画面から専用の練習ビルへ移れます。"]],
		"hints": [["play", "時間を進めよう", "停止中は何も起きません。"], ["people", "人の動きを見る", "朝は出勤、夜は帰宅の流れがあります。"], ["chart", "収支を確認", "1日の終わりに利益が確定します。"]],
	},
	"T05": {
		"speech": "人が増えるとエレベーターが混みます。交通の画面で待ち時間を見てみましょう。",
		"howto": [["chart", "「分析」を開く", "下の「分析」ボタンから交通分析を開きます。"], ["people", "待ち人数を見る", "階ごと・方向ごとの待ち人数がわかります。"], ["check", "確認できたら完了", "画面を開けばこのステップは完了です。"]],
		"hints": [["elevator", "混雑を見つける", "待ち時間が長い階が改善のポイントです。"], ["chart", "P95を見る", "ほとんどの人が待つ最長時間の目安です。"], ["check", "次は改善", "見つけた混雑を次のステップで解消します。"]],
	},
	"T06": {
		"speech": "同じ人数で待ち時間を減らせるか試してみましょう。",
		"howto": [["book", "ガイド画面を開く", "練習用の交通チャレンジに入ります。"], ["elevator", "設備を増やす", "エレベーターを増やすか、階段を足します。"], ["chart", "もう一度計測", "同じ人数で待ち時間が減れば成功です。"]],
		"hints": [["elevator", "EVを増やす", "台数が増えると待ち時間が減ります。"], ["stairs", "階段も有効", "近い階の移動は階段に分散できます。"], ["check", "30%改善で達成", "基準より待ち時間を減らしましょう。"]],
	},
	"T07": {
		"speech": "収入を増やしましょう。飲食店と住宅をひとつずつ建ててみてください。",
		"howto": [["food", "「飲食」を選ぶ", "カフェなどを床の上に置きます。"], ["house", "「住宅」を選ぶ", "住宅を床の上に置きます。"], ["check", "両方の営業で完了", "2つのカテゴリが稼働すれば達成です。"]],
		"hints": [["food", "飲食は来客で売上", "人が多い階ほど売れます。"], ["house", "住宅は家賃", "住人は朝晩に移動します。"], ["people", "にぎわいが大事", "人の流れが収益を生みます。"]],
	},
	"T08": {
		"speech": "経営の画面で、売上・賃料・費用の内訳を確認しましょう。",
		"howto": [["chart", "「経営」を開く", "下の「経営」ボタンを押します。"], ["coins", "内訳を見る", "どの施設が利益を出しているか確認します。"], ["check", "開けば完了", "画面を開けばこのステップは完了です。"]],
		"hints": [["coins", "赤字を探す", "費用が大きい施設は見直しの候補です。"], ["chart", "日ごとの推移", "日次推移タブで変化がわかります。"], ["star", "ランクアップ", "人口と評価でランクが上がります。"]],
	},
	"T09": {
		"speech": "最後にセーブしておきましょう。これで基本はおしまいです！",
		"howto": [["folder", "セーブする", "「やってみる」で手動セーブします。"], ["check", "完了", "これで基本の手順はすべて完了です。"], ["star", "自由に建設", "ランクを上げて大きなタワーを目指しましょう。"]],
		"hints": [["folder", "こまめにセーブ", "自動セーブとは別に保存できます。"], ["book", "遊び方はいつでも", "下の「遊び方」で操作を確認できます。"], ["star", "次の目標", "ランク2で25階まで建てられます。"]],
	},
}

var _bust: TextureRect
var _tag: Label
var _speech: Label
var _goal: Label
var _howto_box: VBoxContainer
var _try_button: Button
var _skip_button: Button
var _current_step := ""
var _signature := ""
var current_hints: Array = []
var current_callout: Dictionary = {}


func _ready() -> void:
	add_theme_stylebox_override("panel", _glass(UiTheme.ACCENT))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	_bust = TextureRect.new()
	_bust.custom_minimum_size = Vector2(104, 118)
	_bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bust.texture = _bust_texture()
	header.add_child(_bust)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 4)
	header.add_child(side)
	_tag = Label.new()
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.add_theme_font_size_override("font_size", 14)
	_tag.add_theme_color_override("font_color", Color("#2a1a00"))
	var tag_box := PanelContainer.new()
	tag_box.add_theme_stylebox_override("panel", UiTheme.box(Color("#F2C96B"), Color("#FFE7A8"), 12, 1, 6))
	tag_box.add_child(_tag)
	side.add_child(tag_box)
	side.add_child(_label("六花（管理アシスタント）", 14, UiTheme.MUTED, true))
	_speech = _label("", 14, Color("#EAF3FC"))
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.14, 0.26, 0.92), Color(UiTheme.ACCENT, 0.6), 12, 1, 8))
	bubble.add_child(_speech)
	side.add_child(bubble)

	var goal_box := PanelContainer.new()
	goal_box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.12, 0.10, 0.04, 0.55), Color("#F2C96B"), 10, 2, 8))
	var goal_row := HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 8)
	goal_row.add_child(Icons.new("target", Color("#F2C96B"), 22.0))
	goal_row.add_child(_label("目標", 14, Color("#F2C96B")))
	_goal = _label("", 16, Color.WHITE)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_row.add_child(_goal)
	goal_box.add_child(goal_row)
	column.add_child(goal_box)

	# Actions sit right under the goal so they stay visible without scrolling at 1280x720.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	_howto_box = VBoxContainer.new()
	_howto_box.add_theme_constant_override("separation", 4)
	_try_button = Button.new()
	_try_button.text = "▶  " + Locale.translate_text("やってみる")
	_try_button.custom_minimum_size = Vector2(0, 44)
	_try_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_try_button.add_theme_font_size_override("font_size", 18)
	var green := UiTheme.box(Color("#1E8A55"), Color("#8EF0B8"), 22, 2, 10)
	green.shadow_color = Color(0.3, 0.9, 0.55, 0.35)
	green.shadow_size = 6
	_try_button.add_theme_stylebox_override("normal", green)
	_try_button.add_theme_stylebox_override("hover", UiTheme.box(Color("#26A866"), Color.WHITE, 22, 2, 10))
	_try_button.add_theme_stylebox_override("pressed", UiTheme.box(Color("#17703f"), Color.WHITE, 22, 2, 10))
	_try_button.pressed.connect(func() -> void: try_requested.emit(_current_step))
	actions.add_child(_try_button)
	_skip_button = Button.new()
	_skip_button.text = Locale.translate_text("スキップ")
	_skip_button.custom_minimum_size = Vector2(92, 44)
	_skip_button.add_theme_stylebox_override("normal", UiTheme.box(Color(0.1, 0.16, 0.26, 0.9), UiTheme.BORDER, 22, 1, 10))
	_skip_button.add_theme_stylebox_override("hover", UiTheme.box(Color(0.16, 0.24, 0.36, 0.95), UiTheme.ACCENT, 22, 1, 10))
	_skip_button.tooltip_text = Locale.translate_text("この手順を飛ばす")
	_skip_button.pressed.connect(func() -> void: skip_requested.emit(_current_step))
	actions.add_child(_skip_button)
	var finish := Button.new()
	finish.text = Locale.translate_text("ガイドを終了する")
	finish.flat = true
	finish.custom_minimum_size = Vector2(0, 32)
	finish.add_theme_color_override("font_color", UiTheme.MUTED)
	finish.add_theme_font_size_override("font_size", 14)
	finish.pressed.connect(func() -> void: finish_requested.emit())
	column.add_child(_howto_box)
	column.add_child(finish)


static func _glass(edge: Color) -> StyleBoxFlat:
	var style := UiTheme.box(Color(0.06, 0.11, 0.21, 0.88), Color(edge, 0.75), 14, 1, 12)
	style.shadow_color = Color(edge, 0.18)
	style.shadow_size = 8
	return style


func _bust_texture() -> Texture2D:
	if ResourceLoader.exists(BUST_PATH):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(BUST_PATH)
		atlas.region = Rect2(40, 60, 900, 1000)
		return atlas
	return load(BUST_FALLBACK)


func _label(text: String, size: int, color: Color, center: bool = false) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _howto_row(index: int, icon: String, title: String, detail: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var badge := Label.new()
	badge.text = str(index)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(26, 26)
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_color_override("font_color", Color("#2a1a00"))
	var badge_style := UiTheme.box(Color("#F2C96B"), Color("#FFE7A8"), 13, 1, 0)
	var badge_box := PanelContainer.new()
	badge_box.add_theme_stylebox_override("panel", badge_style)
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge_box.add_child(badge)
	row.add_child(badge_box)
	var icon_control := Icons.new(icon, Color("#BFE6FA"), 28.0)
	icon_control.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon_control)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	text.add_child(_label(title, 15, Color.WHITE))
	var detail_label := _label(detail, 14, UiTheme.MUTED)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(detail_label)
	row.add_child(text)
	return row


## steps: main.gd TUTORIAL_STEPS. Rebuilds only when progress changes.
func refresh(steps: Array, progress: Dictionary) -> void:
	var completed: Array = progress.get("completed", [])
	var skipped: Array = progress.get("skipped", [])
	var signature := "%s|%s|%s" % [str(progress.get("enabled", false)), str(completed), str(skipped)]
	if signature == _signature:
		return
	_signature = signature
	_current_step = ""
	var index := 0
	for step in steps:
		index += 1
		if not completed.has(str(step.id)) and not skipped.has(str(step.id)):
			_current_step = str(step.id)
			break
	for child in _howto_box.get_children():
		_howto_box.remove_child(child)
		child.queue_free()
	current_hints = []
	current_callout = {}
	if _current_step.is_empty():
		_tag.text = Locale.translate_text("チュートリアル完了")
		_goal.text = Locale.translate_text("基本の手順はおしまい！")
		_speech.text = Locale.translate_text("おつかれさまでした。あとは自由にビルを育ててください。困ったら「遊び方」を開いてくださいね。")
		_try_button.visible = false
		_skip_button.visible = false
		return
	var current: Dictionary = {}
	for step in steps:
		if str(step.id) == _current_step:
			current = step
	var detail: Dictionary = STEPS.get(_current_step, {})
	_tag.text = Locale.translate_text("チュートリアル %d/%d") % [index, steps.size()]
	_goal.text = Locale.translate_text(str(current.get("title", "")))
	_speech.text = Locale.translate_text(str(detail.get("speech", current.get("help", ""))))
	var row_index := 1
	for item in detail.get("howto", []):
		_howto_box.add_child(_howto_row(row_index, str(item[0]), str(item[1]), str(item[2])))
		row_index += 1
	current_hints = detail.get("hints", [])
	current_callout = detail.get("callout", {})
	_try_button.visible = true
	_skip_button.visible = true
