extends Control

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const WorldRenderer := preload("res://src/ui/world_renderer.gd")
const AgentLodRenderer = preload("res://src/ui/agent_lod_renderer.gd")
const ElevatorPassengerRenderer = preload("res://src/ui/elevator_passenger_renderer.gd")
const CharacterStateRenderer = preload("res://src/ui/character_state_renderer.gd")

const TUTORIAL_STEPS: Array[Dictionary] = [
	{"id": "T01", "title": "2Fに連続16セルの床を作る", "help": "床ツールで2Fの空き位置をドラッグします。床を置くセルは支持条件を満たす必要があります。"},
	{"id": "T02", "title": "一般オフィスを完成させる", "help": "施設カードから一般オフィスを選び、完成まで時間を進めます。"},
	{"id": "T03", "title": "階段かEVで入口とオフィスを接続する", "help": "接続後、オフィスの詳細に接続可能と表示されることを確認します。"},
	{"id": "T04", "title": "専用シナリオで契約と出勤を確認する", "help": "契約が確定した専用ビルへ移り、会社員がオフィスへ出勤する様子を見ます。確認後は元の都市へ戻れます。"},
	{"id": "T05", "title": "交通分析で待ち時間を見る", "help": "交通分析を開き、階・方向別の待ち人数と待ち時間を確認します。"},
	{"id": "T06", "title": "同じ需要で交通設備を改善する", "help": "固定24人トレースで基準を計測し、交通設備を改善して同じトレースを再実行します。"},
	{"id": "T07", "title": "飲食施設と住宅を稼働させる", "help": "飲食カテゴリと住宅カテゴリから1施設ずつ建て、稼働状態にします。"},
	{"id": "T08", "title": "経営画面で収支を確認する", "help": "経営タブで売上・賃料・費用・利益の内訳を見ます。"},
	{"id": "T09", "title": "手動セーブを作る", "help": "左パネルの保存ボタンを使います。自動セーブとは別のスロットです。"},
]
const VC12_CANDIDATE_ART_PATHS := {
	"lobby": "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v1_method_a.png",
	"office": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png",
	"apartment": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/apartment_flat_candidate_v1.png",
	"convenience": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/convenience_flat_candidate_v1.png",
	"cafe": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/cafe_flat_candidate_v1.png",
	"power": "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_flat_candidate_v2.png",
}
const VC12_LOBBY_FLAT_V2_CANDIDATE_PATH := "res://mockups/art_candidates/vc12_method_a_v1/lobby_flat_candidate_v2/lobby_flat_candidate_v2.png"
const VC12_FOREGROUND_REVIEW_DIR := "res://mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/foreground_occlusion_review"

var _title_root: Control
var _game_root: Control
var _new_game_window: Window
var _new_game_seed: LineEdit
var _new_game_difficulty: OptionButton
var _new_game_map_option: OptionButton
var _new_game_sandbox: CheckBox
var _new_game_disasters: CheckBox
var _new_game_message: Label
var _settings_window: Window
var _language_option: OptionButton
var _resolution_option: OptionButton
var _fullscreen_toggle: CheckButton
var _ui_scale_option: OptionButton
var _resume_speed_option: OptionButton
var _autosave_option: OptionButton
var _color_vision_toggle: CheckButton
var _notification_level_option: OptionButton
var _notification_toast_option: OptionButton
var _pause_on_serious_toggle: CheckButton
var _master_volume_slider: HSlider
var _master_volume_value: Label
var _ui_scale_percent: int = 100
var _resume_speed: int = 1
var _autosave_minutes: int = 5
var _autosave_elapsed: float = 0.0
var _color_vision_assist: bool = false
var _notification_min_severity: int = 0
## Toasts only for serious alerts by default; warnings and info go to the assistant's notice list.
var _notification_toast_min_severity: int = 2
var _pause_on_serious_notification: bool = false
var _master_volume_percent: int = 100
var _locale_id: String = "ja"
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_portrait: TextureRect
var _toast_action_button: Button
var _toast_queue: Array[Dictionary] = []
var _toast_seen: Dictionary = {}
var _toast_visible_seconds: float = 0.0
var _exit_dialog: Window
var _exit_message: Label
var _exit_save_button: Button
var _clock_label: Label
var _simulation_delay_label: Label
var _cash_label: Label
var _profit_label: Label
var _population_label: Label
var _rank_label: Label
var _left_panel_scroll: ScrollContainer
var _right_panel_scroll: ScrollContainer
var _left_panel_toggle: Button
var _right_panel_toggle: Button
var _status_label: Label
var _details_label: Label
var _remove_button: Button
var _facility_state_button: Button
var _facility_close_dialog: ConfirmationDialog
var _facility_close_pending_id: int = 0
var _extend_shaft_up_button: Button
var _extend_shaft_down_button: Button
var _elevator_window: Window
var _shaft_selector: OptionButton
var _shaft_summary: Label
var _shaft_validation: Label
var _stops_container: VBoxContainer
var _stop_checks: Array[CheckButton] = []
var _management_window: Window
var _management_tabs: TabContainer
var _management_summary: Label
var _management_facility_heading: Label
var _management_facilities: VBoxContainer
var _management_facility_search: LineEdit
var _management_facility_category: OptionButton
var _management_facility_sort: OptionButton
var _management_utility_summary: Label
var _management_utility_facilities: VBoxContainer
var _management_daily: VBoxContainer
var _traffic_window_option: OptionButton
var _traffic_shaft_option: OptionButton
var _traffic_summary: Label
var _traffic_rows: VBoxContainer
var _notification_filter: OptionButton
var _notification_rows: VBoxContainer
var _event_rows: VBoxContainer
var _last_management_refresh_ms: int = -1
var _speed_buttons: Dictionary = {}
var _floor_selector: SpinBox
var _facility_ids: Array[String] = []
var _facility_category_option: OptionButton
var _facility_search: LineEdit
var _facility_cards: VBoxContainer
var _facility_card_group: ButtonGroup
var _selected_definition_id: String = ""
var _transport_option: OptionButton
var _transport_ids: Array[String] = []
var _selected_transport_id: String = "stairs"
var _facility_card_rank: int = -1
var _tool_label: Label
var _world_view: Control
var _selected_facility_id: int = 0
var _selected_transport_instance_id: int = 0
var _selected_transport_instance_kind: String = ""
var _selected_floor_cell: int = -1
var _selected_floor_index: int = 1
var _remove_dialog: ConfirmationDialog
var _load_dialog: ConfirmationDialog
var _load_dialog_resume_speed: int = 0
var _tutorial_window: Window
var _guide_panel: PanelContainer
var _hint_panel: PanelContainer
var _ev_panel: PanelContainer
var _dashboard: PanelContainer
var _daily_report: PanelContainer
var _event_cg: Control
const DEMO_SAVE_PATH := "res://data/demo/demo_tower_save.json"
var _last_report_day := -1
var _ev_refresh_ms := 0
var _world_renderer := WorldRenderer.new()
var _assistant_panel: VBoxContainer
var _facility_card: PanelContainer
var _overlay_layout_rect := Rect2()
var _overlay_sizes: Array = [Vector2.ZERO, Vector2.ZERO]
var _build_bar: PanelContainer
var _stage: Control
var _status_box: PanelContainer
var _tool_rail: VBoxContainer
var _minimap: Control
var _world_overlay: Control
var _static_viewport: SubViewport
var _static_canvas: Control
var _static_view: TextureRect
var _people_overlay: Control
var _fx_overlay: Control
var _people_frame := 0
var _people_signature := ""
var _draw_target: CanvasItem
var _static_signature := ""
var _event_button: Button
## Analysis view (presentation only): "" = normal view, "category" / "usage" / "utility" = coloured overlay.
var analysis_mode := ""
const ANALYSIS_MODES := ["", "category", "usage", "utility"]
const ANALYSIS_LABELS := {"": "通常表示", "category": "分析: 施設カテゴリ", "usage": "分析: 利用率（青=空き → 赤=満員）", "utility": "分析: 電力・給水（緑=十分 → 赤=不足）"}
var _assistant_hidden := false
var _advanced_tools: VBoxContainer
var _advanced_toggle: Button
var _new_game_tutorial: CheckBox
var _help_dialog: AcceptDialog
var _credits_dialog: AcceptDialog
var _tutorial_heading: Label
var _tutorial_help: Label
var _tutorial_portrait: TextureRect
var _tutorial_progress_label: Label
var _tutorial_skip_step_button: Button
var _tutorial_challenge_button: Button
var _tutorial_employment_button: Button
var _tutorial_trial_button: Button
var _tutorial_return_button: Button
var _tutorial_improvement_button: Button
var _camera_offset := Vector2.ZERO
var _camera_zoom: float = 1.0
var _is_panning: bool = false
## Drag-to-pan with the left (select mode) or right mouse button; a press that does not move stays a click.
var _drag_pan_button := -1
var _drag_pan_origin := Vector2.ZERO
var _drag_pan_moved := false
const DRAG_PAN_THRESHOLD := 6.0
const KEY_PAN_SPEED := 900.0
var _auto_fit_pending: bool = false
const AUTO_FIT_MIN_WORLD_RATIO := 0.5
var _space_pressed: bool = false
var _space_used_for_pan: bool = false
var _active_tool: String = "select"
var _dragging_floor: bool = false
var _drag_start_cell: int = -1
var _preview_cell: int = -1
var _preview_result: Dictionary = {}
var _vc12_candidate_textures: Dictionary = {}
var _vc12_candidate_preview_requested: bool = false
var _vc12_candidate_lobby_v2_preview: bool = false
var _vc12_candidate_preserve_aspect: bool = false
var _vc12_candidate_match_floor_scale: bool = false
var _vc12_candidate_components_preview: bool = false
var _vc12_candidate_foreground_occlusion_preview: bool = false
var _vc12_candidate_six_floor_preview: bool = false
var _vc12_legacy_floor_scale_preview: bool = false
var _vc12_candidate_component_textures: Dictionary = {}
var _vc12_candidate_foreground_backgrounds: Dictionary = {}
var _vc12_candidate_foreground_layers: Dictionary = {}
var _vc12_candidate_character_frames: Array[Texture2D] = []
var _vc12_candidate_character_frames_flipped: Array[Texture2D] = []
var _vc12_candidate_idle_frames: Array[Texture2D] = []
var _vc12_candidate_sit_frames: Array[Texture2D] = []


func _ready() -> void:
	get_window().theme = UiTheme.build()
	Game.frame_step_budget_usec = 8000
	Game.world_replaced.connect(_on_world_replaced)
	Game.ticked.connect(_refresh)
	Game.speed_changed.connect(_refresh)
	get_window().close_requested.connect(_confirm_exit)
	get_viewport().size_changed.connect(_queue_auto_fit_panels)
	_load_display_settings()
	var command_line_args := OS.get_cmdline_user_args()
	_vc12_candidate_lobby_v2_preview = command_line_args.has("--vc12-art-preview-3x3-lobby-v2")
	_vc12_candidate_foreground_occlusion_preview = command_line_args.has("--vc12-art-preview-foreground-occlusion")
	_vc12_candidate_six_floor_preview = command_line_args.has("--vc12-art-preview-six-floor") or command_line_args.has("--vc12-art-preview-six-floor-s2")
	_vc12_legacy_floor_scale_preview = command_line_args.has("--vc12-art-preview-3x3-64px-baseline")
	_vc12_candidate_components_preview = command_line_args.has("--vc12-art-preview-components") or command_line_args.has("--vc12-art-preview-walk-sequence") or command_line_args.has("--vc12-art-preview-walk-integration") or command_line_args.has("--vc12-art-preview-character-state") or command_line_args.has("--vc12-art-preview-sit-sequence") or command_line_args.has("--vc12-art-preview-rider-sequence") or command_line_args.has("--vc12-art-preview-rider-integration") or command_line_args.has("--vc12-art-preview-3x3") or command_line_args.has("--vc12-art-preview-six-floor") or command_line_args.has("--vc12-art-preview-six-floor-s2") or _vc12_candidate_lobby_v2_preview or _vc12_candidate_foreground_occlusion_preview
	_vc12_candidate_components_preview = _vc12_candidate_components_preview or _vc12_legacy_floor_scale_preview
	_vc12_candidate_match_floor_scale = command_line_args.has("--vc12-art-preview-match-floor-scale") or (_vc12_candidate_components_preview and not _vc12_legacy_floor_scale_preview)
	_vc12_candidate_preserve_aspect = command_line_args.has("--vc12-art-preview-preserve-aspect") or _vc12_candidate_match_floor_scale or _vc12_candidate_components_preview
	_vc12_candidate_preview_requested = command_line_args.has("--vc12-art-preview") or _vc12_candidate_preserve_aspect or _vc12_candidate_components_preview
	if _vc12_candidate_preview_requested and Game.sim != null:
		_load_vc12_candidate_textures()
	if Game.sim == null:
		_show_title()
	else:
		_build_ui()
		_bind_world()
		_refresh()
	if command_line_args.has("--vcs-bench"):
		_run_frame_benchmark.call_deferred()


func _process(delta: float) -> void:
	if Game.sim == null:
		return
	_key_pan(delta)
	if is_instance_valid(_guide_panel) and _guide_panel.visible and not _guide_panel.current_callout.is_empty() and is_instance_valid(_world_view):
		_redraw_world()
	elif is_instance_valid(_ev_panel) and _ev_panel.visible and is_instance_valid(_world_view):
		_redraw_world()
	elif _vc12_candidate_components_preview and Game.speed > 0 and is_instance_valid(_world_view):
		_redraw_world()
	if is_instance_valid(_fx_overlay) and _world_renderer != null and _world_renderer.has_active_effects():
		_fx_overlay.queue_redraw()
	_refresh_simulation_delay_label()
	_collect_notification_toasts()
	if is_instance_valid(_toast_panel):
		if _toast_panel.visible:
			_toast_visible_seconds -= delta
			if _toast_visible_seconds <= 0.0:
				_toast_panel.hide()
		if not _toast_panel.visible and not _toast_queue.is_empty():
			_show_next_notification_toast()
	if _autosave_minutes <= 0:
		return
	_autosave_elapsed += delta
	if _autosave_elapsed >= float(_autosave_minutes * 60):
		_autosave_elapsed = 0.0
		var result: Dictionary = Game.save_game(true)
		if not result.success and is_instance_valid(_status_label):
			_status_label.text = _format_localized("自動保存に失敗しました: %s", [_reason_label(str(result.reasonCode))])


func _collect_notification_toasts() -> void:
	if not is_instance_valid(_toast_panel):
		return
	for notification in Game.sim.notifications:
		var signature := "%d|%s|%s" % [int(notification.get("timeMs", 0)), str(notification.get("code", "")), str(notification.get("targetKey", ""))]
		if _toast_seen.has(signature):
			continue
		_toast_seen[signature] = true
		var severity := str(notification.get("severity", "info"))
		if _notification_toast_min_severity >= 3:
			continue
		var severity_level := 2 if severity == "serious" else (1 if severity == "warning" else 0)
		if severity_level < _notification_toast_min_severity:
			continue
		if _toast_queue.size() >= 8:
			if severity_level < 2:
				continue
			_toast_queue.pop_front()
		_toast_queue.append({"severity": severity, "text": Locale.translate_text(str(notification.get("text", ""))), "openEvents": str(notification.get("code", "")) == "EVENT_STARTED"})


func _show_next_notification_toast() -> void:
	if _toast_queue.is_empty() or not is_instance_valid(_toast_label):
		return
	var notification: Dictionary = _toast_queue.pop_front()
	var severity := str(notification.get("severity", "info"))
	var prefix_source := "重大" if severity == "serious" else ("注意" if severity == "warning" else "お知らせ")
	_toast_label.text = "%s  %s" % [Locale.translate_text(prefix_source), str(notification.get("text", ""))]
	_toast_portrait.visible = severity == "serious"
	_toast_action_button.visible = bool(notification.get("openEvents", false))
	_toast_panel.show()
	_toast_visible_seconds = 5.0


func _show_title(message: String = "") -> void:
	var title_screen: Control = load("res://src/ui/title_screen.gd").new()
	title_screen.message = message
	# Without a save, 続きから loads the bundled demo tower (動作確認用, tools/generate_demo_tower.gd).
	title_screen.continue_enabled = Game.has_save() or FileAccess.file_exists(DEMO_SAVE_PATH)
	title_screen.new_game_requested.connect(_start_new_game)
	title_screen.continue_requested.connect(_continue_game)
	title_screen.settings_requested.connect(_open_settings)
	title_screen.exit_requested.connect(_confirm_exit)
	title_screen.help_requested.connect(_open_help)
	title_screen.credits_requested.connect(_open_credits)
	_title_root = title_screen
	add_child(title_screen)


const HELP_TEXT := "【このゲームの目的】\n一本のビルに床・お店・オフィス・住宅を建てて、人が住み・働き・訪れる「縦の街」を育てます。\n\n【基本の流れ】\n1. 床を作る — 下の建設バー「基本」→「床を作る」。建てたい階で横にドラッグします。\n2. 施設を置く — オフィスや飲食店のカードを選び、床の上をクリックします。\n3. つなぐ — 階段かエレベーターで1Fの入口と各階をつなぎます。つながっていない施設は営業できません。\n4. 時間を進める — 右上の 1×/2×/4× で時間が進み、入居・出勤・売上が発生します。\n5. 改善する — エレベーターが混んだら増やす、赤字なら施設を見直す。ランクが上がると新しい施設が解放されます。\n\n【操作】\n左クリック: 選択・配置 / 右クリック・Esc: 配置の取消\nホイール: ズーム / 中ボタンまたは Space+ドラッグ: 画面の移動 / Home: 全体表示\n\n迷ったら左の六花のガイドで「やってみる」を押してください。"

const CREDITS_TEXT := "Vertical City Sim（試作版）\n\nエンジン: Godot Engine 4.7 (MIT License)\nキャラクター: 小春六花（TOKYO6 ガイドラインに基づく非商用の試作利用。商用許諾は未取得）\n画像生成: ComfyUI / Anima Base v1.0 / 小春六花 LoRA / anima-style LoRA（試作候補。画風・権利は確認中）\n\n数値・画像・文言は調整中であり、正式版とは異なります。"


func _open_help() -> void:
	if not is_instance_valid(_help_dialog):
		_help_dialog = _make_text_dialog("遊び方", HELP_TEXT)
	_help_dialog.popup_centered(Vector2i(640, 520))


func _open_credits() -> void:
	if not is_instance_valid(_credits_dialog):
		_credits_dialog = _make_text_dialog("クレジット", CREDITS_TEXT)
	_credits_dialog.popup_centered(Vector2i(600, 360))


func _make_text_dialog(title_text: String, body: String) -> AcceptDialog:
	var dialog := AcceptDialog.new()
	dialog.visible = false
	dialog.title = Locale.translate_text(title_text)
	dialog.ok_button_text = Locale.translate_text("閉じる")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var label := make_label(body, 16)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	scroll.add_child(label)
	dialog.add_child(scroll)
	add_child(dialog)
	return dialog


func _clear_title() -> void:
	if is_instance_valid(_title_root):
		remove_child(_title_root)
		_title_root.queue_free()
	_title_root = null


func _clear_game_ui() -> void:
	if is_instance_valid(_game_root):
		remove_child(_game_root)
		_game_root.queue_free()
	_game_root = null
	if is_instance_valid(_toast_panel):
		remove_child(_toast_panel)
		_toast_panel.queue_free()
	_toast_panel = null
	_toast_label = null
	_toast_portrait = null
	_toast_queue.clear()
	_toast_seen.clear()


func _start_new_game() -> void:
	if not is_instance_valid(_new_game_window):
		_build_new_game_window()
	_new_game_seed.text = "580217"
	_new_game_message.text = "フリープレイ / 難易度を選択"
	_new_game_map_option.select(0)
	_new_game_window.popup_centered(Vector2i(560, 430))


func _build_new_game_window() -> void:
	_new_game_window = Window.new()
	_add_window_backdrop(_new_game_window)
	_new_game_window.title = "新しいゲーム"
	_new_game_window.size = Vector2i(560, 430)
	_new_game_window.close_requested.connect(func() -> void: _new_game_window.hide())
	add_child(_new_game_window)
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_constant_override("separation", 12)
	_new_game_window.add_child(panel)
	panel.add_child(make_label("ゲームモード", 18))
	panel.add_child(make_label("開始マップ", 13))
	_new_game_map_option = OptionButton.new()
	_add_option_item(_new_game_map_option, "標準ビル（1F中心）")
	_new_game_map_option.set_item_metadata(0, "res://data/scenarios/freeplay_normal.json")
	_add_option_item(_new_game_map_option, "地下商業ビル（B1・1F）")
	_new_game_map_option.set_item_metadata(1, "res://data/scenarios/underground_commerce.json")
	panel.add_child(_new_game_map_option)
	_new_game_sandbox = CheckBox.new()
	_new_game_sandbox.text = Locale.translate_text("サンドボックス（資金・ランク制限なし）")
	panel.add_child(_new_game_sandbox)
	_new_game_disasters = CheckBox.new()
	_new_game_disasters.text = Locale.translate_text("災害イベントを有効にする（台風など）")
	_new_game_disasters.button_pressed = true
	panel.add_child(_new_game_disasters)
	_new_game_tutorial = CheckBox.new()
	_new_game_tutorial.text = Locale.translate_text("最初の手順ガイドを表示する（おすすめ）")
	_new_game_tutorial.button_pressed = true
	panel.add_child(_new_game_tutorial)
	panel.add_child(make_label("難易度", 13))
	_new_game_difficulty = OptionButton.new()
	_add_option_item(_new_game_difficulty, "Easy（資金1.5億・建設費0.8倍・需要1.15倍）")
	_new_game_difficulty.set_item_metadata(0, "easy")
	_add_option_item(_new_game_difficulty, "Normal（標準）")
	_new_game_difficulty.set_item_metadata(1, "normal")
	_new_game_difficulty.select(1)
	_add_option_item(_new_game_difficulty, "Hard（資金7000万・建設費1.2倍・需要0.85倍）")
	_new_game_difficulty.set_item_metadata(2, "hard")
	panel.add_child(_new_game_difficulty)
	panel.add_child(make_label("乱数シード", 13))
	_new_game_seed = LineEdit.new()
	_new_game_seed.text = "580217"
	_new_game_seed.placeholder_text = "整数"
	_new_game_seed.max_length = 12
	panel.add_child(_new_game_seed)
	_new_game_message = make_label("", 12)
	_new_game_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_new_game_message)
	var actions := HBoxContainer.new()
	_add_action(actions, "開始", _launch_new_game)
	_add_action(actions, "キャンセル", func() -> void: _new_game_window.hide())
	panel.add_child(actions)


func _launch_new_game() -> void:
	if not _new_game_seed.text.is_valid_int():
		_new_game_message.text = "乱数シードは整数で入力してください。"
		return
	var seed_value := int(_new_game_seed.text)
	var difficulty_id := str(_new_game_difficulty.get_item_metadata(_new_game_difficulty.selected))
	var difficulty := _difficulty_parameters(difficulty_id)
	difficulty["seed"] = seed_value
	difficulty["scenarioPath"] = str(_new_game_map_option.get_item_metadata(_new_game_map_option.selected))
	difficulty["difficultyId"] = difficulty_id
	difficulty["sandbox"] = _new_game_sandbox.button_pressed
	if not _new_game_disasters.button_pressed:
		difficulty["disasters"] = false
	_new_game_window.hide()
	_clear_title()
	_build_ui()
	var error := Game.new_game(difficulty)
	if not error.is_empty():
		_clear_game_ui()
		_show_title(_format_localized("ゲームを開始できませんでした: %s", [error]))
		return
	_after_new_game(not is_instance_valid(_new_game_tutorial) or _new_game_tutorial.button_pressed)


## First-play setup after a new game: start the docked guide (unless declined) and frame the site.
func _after_new_game(with_guide: bool = true) -> void:
	if with_guide and str(Game.sim.scenario.get("id", "")) not in ["traffic_challenge", "employment_tutorial"]:
		Game.start_tutorial()
	_refresh_guide()
	_fit_initial_site.call_deferred()


func _difficulty_parameters(difficulty_id: String) -> Dictionary:
	match difficulty_id:
		"easy":
			return {"initialCashYen": 150_000_000, "constructionCostMultiplier": 0.8, "demandMultiplier": 1.15}
		"hard":
			return {"initialCashYen": 70_000_000, "constructionCostMultiplier": 1.2, "demandMultiplier": 0.85}
		_:
			return {"initialCashYen": 100_000_000, "constructionCostMultiplier": 1.0, "demandMultiplier": 1.0}


func _continue_game() -> void:
	if not Game.has_save():
		_load_demo_tower()
		return
	_clear_title()
	_build_ui()
	var result: Dictionary = Game.load_game()
	if not result.success:
		_clear_game_ui()
		_show_title(_format_localized("セーブを読み込めませんでした: %s", [_reason_label(str(result.reasonCode))]))


## No save yet: open the demo tower (sandbox, ~20F with every facility type) for checking the game quickly.
## It is only loaded into memory; nothing is written until the player or autosave saves.
func _load_demo_tower() -> void:
	if not FileAccess.file_exists(DEMO_SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEMO_SAVE_PATH))
	if not parsed is Dictionary:
		return
	_clear_title()
	_build_ui()
	var result: Dictionary = Game.load_document(parsed)
	if not result.success:
		_clear_game_ui()
		_show_title(_format_localized("デモタワーを読み込めませんでした: %s", [_reason_label(str(result.reasonCode))]))
		return
	if is_instance_valid(_status_label):
		_status_label.text = Locale.translate_text("保存データが無いため、動作確認用のデモタワーを読み込みました。")


func _confirm_exit() -> void:
	if not is_instance_valid(_exit_dialog):
		_exit_dialog = Window.new()
		_add_window_backdrop(_exit_dialog)
		_exit_dialog.title = "ゲームを終了"
		_exit_dialog.size = Vector2i(460, 210)
		_exit_dialog.close_requested.connect(func() -> void: _exit_dialog.hide())
		add_child(_exit_dialog)
		var panel := VBoxContainer.new()
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_theme_constant_override("separation", 12)
		_exit_dialog.add_child(panel)
		panel.add_child(make_label("終了方法を選んでください。", 15))
		_exit_message = make_label("", 12)
		_exit_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(_exit_message)
		var actions := HBoxContainer.new()
		panel.add_child(actions)
		_exit_save_button = _add_action(actions, "保存して終了", _save_and_exit)
		_add_action(actions, "保存せず終了", func() -> void: get_tree().quit())
		_add_action(actions, "キャンセル", func() -> void: _exit_dialog.hide())
	_exit_message.text = ""
	_exit_save_button.disabled = Game.sim == null
	_exit_dialog.popup_centered()


func _save_and_exit() -> void:
	if Game.sim == null:
		return
	var result: Dictionary = Game.save_game()
	if result.success:
		get_tree().quit()
		return
	_exit_message.text = _format_localized("保存に失敗したため終了しませんでした: %s", [_reason_label(str(result.reasonCode))])


func _load_display_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return
	var width := int(config.get_value("display", "width", 1280))
	var height := int(config.get_value("display", "height", 720))
	var fullscreen := bool(config.get_value("display", "fullscreen", false))
	_locale_id = str(config.get_value("display", "locale", "ja"))
	if not Locale.set_locale(_locale_id):
		_locale_id = "ja"
		Locale.set_locale(_locale_id)
	_ui_scale_percent = int(config.get_value("display", "ui_scale_percent", 100))
	_resume_speed = int(config.get_value("simulation", "resume_speed", 1))
	if not [1, 2, 4, 8].has(_resume_speed):
		_resume_speed = 1
	Game.resume_speed = _resume_speed
	_autosave_minutes = int(config.get_value("save", "autosave_minutes", 5))
	_color_vision_assist = bool(config.get_value("accessibility", "color_vision_assist", false))
	_master_volume_percent = clampi(int(config.get_value("audio", "master_volume_percent", 100)), 0, 100)
	_apply_master_volume(_master_volume_percent)
	_notification_min_severity = int(config.get_value("notifications", "min_severity", 0))
	if not [0, 1, 2].has(_notification_min_severity):
		_notification_min_severity = 0
	_notification_toast_min_severity = int(config.get_value("notifications", "toast_min_severity", 2))
	if not [0, 1, 2, 3].has(_notification_toast_min_severity):
		_notification_toast_min_severity = 2
	_pause_on_serious_notification = bool(config.get_value("notifications", "pause_on_serious", false))
	Game.pause_on_serious_notifications = _pause_on_serious_notification
	if not [0, 5, 10, 15].has(_autosave_minutes):
		_autosave_minutes = 5
	_apply_display_settings(width, height, fullscreen)
	_apply_ui_scale(_ui_scale_percent)


func _open_settings() -> void:
	if not is_instance_valid(_settings_window):
		_build_settings_window()
	var current_size := DisplayServer.window_get_size()
	var current_mode := DisplayServer.window_get_mode()
	for index in _resolution_option.item_count:
		var size: Vector2i = _resolution_option.get_item_metadata(index)
		if size == current_size:
			_resolution_option.select(index)
			break
	_fullscreen_toggle.button_pressed = current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
	for index in _autosave_option.item_count:
		if int(_autosave_option.get_item_metadata(index)) == _autosave_minutes:
			_autosave_option.select(index)
			break
	for index in _ui_scale_option.item_count:
		if int(_ui_scale_option.get_item_metadata(index)) == _ui_scale_percent:
			_ui_scale_option.select(index)
			break
	for index in _language_option.item_count:
		if str(_language_option.get_item_metadata(index)) == _locale_id:
			_language_option.select(index)
			break
	for index in _resume_speed_option.item_count:
		if int(_resume_speed_option.get_item_metadata(index)) == _resume_speed:
			_resume_speed_option.select(index)
			break
	_color_vision_toggle.button_pressed = _color_vision_assist
	_pause_on_serious_toggle.button_pressed = _pause_on_serious_notification
	_master_volume_slider.set_value_no_signal(_master_volume_percent)
	_master_volume_value.text = "%d%%" % _master_volume_percent
	for index in _notification_level_option.item_count:
		if int(_notification_level_option.get_item_metadata(index)) == _notification_min_severity:
			_notification_level_option.select(index)
			break
	for index in _notification_toast_option.item_count:
		if int(_notification_toast_option.get_item_metadata(index)) == _notification_toast_min_severity:
			_notification_toast_option.select(index)
			break
	_settings_window.popup_centered(Vector2i(460, 680))


func _build_settings_window() -> void:
	_settings_window = Window.new()
	_add_window_backdrop(_settings_window)
	_settings_window.title = Locale.translate_text("設定")
	_settings_window.size = Vector2i(460, 680)
	_settings_window.close_requested.connect(func() -> void: _settings_window.hide())
	add_child(_settings_window)
	var window_content := VBoxContainer.new()
	window_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window_content.add_theme_constant_override("separation", 8)
	_settings_window.add_child(window_content)
	var settings_scroll := ScrollContainer.new()
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window_content.add_child(settings_scroll)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 8)
	settings_scroll.add_child(panel)
	panel.add_child(make_label("ウィンドウ", 15))
	panel.add_child(make_label("言語", 13))
	_language_option = OptionButton.new()
	_add_option_item(_language_option, "日本語")
	_language_option.set_item_metadata(0, "ja")
	_add_option_item(_language_option, "English")
	_language_option.set_item_metadata(1, "en")
	panel.add_child(_language_option)
	_resolution_option = OptionButton.new()
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		_add_option_item(_resolution_option, "%d×%d" % [size.x, size.y])
		_resolution_option.set_item_metadata(_resolution_option.item_count - 1, size)
	panel.add_child(_resolution_option)
	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.text = Locale.translate_text("フルスクリーン")
	panel.add_child(_fullscreen_toggle)
	panel.add_child(make_label("主音量", 13))
	var volume_row := HBoxContainer.new()
	_master_volume_slider = HSlider.new()
	_master_volume_slider.min_value = 0
	_master_volume_slider.max_value = 100
	_master_volume_slider.step = 1
	_master_volume_slider.value = _master_volume_percent
	_master_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_master_volume_value = make_label("%d%%" % _master_volume_percent, 13)
	_master_volume_value.custom_minimum_size.x = 48
	_master_volume_slider.value_changed.connect(func(value: float) -> void: _master_volume_value.text = "%d%%" % int(value))
	volume_row.add_child(_master_volume_slider)
	volume_row.add_child(_master_volume_value)
	panel.add_child(volume_row)
	panel.add_child(make_label("UI倍率", 13))
	_ui_scale_option = OptionButton.new()
	for scale_percent in [80, 100, 125, 150]:
		_add_option_item(_ui_scale_option, "%d%%" % scale_percent)
		_ui_scale_option.set_item_metadata(_ui_scale_option.item_count - 1, scale_percent)
	panel.add_child(_ui_scale_option)
	panel.add_child(make_label("停止中の再開速度（ロード時はセーブ値を使用）", 13))
	_resume_speed_option = OptionButton.new()
	for speed in [1, 2, 4, 8]:
		_add_option_item(_resume_speed_option, _format_localized("%d倍速", [speed]))
		_resume_speed_option.set_item_metadata(_resume_speed_option.item_count - 1, speed)
	panel.add_child(_resume_speed_option)
	panel.add_child(make_label("自動保存（実時間）", 13))
	_autosave_option = OptionButton.new()
	for option in [{"label": "無効", "minutes": 0}, {"label": "5分ごと", "minutes": 5}, {"label": "10分ごと", "minutes": 10}, {"label": "15分ごと", "minutes": 15}]:
		_add_option_item(_autosave_option, str(option.label))
		_autosave_option.set_item_metadata(_autosave_option.item_count - 1, int(option.minutes))
	panel.add_child(_autosave_option)
	_color_vision_toggle = CheckButton.new()
	_color_vision_toggle.text = Locale.translate_text("色覚補助（状態記号と高コントラスト）")
	panel.add_child(_color_vision_toggle)
	panel.add_child(make_label("通知履歴の最低表示レベル", 13))
	_notification_level_option = OptionButton.new()
	for option in [{"label": "すべて", "level": 0}, {"label": "注意以上", "level": 1}, {"label": "重大のみ", "level": 2}]:
		_add_option_item(_notification_level_option, str(option.label))
		_notification_level_option.set_item_metadata(_notification_level_option.item_count - 1, int(option.level))
	panel.add_child(_notification_level_option)
	panel.add_child(make_label("画面通知の頻度", 13))
	_notification_toast_option = OptionButton.new()
	for option in [{"label": "すべて", "level": 0}, {"label": "注意以上", "level": 1}, {"label": "重大のみ", "level": 2}, {"label": "表示しない", "level": 3}]:
		_add_option_item(_notification_toast_option, str(option.label))
		_notification_toast_option.set_item_metadata(_notification_toast_option.item_count - 1, int(option.level))
	panel.add_child(_notification_toast_option)
	_pause_on_serious_toggle = CheckButton.new()
	_pause_on_serious_toggle.text = Locale.translate_text("重大通知で一時停止")
	panel.add_child(_pause_on_serious_toggle)
	var actions := HBoxContainer.new()
	_add_action(actions, "適用", _apply_settings)
	_add_action(actions, "キャンセル", func() -> void: _settings_window.hide())
	window_content.add_child(actions)


func _apply_settings() -> void:
	if _resolution_option.selected < 0:
		return
	var size: Vector2i = _resolution_option.get_item_metadata(_resolution_option.selected)
	var fullscreen := _fullscreen_toggle.button_pressed
	var ui_scale_percent := int(_ui_scale_option.get_item_metadata(_ui_scale_option.selected)) if _ui_scale_option.selected >= 0 else 100
	var resume_speed := int(_resume_speed_option.get_item_metadata(_resume_speed_option.selected)) if _resume_speed_option.selected >= 0 else 1
	var autosave_minutes := int(_autosave_option.get_item_metadata(_autosave_option.selected)) if _autosave_option.selected >= 0 else 5
	var notification_min_severity := int(_notification_level_option.get_item_metadata(_notification_level_option.selected)) if _notification_level_option.selected >= 0 else 0
	var notification_toast_min_severity := int(_notification_toast_option.get_item_metadata(_notification_toast_option.selected)) if _notification_toast_option.selected >= 0 else 1
	var pause_on_serious_notification := _pause_on_serious_toggle.button_pressed
	var master_volume_percent := clampi(int(_master_volume_slider.value), 0, 100)
	var locale_id := str(_language_option.get_item_metadata(_language_option.selected)) if _language_option.selected >= 0 else "ja"
	var locale_changed := locale_id != _locale_id
	_apply_display_settings(size.x, size.y, fullscreen)
	var config := ConfigFile.new()
	config.set_value("display", "width", size.x)
	config.set_value("display", "height", size.y)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "ui_scale_percent", ui_scale_percent)
	config.set_value("display", "locale", locale_id)
	config.set_value("simulation", "resume_speed", resume_speed)
	config.set_value("save", "autosave_minutes", autosave_minutes)
	config.set_value("accessibility", "color_vision_assist", _color_vision_toggle.button_pressed)
	config.set_value("notifications", "min_severity", notification_min_severity)
	config.set_value("notifications", "toast_min_severity", notification_toast_min_severity)
	config.set_value("notifications", "pause_on_serious", pause_on_serious_notification)
	config.set_value("audio", "master_volume_percent", master_volume_percent)
	var error := config.save("user://settings.cfg")
	if error == OK:
		_locale_id = locale_id
		Locale.set_locale(locale_id)
		_ui_scale_percent = ui_scale_percent
		_apply_ui_scale(ui_scale_percent)
		_resume_speed = resume_speed
		Game.resume_speed = resume_speed
		_autosave_minutes = autosave_minutes
		_color_vision_assist = _color_vision_toggle.button_pressed
		_notification_min_severity = notification_min_severity
		_notification_toast_min_severity = notification_toast_min_severity
		_pause_on_serious_notification = pause_on_serious_notification
		Game.pause_on_serious_notifications = pause_on_serious_notification
		_master_volume_percent = master_volume_percent
		_apply_master_volume(master_volume_percent)
		_toast_queue.clear()
		_autosave_elapsed = 0.0
		_refresh_notification_list()
		if is_instance_valid(_world_view):
			_redraw_world()
	_settings_window.hide()
	if error != OK:
		if is_instance_valid(_status_label):
			_status_label.text = "設定の保存に失敗しました。"
	elif locale_changed and get_tree().current_scene == self:
		get_tree().reload_current_scene()


func _apply_master_volume(volume_percent: int) -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus < 0:
		return
	AudioServer.set_bus_volume_db(master_bus, -80.0 if volume_percent <= 0 else linear_to_db(float(volume_percent) / 100.0))


func _apply_display_settings(width: int, height: int, fullscreen: bool) -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(width, height))


func _apply_ui_scale(scale_percent: int) -> void:
	if not [80, 100, 125, 150].has(scale_percent):
		scale_percent = 100
	_ui_scale_percent = scale_percent
	get_tree().root.content_scale_factor = float(scale_percent) / 100.0
	_queue_auto_fit_panels()


## SCREEN_FLOW_SPEC / UI_DESIGN_SYSTEM: on small screens or large UI scales the side panels fold so the
## building view keeps priority. Runs only on window-size or UI-scale changes, so a panel the player
## reopens afterwards stays open until the next change.
func _queue_auto_fit_panels() -> void:
	if not _auto_fit_pending:
		_auto_fit_pending = true
		_auto_fit_panels.call_deferred()


func _auto_fit_panels() -> void:
	_auto_fit_pending = false
	if not is_instance_valid(_world_view) or not is_instance_valid(_game_root):
		return
	for panel_index in 2:
		await get_tree().process_frame
		if not is_instance_valid(_world_view):
			return
		var width := get_viewport().get_visible_rect().size.x
		if _world_view.size.x >= width * AUTO_FIT_MIN_WORLD_RATIO:
			return
		if is_instance_valid(_right_panel_scroll) and _right_panel_scroll.visible:
			_toggle_right_panel()
		elif is_instance_valid(_left_panel_scroll) and _left_panel_scroll.visible:
			_toggle_left_panel()


func _build_ui() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	_game_root = holder
	# The world view spans the whole width between the HUD and the build bar and paints its own sky and
	# city, so the title illustration is no longer shown behind the game (GAMEPLAY_UI_REDESIGN_V09).
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = UiTheme.BACKGROUND
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(backdrop)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	holder.add_child(root)
	_build_notification_toast()
	# UI-02: a flow container wraps the header onto a second line at 1280x720 / UI scale 125-150 %
	# instead of pushing the speed buttons off-screen.
	var header := HFlowContainer.new()
	header.custom_minimum_size.y = 52
	header.add_theme_constant_override("h_separation", 10)
	header.add_theme_constant_override("v_separation", 4)
	var header_panel := PanelContainer.new()
	var header_style := UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 8)
	header_style.content_margin_top = 6
	header_style.content_margin_bottom = 4
	header_panel.add_theme_stylebox_override("panel", header_style)
	header_panel.add_child(header)
	root.add_child(header_panel)
	_clock_label = make_label("Day 1 平日 06:00", 18)
	_cash_label = make_label("¥100,000,000", 18)
	_profit_label = make_label("日次利益 —", 18)
	_population_label = make_label("人口 0 / 館内 0", 18)
	_rank_label = make_label("RANK 1", 18)
	# Console-style HUD: one white pill holding the key numbers (big bold values, small captions), and
	# the speed controls in their own pill. No title logo in play: the screen goes to the tower.
	var stats_pill := PanelContainer.new()
	stats_pill.add_theme_stylebox_override("panel", UiTheme.pill(UiTheme.PANEL_GLASS, 22, 12.0))
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 6)
	stats_pill.add_child(stats_row)
	var chips := [["日時", _clock_label, "calendar"], ["資金", _cash_label, "coins"], ["前日利益", _profit_label, "chart"], ["人口", _population_label, "people"], ["ランク", _rank_label, "star"]]
	for index in chips.size():
		if index > 0:
			var separator := ColorRect.new()
			separator.custom_minimum_size = Vector2(1, 30)
			separator.color = UiTheme.BORDER
			separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stats_row.add_child(separator)
		stats_row.add_child(UiTheme.hud_chip(chips[index][0], chips[index][1], chips[index][2]))
	header.add_child(stats_pill)
	_left_panel_toggle = Button.new()
	_left_panel_toggle.tooltip_text = "建設パネルを折りたたむ"
	_left_panel_toggle.custom_minimum_size = Vector2(40, 40)
	_left_panel_toggle.add_child(_panel_toggle_icon("left"))
	_left_panel_toggle.pressed.connect(_toggle_left_panel)
	_right_panel_toggle = Button.new()
	_right_panel_toggle.tooltip_text = "状況パネルを折りたたむ"
	_right_panel_toggle.custom_minimum_size = Vector2(40, 40)
	_right_panel_toggle.add_child(_panel_toggle_icon("right"))
	_right_panel_toggle.pressed.connect(_toggle_right_panel)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var speed_pill := PanelContainer.new()
	speed_pill.add_theme_stylebox_override("panel", UiTheme.pill(UiTheme.PANEL_GLASS, 22, 6.0))
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 2)
	speed_pill.add_child(speed_row)
	header.add_child(speed_pill)
	for value in Game.SPEEDS:
		var button := Button.new()
		button.text = "停止" if value == 0 else "%d×" % value
		button.custom_minimum_size = Vector2(44, 40)  # main controls >= 40 px (SCREEN_FLOW_SPEC 5)
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_stylebox_override("normal", UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 16, 0, 6))
		button.add_theme_stylebox_override("hover", UiTheme.box(Color("#E3F3FC"), Color(0, 0, 0, 0), 16, 0, 6))
		button.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.HIGHLIGHT, Color(0, 0, 0, 0), 16, 0, 6))
		button.add_theme_stylebox_override("hover_pressed", UiTheme.box(UiTheme.HIGHLIGHT.lightened(0.15), Color(0, 0, 0, 0), 16, 0, 6))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.pressed.connect(func() -> void: Game.submit_command("SetSpeed", {"speed": value}))
		speed_row.add_child(button)
		_speed_buttons[value] = button
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	root.add_child(body)
	_stage = body
	_left_panel_scroll = ScrollContainer.new()
	_left_panel_scroll.custom_minimum_size.x = 300
	_float_panel(_left_panel_scroll, true, 300.0)
	# Content must fit the panel width; otherwise long help text widens the VBox and centred button
	# labels scroll out of view (UI-02).
	_left_panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_left_panel_scroll)
	var left_panel := VBoxContainer.new()
	left_panel.custom_minimum_size.x = 300
	left_panel.add_theme_constant_override("separation", 8)
	left_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 8))
	_left_panel_scroll.add_child(left_panel)
	_guide_panel = load("res://src/ui/guide_panel.gd").new()
	_guide_panel.try_requested.connect(_on_guide_try)
	_guide_panel.skip_requested.connect(_on_guide_skip)
	_guide_panel.finish_requested.connect(_on_guide_finish)
	_guide_panel.visible = false
	left_panel.add_child(_guide_panel)
	_assistant_panel = load("res://src/ui/assistant_panel.gd").new()
	_assistant_panel.compact = true
	_tool_label = make_label("ツール: 選択・調査", 14)
	_tool_label.add_theme_color_override("font_color", UiTheme.GOLD)
	_advanced_toggle = Button.new()
	_advanced_toggle.text = Locale.translate_text("詳細ツール ▸")
	_advanced_toggle.custom_minimum_size.y = 36
	_advanced_toggle.pressed.connect(_toggle_advanced_tools)
	left_panel.add_child(_advanced_toggle)
	_advanced_tools = VBoxContainer.new()
	_advanced_tools.add_theme_constant_override("separation", 8)
	_advanced_tools.visible = false
	left_panel.add_child(_advanced_tools)
	var advanced := _advanced_tools
	_add_action(advanced, "チュートリアルを開く", _open_tutorial)
	_add_action(advanced, "選択・調査", func() -> void: _set_tool("select"))
	_add_action(advanced, "床をドラッグ建設", func() -> void: _set_tool("floor"))
	_add_action(advanced, "施設をプレビュー配置", func() -> void: _set_tool("facility"))
	var floor_row := HBoxContainer.new()
	floor_row.add_child(make_label("対象階", 12))
	_floor_selector = SpinBox.new()
	_floor_selector.min_value = -3
	_floor_selector.max_value = 10
	_floor_selector.value = 1
	_floor_selector.step = 1
	_floor_selector.custom_minimum_size.x = 92
	_floor_selector.value_changed.connect(_on_floor_selector_changed)
	floor_row.add_child(_floor_selector)
	advanced.add_child(floor_row)
	_facility_category_option = OptionButton.new()
	_facility_category_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_facility_category_option.item_selected.connect(func(_index: int) -> void: _refresh_facility_cards())
	advanced.add_child(_facility_category_option)
	_facility_search = LineEdit.new()
	_facility_search.placeholder_text = "施設名・IDで検索"
	_facility_search.text_changed.connect(_on_facility_search_changed)
	advanced.add_child(_facility_search)
	advanced.add_child(make_label("交通設備", 12))
	_transport_option = OptionButton.new()
	_transport_option.item_selected.connect(_on_transport_option_selected)
	advanced.add_child(_transport_option)
	_add_action(advanced, "交通設備をプレビュー配置", _activate_transport_tool)
	var facility_cards_scroll := ScrollContainer.new()
	facility_cards_scroll.custom_minimum_size.y = 250
	facility_cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	advanced.add_child(facility_cards_scroll)
	_facility_cards = VBoxContainer.new()
	_facility_cards.add_theme_constant_override("separation", 5)
	facility_cards_scroll.add_child(_facility_cards)
	_add_action(advanced, "1F床を40～51セル拡張", _build_sample_floor)
	_add_action(advanced, "1Fにオフィスを建設", func() -> void: _build_office_on_floor(1))
	_add_action(advanced, "2F床を40～51セル建設", func() -> void: _build_floor_at(2, 40, 51))
	_add_action(advanced, "2Fにオフィスを建設", func() -> void: _build_office_on_floor(2))
	_add_action(advanced, "EV管理・停止階", _open_elevator_editor)
	_add_action(advanced, "B1床を24～39セル建設", func() -> void: _build_floor_at(-1, 24, 39))
	_add_action(advanced, "保存", _save_game)
	_add_action(advanced, "読み込み", _load_game)
	var controls_help := make_label("床: 左ドラッグで範囲指定。施設/交通: 対象位置を左クリックで配置。交通は階段または一般EVを選び、対象階の隣階と接続します。既設EVは選択後に上下階へ延長できます。右クリック/Escでプレビュー解除。\nホイール:ズーム / 中ボタンまたはSpace+ドラッグ:パン", 12)
	controls_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advanced.add_child(controls_help)
	_world_view = Control.new()
	_world_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_view.draw.connect(func() -> void: pass)  # the world view itself draws nothing; see the static cache below
	# Static layer cache: the building, interiors, background and labels are drawn into a SubViewport only when
	# their signature changes; every frame the GPU then draws one texture instead of thousands of commands.
	_static_viewport = SubViewport.new()
	_static_viewport.disable_3d = true
	_static_viewport.transparent_bg = false
	_static_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_static_viewport.size = Vector2i(64, 64)
	_static_canvas = Control.new()
	_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_canvas.draw.connect(_draw_world)
	_static_viewport.add_child(_static_canvas)
	_world_view.add_child(_static_viewport)
	_static_view = TextureRect.new()
	_static_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_static_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_static_view.stretch_mode = TextureRect.STRETCH_SCALE
	_static_view.texture = _static_viewport.get_texture()
	_world_view.add_child(_static_view)
	_world_view.resized.connect(_resize_static_cache)
	# Dynamic layer on top of the static world drawing (people, EV cars, weather, effects, previews).
	_world_overlay = Control.new()
	_world_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_overlay.draw.connect(_draw_world_overlay)
	_world_view.add_child(_world_overlay)
	# People above the elevator layer, effects on top of everything.
	_people_overlay = Control.new()
	_people_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_people_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_people_overlay.draw.connect(_draw_people_overlay)
	_people_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # downscaled sprites
	_world_view.add_child(_people_overlay)
	_fx_overlay = Control.new()
	_fx_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_draw_fx_overlay)
	_world_view.add_child(_fx_overlay)
	_world_view.clip_contents = true  # background art must not paint under the side panels
	_world_view.gui_input.connect(_on_world_input)
	body.add_child(_world_view)
	body.move_child(_world_view, 0)
	_build_overlay_panels()
	_right_panel_scroll = ScrollContainer.new()
	_right_panel_scroll.custom_minimum_size.x = 320
	_float_panel(_right_panel_scroll, false, 320.0)
	_right_panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_right_panel_scroll)
	var right_panel := VBoxContainer.new()
	right_panel.custom_minimum_size.x = 310
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_constant_override("separation", 8)
	_right_panel_scroll.add_child(right_panel)
	_hint_panel = load("res://src/ui/hint_panel.gd").new()
	_hint_panel.visible = false
	right_panel.add_child(_hint_panel)
	_ev_panel = load("res://src/ui/ev_panel.gd").new()
	_ev_panel.visible = false
	_ev_panel.reason_labeler = _reason_label
	_ev_panel.message.connect(func(text: String) -> void: _status_label.text = Locale.translate_text(text))
	_ev_panel.build_more.connect(func() -> void:
		_build_bar.highlight("transport", "elevator_standard", "basic")
		_on_build_pick("transport", "elevator_standard"))
	_ev_panel.open_details.connect(_open_elevator_details)
	_ev_panel.focus_shaft.connect(func(shaft_id: int) -> void:
		if Game.sim.shafts.has(shaft_id):
			_focus_floor(int(Game.sim.shafts[shaft_id].floor)))
	_ev_panel.closed.connect(func() -> void: _redraw_world())
	right_panel.add_child(_ev_panel)
	_facility_card = load("res://src/ui/facility_card.gd").new()
	_facility_card.visible = false
	_facility_card.open_tenants.connect(func() -> void: _open_dashboard(2))
	right_panel.add_child(_facility_card)
	var status_box := PanelContainer.new()
	status_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_GLASS, Color(UiTheme.BORDER, 0.9), 14, 1, 12))
	right_panel.add_child(status_box)
	var status_column := VBoxContainer.new()
	status_column.add_theme_constant_override("separation", 6)
	status_box.add_child(status_column)
	right_panel = status_column
	_status_box = status_box
	_simulation_delay_label = make_label("", 14)
	_simulation_delay_label.add_theme_color_override("font_color", Color("#ffd166"))
	_simulation_delay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_simulation_delay_label.visible = false
	_status_label = make_label("床・施設を建設して都市を作りましょう。", 14)
	_status_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_label = make_label("施設または床を選択すると詳細を表示します。", 13)
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_panel.add_child(_details_label)
	_remove_button = Button.new()
	_remove_button.text = "選択施設を撤去"
	_remove_button.pressed.connect(_confirm_remove_selected)
	_remove_button.visible = false
	right_panel.add_child(_remove_button)
	_facility_state_button = _add_action(right_panel, "施設を閉鎖", _toggle_selected_facility_state)
	_facility_state_button.visible = false
	_extend_shaft_up_button = _add_action(right_panel, "選択EVを上へ延長", func() -> void: _extend_selected_shaft(true))
	_extend_shaft_up_button.visible = false
	_extend_shaft_down_button = _add_action(right_panel, "選択EVを下へ延長", func() -> void: _extend_selected_shaft(false))
	_extend_shaft_down_button.visible = false
	_remove_dialog = ConfirmationDialog.new()
	_remove_dialog.title = "撤去確認"
	_remove_dialog.confirmed.connect(_remove_selected)
	add_child(_remove_dialog)
	_facility_close_dialog = ConfirmationDialog.new()
	_facility_close_dialog.title = "施設を閉鎖"
	_facility_close_dialog.confirmed.connect(_confirm_close_selected_facility)
	add_child(_facility_close_dialog)
	_build_elevator_editor()
	root.add_child(_build_status_strip())
	_build_bar = load("res://src/ui/build_bar.gd").new()
	_build_bar.pick.connect(_on_build_pick)
	root.add_child(_build_bar)
	_build_tool_rail()
	_build_bar.add_primary("経営", "chart", func() -> void: _open_dashboard(0))
	_build_bar.add_primary("交通", "elevator", _toggle_ev_panel)
	_build_bar.add_primary("イベント", "star", func() -> void: _open_management_tab(5))
	_build_bar.add_nav("分析", "eye", func() -> void: _open_management_tab(3))
	_build_bar.add_nav("遊び方", "book", _open_help)
	_build_bar.add_nav("設定", "gear", _open_settings)
	_build_bar.add_nav("終了", "power", _confirm_exit)


func _toggle_left_panel() -> void:
	if not is_instance_valid(_left_panel_scroll):
		return
	_left_panel_scroll.visible = not _left_panel_scroll.visible
	_left_panel_toggle.modulate = Color.WHITE if _left_panel_scroll.visible else Color(1, 1, 1, 0.5)
	_left_panel_toggle.tooltip_text = "建設パネルを折りたたむ" if _left_panel_scroll.visible else "建設パネルを展開する"


func _toggle_right_panel() -> void:
	if not is_instance_valid(_right_panel_scroll):
		return
	_right_panel_scroll.visible = not _right_panel_scroll.visible
	_right_panel_toggle.modulate = Color.WHITE if _right_panel_scroll.visible else Color(1, 1, 1, 0.5)
	_right_panel_toggle.tooltip_text = "状況パネルを折りたたむ" if _right_panel_scroll.visible else "状況パネルを展開する"


func _build_notification_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	# Narrow enough to clear the top-right assistant chip at 1280 px: alerts have one fixed place.
	_toast_panel.offset_left = -260.0
	_toast_panel.offset_right = 260.0
	_toast_panel.offset_top = 62.0
	_toast_panel.offset_bottom = 132.0
	_toast_panel.z_index = 100
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var toast_style := StyleBoxFlat.new()
	toast_style.bg_color = UiTheme.PANEL
	toast_style.content_margin_left = 12.0
	toast_style.content_margin_right = 12.0
	toast_style.content_margin_top = 8.0
	toast_style.content_margin_bottom = 8.0
	toast_style.border_color = UiTheme.BORDER
	toast_style.shadow_color = UiTheme.SHADOW
	toast_style.shadow_size = 8
	toast_style.set_border_width_all(1)
	toast_style.set_corner_radius_all(8)
	_toast_panel.add_theme_stylebox_override("panel", toast_style)
	var toast_content := HBoxContainer.new()
	toast_content.add_theme_constant_override("separation", 10)
	_toast_portrait = TextureRect.new()
	_toast_portrait.custom_minimum_size = Vector2(52.0, 52.0)
	_toast_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_toast_portrait.texture = load("res://assets/characters/koharu_rikka/reaction_b.png")
	_toast_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_portrait.visible = false
	toast_content.add_child(_toast_portrait)
	_toast_label = make_label("", 14)
	_toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_content.add_child(_toast_label)
	_toast_action_button = Button.new()
	_toast_action_button.text = "イベントへ"
	_toast_action_button.pressed.connect(func() -> void:
		_open_management_tab(5)
		_toast_panel.hide()
	)
	toast_content.add_child(_toast_action_button)
	_toast_panel.add_child(toast_content)
	add_child(_toast_panel)
	_toast_panel.hide()


func _open_tutorial() -> void:
	Game.start_tutorial()
	if not is_instance_valid(_tutorial_window):
		_build_tutorial_window()
	_refresh_tutorial()
	_tutorial_window.popup_centered(Vector2i(560, 420))


func _build_tutorial_window() -> void:
	_tutorial_window = Window.new()
	_add_window_backdrop(_tutorial_window)
	_tutorial_window.visible = false  # Window.new() is visible by default; open only via popup_centered
	_tutorial_window.title = "フリープレイガイド"
	_tutorial_window.size = Vector2i(560, 420)
	_tutorial_window.close_requested.connect(func() -> void: _tutorial_window.hide())
	add_child(_tutorial_window)
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_constant_override("separation", 10)
	_tutorial_window.add_child(panel)
	var guide_intro := HBoxContainer.new()
	guide_intro.add_theme_constant_override("separation", 12)
	_tutorial_portrait = TextureRect.new()
	_tutorial_portrait.custom_minimum_size = Vector2(112.0, 150.0)
	_tutorial_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tutorial_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tutorial_portrait.texture = load("res://assets/characters/koharu_rikka/reaction_b.png")
	guide_intro.add_child(_tutorial_portrait)
	var guide_text := VBoxContainer.new()
	guide_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tutorial_heading = make_label("", 18)
	_tutorial_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_text.add_child(_tutorial_heading)
	_tutorial_help = make_label("", 14)
	_tutorial_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_help.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide_text.add_child(_tutorial_help)
	guide_intro.add_child(guide_text)
	guide_intro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(guide_intro)
	_tutorial_progress_label = make_label("", 12)
	_tutorial_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_tutorial_progress_label)
	var actions := HBoxContainer.new()
	_tutorial_skip_step_button = _add_action(actions, "この項目を飛ばす", _skip_tutorial_step)
	_add_action(actions, "ガイドを終了", _finish_tutorial)
	_add_action(actions, "閉じる", func() -> void: _tutorial_window.hide())
	panel.add_child(actions)
	var challenge_actions := HBoxContainer.new()
	_tutorial_challenge_button = _add_action(challenge_actions, "交通チャレンジへ", _enter_or_return_traffic_challenge)
	_tutorial_employment_button = _add_action(challenge_actions, "T04出勤シナリオへ", _enter_or_return_employment_tutorial)
	_tutorial_trial_button = _add_action(challenge_actions, "基準トレースを開始", _run_traffic_challenge_trial)
	_tutorial_return_button = _add_action(challenge_actions, "フリープレイに戻る", _enter_or_return_traffic_challenge)
	panel.add_child(challenge_actions)
	var improvement_actions := HBoxContainer.new()
	_tutorial_improvement_button = _add_action(improvement_actions, "追加全階EVを建設", _add_challenge_elevator)
	panel.add_child(improvement_actions)


func _refresh_tutorial() -> void:
	if Game.sim == null:
		return
	var challenge_active := str(Game.sim.scenario.get("id", "")) == "traffic_challenge"
	var employment_tutorial_active := str(Game.sim.scenario.get("id", "")) == "employment_tutorial"
	var progress := Game.tutorial_progress()
	if not bool(progress.get("enabled", false)) and not challenge_active and not employment_tutorial_active:
		return
	if bool(progress.get("enabled", false)) and not challenge_active:
		_update_tutorial_world_steps(progress)
	progress = Game.tutorial_progress()
	if not is_instance_valid(_tutorial_window):
		return
	var completed: Array = progress.get("completed", [])
	var skipped: Array = progress.get("skipped", [])
	var current_index := -1
	for index in TUTORIAL_STEPS.size():
		var step_id := str(TUTORIAL_STEPS[index].id)
		if not completed.has(step_id) and not skipped.has(step_id):
			current_index = index
			break
	if current_index < 0:
		_tutorial_heading.text = "ガイド完了"
		_tutorial_help.text = "確認可能なガイド項目はすべて完了またはスキップしました。"
		_tutorial_skip_step_button.disabled = true
	else:
		var step: Dictionary = TUTORIAL_STEPS[current_index]
		_tutorial_heading.text = "%s / %s" % [step.id, step.title]
		_tutorial_help.text = str(step.help)
		_tutorial_skip_step_button.disabled = false
	_tutorial_challenge_button.visible = not challenge_active and current_index == 5
	_tutorial_employment_button.visible = not challenge_active and not employment_tutorial_active and current_index == 3
	_tutorial_trial_button.visible = challenge_active
	_tutorial_return_button.visible = challenge_active
	_tutorial_improvement_button.visible = challenge_active
	if employment_tutorial_active:
		var employment_status := Game.employment_tutorial_status()
		var employment_complete := bool(employment_status.get("complete", false))
		_tutorial_window.title = "入居と出勤チュートリアル"
		_tutorial_heading.text = "契約成立と会社員の出勤" if not employment_complete else "契約成立・出勤を確認"
		_tutorial_help.text = _format_localized("固定のオフィス契約を用意しました。ゲーム時間を進め、会社員がEVまたは階段で出勤する様子を確認してください。\n出勤中: %d人", [int(employment_status.get("workersAtWork", 0))])
		_tutorial_employment_button.visible = true
		_tutorial_employment_button.text = "戻ってT04を完了" if employment_complete else "元の都市へ戻る（T04は未完了）"
		_tutorial_skip_step_button.visible = false
		_tutorial_challenge_button.visible = false
		_tutorial_trial_button.visible = false
		_tutorial_return_button.visible = false
		_tutorial_improvement_button.visible = false
	elif challenge_active:
		_tutorial_window.title = "交通改善チャレンジ"
		var challenge_status := Game.traffic_challenge_status()
		var stage := str(challenge_status.get("stage", "ready"))
		var metrics: Dictionary = challenge_status.get("metrics", {})
		var baseline: Dictionary = challenge_status.get("baseline", {})
		if stage == "ready":
			_tutorial_heading.text = "固定トレース / 基準計測"
			_tutorial_help.text = "6F・1Fロビー・2〜6Fのオフィス・一般EV 1台で、24人を1秒間隔で目的階へ送り、出口まで戻します。まず基準を計測してください。"
			_tutorial_trial_button.text = "基準トレースを開始"
		elif stage in ["baseline_running", "comparison_running"] and not bool(challenge_status.get("trialComplete", false)):
			_tutorial_heading.text = "固定トレースを計測中"
			_tutorial_help.text = _format_localized("出発済み %d / %d 人。目的階への移動後、出口まで戻る往復を計測中です。", [int(challenge_status.arrivalsProcessed), int(challenge_status.arrivalTotal)])
			_tutorial_trial_button.text = "計測中…"
		elif stage == "baseline_running":
			_tutorial_heading.text = "基準結果 / 交通設備を改善"
			_tutorial_help.text = _format_localized("基準P95待ち %.1f秒、完了 %d、人の失敗 %d。交通設備を増設または接続変更してから、同じトレースを再実行してください。", [float(metrics.get("p95WaitSec", -1.0)), int(metrics.get("completed", 0)), int(metrics.get("failed", 0))])
			_tutorial_trial_button.text = "改善後トレースを実行"
		elif stage == "comparison_running" and bool(challenge_status.get("trialComplete", false)):
			_tutorial_heading.text = "比較結果"
			var investment := int(metrics.get("additionalInvestmentYen", 0))
			var passed := bool(challenge_status.get("improved", false))
			_tutorial_help.text = _format_localized("基準P95 %.1f秒 → 改善後 %.1f秒（%.0f%%）\n失敗 %d → %d / 追加投資 ¥%s\n%s", [
				float(baseline.get("p95WaitSec", -1.0)), float(metrics.get("p95WaitSec", -1.0)),
				100.0 * (1.0 - float(metrics.get("p95WaitSec", 0.0)) / maxf(0.001, float(baseline.get("p95WaitSec", 0.0)))),
				int(baseline.get("failed", 0)), int(metrics.get("failed", 0)), _format_yen(investment),
				"目標達成です。フリープレイへ戻るとT06が完了します。" if passed else "P95 30%改善・失敗率非増加・投資2,000万円以内を満たしていません。設備を調整して再試行できます。",
			])
			_tutorial_trial_button.text = "比較トレースを再試行"
		else:
			_tutorial_heading.text = "同じトレースで改善を比較"
			_tutorial_help.text = "同じ24人の到着順と目的階を往復で再生します。改善後のP95待ちを基準より30%以上減らし、失敗率を増やさず、追加投資を2,000万円以内に抑えると完了です。"
			_tutorial_trial_button.text = "基準トレースを開始" if stage == "ready" else "同じトレースを再実行"
		var extra_elevator_exists := false
		var extra_elevator_constructing := false
		for shaft in Game.sim.shafts.values():
			if int(shaft.x) == 37 and int(shaft.bottom) == 1 and int(shaft.top) == 6:
				extra_elevator_exists = true
				extra_elevator_constructing = str(shaft.lifecycle) == "Constructing"
		_tutorial_trial_button.disabled = (stage in ["baseline_running", "comparison_running"] and not bool(challenge_status.get("trialComplete", false))) or extra_elevator_constructing
		_tutorial_improvement_button.disabled = extra_elevator_exists or stage == "ready" or (stage in ["baseline_running", "comparison_running"] and not bool(challenge_status.get("trialComplete", false)))
		if extra_elevator_constructing:
			_tutorial_improvement_button.text = "追加全階EVの工事中"
		elif extra_elevator_exists:
			_tutorial_improvement_button.text = "追加全階EVは設置済み"
		elif stage == "ready":
			_tutorial_improvement_button.text = "基準計測後に全階EVを建設"
		elif stage in ["baseline_running", "comparison_running"] and not bool(challenge_status.get("trialComplete", false)):
			_tutorial_improvement_button.text = "トレース完了後に増設できます"
		else:
			_tutorial_improvement_button.text = "追加全階EVを建設"
		_tutorial_skip_step_button.visible = false
		_tutorial_return_button.text = "フリープレイに戻る"
	else:
		_tutorial_window.title = "フリープレイガイド"
		_tutorial_skip_step_button.visible = true
		_tutorial_return_button.visible = false
		_tutorial_trial_button.visible = false
		_tutorial_improvement_button.visible = false
		_tutorial_skip_step_button.disabled = current_index < 0
		_tutorial_challenge_button.text = "交通チャレンジへ" if current_index == 5 else "T06交通チャレンジ"
		_tutorial_challenge_button.disabled = current_index != 5
		_tutorial_employment_button.text = "契約・出勤確認シナリオへ" if current_index == 3 else "T04出勤シナリオ"
		_tutorial_employment_button.disabled = current_index != 3
	var progress_lines: Array[String] = []
	for step in TUTORIAL_STEPS:
		var step_id := str(step.id)
		var mark := "○"
		if completed.has(step_id):
			mark = "✓"
		elif skipped.has(step_id):
			mark = "↷"
		progress_lines.append("%s %s %s" % [mark, step_id, step.title])
	_tutorial_progress_label.text = "\n".join(PackedStringArray(progress_lines))


func _enter_or_return_traffic_challenge() -> void:
	if str(Game.sim.scenario.get("id", "")) == "traffic_challenge":
		var result := Game.return_from_traffic_challenge()
		if not result.success:
			_status_label.text = "フリープレイへ戻れません: %s" % _reason_label(str(result.reasonCode))
		else:
			_status_label.text = "フリープレイへ戻りました。"
			_tutorial_window.title = "フリープレイガイド"
		_refresh()
		return
	var error := Game.start_traffic_challenge()
	if not error.is_empty():
		_status_label.text = "交通チャレンジを開始できません: %s" % error
	else:
		_status_label.text = "交通改善チャレンジを開始しました。元のフリープレイは保持されています。"
		_tutorial_window.title = "交通改善チャレンジ"
		_refresh()


func _enter_or_return_employment_tutorial() -> void:
	if str(Game.sim.scenario.get("id", "")) == "employment_tutorial":
		var result := Game.return_from_employment_tutorial()
		if not result.success:
			_status_label.text = "元の都市へ戻れません: %s" % _reason_label(str(result.reasonCode))
		else:
			_status_label.text = "出勤チュートリアルから戻りました。" if Game.tutorial_progress().get("completed", []).has("T04") else "T04は未達成のまま元の都市へ戻りました。"
	else:
		var error := Game.start_employment_tutorial()
		if not error.is_empty():
			_status_label.text = "出勤チュートリアルを開始できません: %s" % _reason_label(error)
		else:
			_status_label.text = "契約と出勤の専用シナリオを開始しました。元の都市は保持されています。"
	_refresh()


func _run_traffic_challenge_trial() -> void:
	var result := Game.begin_traffic_challenge_trial()
	if not result.success:
		_tutorial_help.text = "トレースを開始できません: %s" % _reason_label(str(result.reasonCode))
	else:
		_tutorial_help.text = "固定24人トレースを開始しました。時間を進めて全員の移動を完了してください。"
	_refresh_tutorial()


func _add_challenge_elevator() -> void:
	var result := Game.add_traffic_challenge_elevator()
	if not result.success:
		_tutorial_help.text = "EVを建設できません: %s" % _reason_label(str(result.reasonCode))
	else:
		_status_label.text = "全階EVの工事を開始しました。費用: ¥%s" % _format_yen(int(result.costYen))
		_tutorial_help.text = "全階EVの工事中です。工事完了後、同じ24人トレースを再実行してください。"
	_refresh_tutorial()


func _update_tutorial_world_steps(progress: Dictionary) -> void:
	var completed: Array = progress.get("completed", [])
	for step in TUTORIAL_STEPS:
		var step_id := str(step.id)
		if completed.has(step_id) or progress.get("skipped", []).has(step_id):
			continue
		if _tutorial_world_condition(step_id):
			Game.mark_tutorial_step(step_id)
			completed.append(step_id)


func _tutorial_world_condition(step_id: String) -> bool:
	var sim = Game.sim
	match step_id:
		"T01":
			var row: Array = sim.floors.get(2, [])
			var continuous := 0
			for cell_value in row:
				continuous = continuous + 1 if int(cell_value) > 0 else 0
				if continuous >= 16:
					return true
			return false
		"T02", "T03":
			for facility in sim.facilities.values():
				if str(facility.definitionId) != "office":
					continue
				if str(facility.state) == "Constructing" or int(facility.get("remainingMs", 0)) > 0:
					continue
				if step_id == "T02":
					return true
				if float(facility.get("accessSec", -1.0)) >= 0.0:
					return true
			return false
		"T04":
			if str(sim.scenario.get("id", "")) != "employment_tutorial":
				return false
			return bool(Game.employment_tutorial_status().get("complete", false))
		"T07":
			var operating_categories := {}
			for facility in sim.facilities.values():
				if str(facility.state) == "Operating":
					var definition: Dictionary = sim.definitions[str(facility.definitionId)]
					operating_categories[str(definition.category)] = true
			return operating_categories.has("food") and operating_categories.has("residential")
	return false


func _skip_tutorial_step() -> void:
	var progress := Game.tutorial_progress()
	var completed: Array = progress.get("completed", [])
	var skipped: Array = progress.get("skipped", [])
	for step in TUTORIAL_STEPS:
		var step_id := str(step.id)
		if not completed.has(step_id) and not skipped.has(step_id):
			Game.skip_tutorial_step(step_id)
			break
	_refresh_tutorial()


func _finish_tutorial() -> void:
	Game.skip_tutorial()
	_tutorial_window.hide()


func _bind_world() -> void:
	if Game.sim == null:
		return
	_floor_selector.min_value = Game.sim.min_floor
	_floor_selector.max_value = Game.sim.max_floor
	var selected_floor := clampf(_floor_selector.value, Game.sim.min_floor, Game.sim.max_floor)
	_floor_selector.set_value_no_signal(selected_floor)
	_facility_ids.clear()
	_transport_ids.clear()
	_facility_category_option.clear()
	_transport_option.clear()
	_add_option_item(_facility_category_option, "全カテゴリ")
	_facility_category_option.set_item_metadata(0, "")
	var definition_ids: Array = Game.sim.definitions.keys()
	definition_ids.sort()
	var categories: Dictionary = {}
	for definition_id in definition_ids:
		var definition: Dictionary = Game.sim.definitions[definition_id]
		if str(definition.lifecycleKind) == "transport":
			_transport_ids.append(str(definition_id))
			continue
		categories[str(definition.category)] = true
		_facility_ids.append(str(definition_id))
	var category_ids: Array = categories.keys()
	category_ids.sort()
	for category_id in category_ids:
		var category_index := _facility_category_option.item_count
		_add_option_item(_facility_category_option, _facility_category_label(str(category_id)))
		_facility_category_option.set_item_metadata(category_index, str(category_id))
	_transport_ids.sort()
	for transport_id in _transport_ids:
		var transport_definition: Dictionary = Game.sim.definitions[transport_id]
		_add_option_item(_transport_option, str(transport_definition.name))
		_transport_option.set_item_metadata(_transport_option.item_count - 1, transport_id)
	if not _transport_ids.has(_selected_transport_id) and not _transport_ids.is_empty():
		_selected_transport_id = _transport_ids[0]
	if not _transport_ids.is_empty():
		_transport_option.select(_transport_ids.find(_selected_transport_id))
	if not _facility_ids.is_empty() and not _facility_ids.has(_selected_definition_id):
		_selected_definition_id = _facility_ids[0]
	_facility_category_option.select(0)
	_refresh_facility_cards()
	if is_instance_valid(_build_bar):
		_build_bar.bind(Game.sim)
	_bind_shafts()
	_refresh()


func _on_facility_search_changed(_text: String) -> void:
	_refresh_facility_cards()


func _select_facility_card(definition_id: String) -> void:
	if not _facility_ids.has(definition_id):
		return
	_selected_definition_id = definition_id
	_refresh_facility_cards()
	if _active_tool == "facility":
		_refresh_preview()


func _refresh_facility_cards() -> void:
	if Game.sim == null or not is_instance_valid(_facility_cards):
		return
	for child in _facility_cards.get_children():
		_facility_cards.remove_child(child)
		child.queue_free()
	_facility_card_group = ButtonGroup.new()
	var selected_category := ""
	if _facility_category_option.selected >= 0:
		selected_category = str(_facility_category_option.get_item_metadata(_facility_category_option.selected))
	var query := _facility_search.text.strip_edges().to_lower()
	var definitions: Array = Game.sim.definitions.values()
	definitions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("name", a.id)) < str(b.get("name", b.id))
	)
	var visible_count := 0
	for definition in definitions:
		var definition_id := str(definition.id)
		var category := str(definition.category)
		if str(definition.lifecycleKind) == "transport":
			continue
		if not selected_category.is_empty() and category != selected_category:
			continue
		var name := str(definition.get("name", definition_id))
		if not query.is_empty() and not name.to_lower().contains(query) and not definition_id.to_lower().contains(query):
			continue
		var unlock_rank := int(definition.get("unlockRank", 1))
		var locked: bool = int(Game.sim.rank) < unlock_rank and not Game.sim.all_unlocked
		var asset_text := "画像: %s" % str(definition.get("assetId", "")) if not str(definition.get("assetId", "")).is_empty() else "画像:未登録"
		var lock_text := "解放済み" if not locked else "解放:ランク%d" % unlock_rank
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		var select_button := Button.new()
		select_button.toggle_mode = true
		select_button.button_group = _facility_card_group
		select_button.button_pressed = definition_id == _selected_definition_id
		select_button.disabled = locked
		select_button.text = name
		select_button.pressed.connect(Callable(self, "_select_facility_card").bind(definition_id))
		card.add_child(select_button)
		var details := make_label("%d×%dセル  建設 ¥%s\n維持 ¥%s/日  %s  %s" % [
			int(definition.widthCells), int(definition.heightFloors),
			_format_yen(int(round(float(definition.buildCostYen) * float(Game.sim.scenario.get("constructionCostMultiplier", 1.0))))), _format_yen(int(definition.fixedCostYenPerDay)),
			lock_text, asset_text,
		], 11)
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(details)
		_facility_cards.add_child(card)
		visible_count += 1
	if visible_count == 0:
		_facility_cards.add_child(make_label("条件に合う施設がありません。", 13))


func _facility_category_label(category: String) -> String:
	var labels := {
		"office": "オフィス", "residential": "住宅", "public": "公共",
		"retail": "小売", "food": "飲食", "management": "管理",
		"utility": "設備",
	}
	return str(labels.get(category, category))


func _build_elevator_editor() -> void:
	_elevator_window = Window.new()
	_add_window_backdrop(_elevator_window)
	_elevator_window.visible = false  # Window.new() is visible by default; open only via popup_centered
	_elevator_window.title = "EV管理 / 停止階"
	_elevator_window.size = Vector2i(480, 620)
	_elevator_window.close_requested.connect(_cancel_elevator_edit)
	add_child(_elevator_window)
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_constant_override("separation", 10)
	_elevator_window.add_child(panel)
	panel.add_child(make_label("対象シャフト", 14))
	_shaft_selector = OptionButton.new()
	_shaft_selector.item_selected.connect(func(_index: int) -> void: _refresh_elevator_editor())
	panel.add_child(_shaft_selector)
	_shaft_summary = make_label("", 13)
	_shaft_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_shaft_summary)
	var presets := HBoxContainer.new()
	_add_action(presets, "全階", func() -> void: _set_elevator_stop_preset("all"))
	_add_action(presets, "低層", func() -> void: _set_elevator_stop_preset("low"))
	_add_action(presets, "高層", func() -> void: _set_elevator_stop_preset("high"))
	panel.add_child(presets)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	_stops_container = VBoxContainer.new()
	scroll.add_child(_stops_container)
	_shaft_validation = make_label("停止階の変更は適用まで運行に影響しません。", 13)
	_shaft_validation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_shaft_validation)
	var actions := HBoxContainer.new()
	_add_action(actions, "適用", _apply_elevator_stops)
	_add_action(actions, "取消", _cancel_elevator_edit)
	panel.add_child(actions)
	_build_management_window()


func _build_management_window() -> void:
	_management_window = Window.new()
	_add_window_backdrop(_management_window)
	_management_window.visible = false  # Window.new() is visible by default; open only via popup_centered
	_management_window.title = "経営・設備レポート"
	_management_window.size = Vector2i(900, 680)
	_management_window.close_requested.connect(func() -> void: _management_window.hide())
	add_child(_management_window)
	_management_tabs = TabContainer.new()
	_management_tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_management_window.add_child(_management_tabs)
	var economy_scroll := ScrollContainer.new()
	economy_scroll.name = "経営"
	_management_tabs.add_child(economy_scroll)
	var economy_panel := VBoxContainer.new()
	economy_panel.add_theme_constant_override("separation", 10)
	economy_scroll.add_child(economy_panel)
	_management_summary = make_label("", 14)
	_management_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_panel.add_child(_management_summary)
	_management_facility_heading = make_label("施設別 計上額（収入・費用・利益）", 15)
	economy_panel.add_child(_management_facility_heading)
	var facility_filters := HBoxContainer.new()
	_management_facility_search = LineEdit.new()
	_management_facility_search.placeholder_text = "施設名・IDで検索"
	_management_facility_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_management_facility_search.text_changed.connect(func(_text: String) -> void: _refresh_management_window())
	facility_filters.add_child(_management_facility_search)
	_management_facility_category = OptionButton.new()
	for category in ["", "office", "residential", "public", "retail", "food", "management", "utility"]:
		var category_id := str(category)
		var index := _management_facility_category.item_count
		_add_option_item(_management_facility_category, "すべて" if category_id.is_empty() else _facility_category_label(category_id))
		_management_facility_category.set_item_metadata(index, category_id)
	_management_facility_category.select(0)
	_management_facility_category.item_selected.connect(func(_index: int) -> void: _refresh_management_window())
	facility_filters.add_child(_management_facility_category)
	_management_facility_sort = OptionButton.new()
	for option in [
		{"label": "階順", "value": "floor"},
		{"label": "利益が高い順", "value": "profit"},
		{"label": "売上が高い順", "value": "income"},
		{"label": "満足度が高い順", "value": "rating"},
		{"label": "稼働率が低い順", "value": "utility"},
	]:
		var index := _management_facility_sort.item_count
		_add_option_item(_management_facility_sort, str(option.label))
		_management_facility_sort.set_item_metadata(index, str(option.value))
	_management_facility_sort.select(0)
	_management_facility_sort.item_selected.connect(func(_index: int) -> void: _refresh_management_window())
	facility_filters.add_child(_management_facility_sort)
	economy_panel.add_child(facility_filters)
	_management_facilities = VBoxContainer.new()
	_management_facilities.add_theme_constant_override("separation", 4)
	economy_panel.add_child(_management_facilities)
	var utility_scroll := ScrollContainer.new()
	utility_scroll.name = "設備"
	_management_tabs.add_child(utility_scroll)
	var utility_panel := VBoxContainer.new()
	utility_panel.add_theme_constant_override("separation", 10)
	utility_scroll.add_child(utility_panel)
	_management_utility_summary = make_label("", 15)
	_management_utility_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	utility_panel.add_child(_management_utility_summary)
	utility_panel.add_child(make_label("供給不足の稼働施設", 15))
	_management_utility_facilities = VBoxContainer.new()
	utility_panel.add_child(_management_utility_facilities)
	var daily_scroll := ScrollContainer.new()
	daily_scroll.name = "日次推移"
	_management_tabs.add_child(daily_scroll)
	_management_daily = VBoxContainer.new()
	_management_daily.add_theme_constant_override("separation", 6)
	daily_scroll.add_child(_management_daily)
	var traffic_scroll := ScrollContainer.new()
	traffic_scroll.name = "交通分析"
	_management_tabs.add_child(traffic_scroll)
	var traffic_panel := VBoxContainer.new()
	traffic_panel.add_theme_constant_override("separation", 10)
	traffic_scroll.add_child(traffic_panel)
	var traffic_filters := HBoxContainer.new()
	_traffic_shaft_option = OptionButton.new()
	_traffic_shaft_option.custom_minimum_size.x = 220
	_traffic_shaft_option.item_selected.connect(func(_index: int) -> void: _refresh_traffic_window())
	traffic_filters.add_child(_traffic_shaft_option)
	_traffic_window_option = OptionButton.new()
	_add_option_item(_traffic_window_option, "直近5分")
	_traffic_window_option.set_item_metadata(0, 300_000)
	_add_option_item(_traffic_window_option, "直近30分")
	_traffic_window_option.set_item_metadata(1, 1_800_000)
	_add_option_item(_traffic_window_option, "直近24時間")
	_traffic_window_option.set_item_metadata(2, 86_400_000)
	_traffic_window_option.select(1)
	_traffic_window_option.item_selected.connect(func(_index: int) -> void: _refresh_traffic_window())
	traffic_filters.add_child(_traffic_window_option)
	traffic_panel.add_child(traffic_filters)
	_traffic_summary = make_label("", 14)
	_traffic_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	traffic_panel.add_child(_traffic_summary)
	traffic_panel.add_child(make_label("階・方向別待ち人数と、選択期間に輸送を完了した人の待ち時間", 14))
	_traffic_rows = VBoxContainer.new()
	_traffic_rows.add_theme_constant_override("separation", 5)
	traffic_panel.add_child(_traffic_rows)
	_management_tabs.set_tab_title(0, "経営")
	_management_tabs.set_tab_title(1, "設備")
	_management_tabs.set_tab_title(2, "日次推移")
	_management_tabs.set_tab_title(3, "交通分析")
	var notification_scroll := ScrollContainer.new()
	notification_scroll.name = "通知履歴"
	_management_tabs.add_child(notification_scroll)
	var notification_panel := VBoxContainer.new()
	notification_panel.add_theme_constant_override("separation", 8)
	notification_scroll.add_child(notification_panel)
	_notification_filter = OptionButton.new()
	for severity in [
		{"label": "すべて", "value": ""},
		{"label": "重大", "value": "serious"},
		{"label": "注意", "value": "warning"},
		{"label": "情報・達成", "value": "info"},
	]:
		var index := _notification_filter.item_count
		_add_option_item(_notification_filter, str(severity.label))
		_notification_filter.set_item_metadata(index, str(severity.value))
	_notification_filter.select(0)
	_notification_filter.item_selected.connect(func(_index: int) -> void: _refresh_notification_list())
	notification_panel.add_child(_notification_filter)
	notification_panel.add_child(make_label("通知を選ぶと対象へ移動します。状態は現在のシミュレーションから再評価します。", 13))
	_notification_rows = VBoxContainer.new()
	_notification_rows.add_theme_constant_override("separation", 6)
	notification_panel.add_child(_notification_rows)
	_management_tabs.set_tab_title(4, "通知履歴")
	var event_scroll := ScrollContainer.new()
	event_scroll.name = "イベント"
	_management_tabs.add_child(event_scroll)
	var event_panel := VBoxContainer.new()
	event_panel.add_theme_constant_override("separation", 8)
	event_scroll.add_child(event_panel)
	event_panel.add_child(make_label("ゲーム内イベントの発生履歴", 15))
	_event_rows = VBoxContainer.new()
	_event_rows.add_theme_constant_override("separation", 6)
	event_panel.add_child(_event_rows)
	_management_tabs.set_tab_title(5, "イベント")


func _open_management_tab(tab_index: int) -> void:
	_management_tabs.current_tab = tab_index
	_refresh_management_window()
	_management_window.popup_centered(Vector2i(900, 680))
	if tab_index == 0:
		Game.mark_tutorial_step("T08")
	elif tab_index == 3:
		Game.mark_tutorial_step("T05")
	_refresh_tutorial()


func _refresh_management_window() -> void:
	if Game.sim == null or not is_instance_valid(_management_window):
		return
	var sim = Game.sim
	var last_report: Dictionary = sim.reports[-1] if not sim.reports.is_empty() else {}
	var report_day := int(last_report.get("day", sim.day_number()))
	var current_report: Dictionary = sim.day_report
	var profit_text := "未締め"
	if not last_report.is_empty():
		profit_text = "¥%s" % _format_yen(int(last_report.get("operatingProfit", 0)))
	_management_summary.text = _format_localized("資金 ¥%s    当日売上 ¥%s    当日賃料 ¥%s    前日営業利益 %s\n恒常人口 %d    館内人数 %d    ランク %d    当日来客 %d", [
		_format_yen(int(sim.cash)), _format_yen(int(current_report.get("sales", 0))),
		_format_yen(int(current_report.get("rent", 0))), profit_text,
		sim.population(), sim.people_in_building(), int(sim.rank), int(current_report.get("customers", 0)),
	])
	_management_facility_heading.text = _format_localized("施設別 Day %d 計上額（収入・費用・利益）", [report_day])
	_clear_children(_management_facilities)
	var facility_ids: Array = sim.facilities.keys()
	var facility_totals: Dictionary = {}
	for entry in sim.ledger:
		if int(entry.get("day", 0)) != report_day:
			continue
		var entry_facility_id := int(entry.get("facilityId", 0))
		var entry_totals: Dictionary = facility_totals.get(entry_facility_id, {"income": 0, "cost": 0})
		match str(entry.category):
			"sales", "rent": entry_totals["income"] = int(entry_totals.income) + int(entry.amountYen)
			"variable_cost", "fixed_cost": entry_totals["cost"] = int(entry_totals.cost) - int(entry.amountYen)
		facility_totals[entry_facility_id] = entry_totals
	var sort_mode := str(_management_facility_sort.get_item_metadata(_management_facility_sort.selected)) if is_instance_valid(_management_facility_sort) and _management_facility_sort.selected >= 0 else "floor"
	facility_ids.sort_custom(func(a: int, b: int) -> bool:
		var first: Dictionary = sim.facilities[a]
		var second: Dictionary = sim.facilities[b]
		var first_totals: Dictionary = facility_totals.get(int(a), {"income": 0, "cost": 0})
		var second_totals: Dictionary = facility_totals.get(int(b), {"income": 0, "cost": 0})
		match sort_mode:
			"profit":
				var first_profit := int(first_totals.income) - int(first_totals.cost)
				var second_profit := int(second_totals.income) - int(second_totals.cost)
				if first_profit != second_profit:
					return first_profit > second_profit
			"income":
				if int(first_totals.income) != int(second_totals.income):
					return int(first_totals.income) > int(second_totals.income)
			"rating":
				var first_rating: float = sim.economy.rating(first)
				var second_rating: float = sim.economy.rating(second)
				if not is_equal_approx(first_rating, second_rating):
					return first_rating > second_rating
			"utility":
				var first_rate := float(first.get("utilityRate", sim.utility.get("ratio", 1.0)))
				var second_rate := float(second.get("utilityRate", sim.utility.get("ratio", 1.0)))
				if not is_equal_approx(first_rate, second_rate):
					return first_rate < second_rate
		if int(first.floor) == int(second.floor):
			return int(first.x) < int(second.x)
		return int(first.floor) < int(second.floor)
	)
	var selected_category := str(_management_facility_category.get_item_metadata(_management_facility_category.selected)) if is_instance_valid(_management_facility_category) and _management_facility_category.selected >= 0 else ""
	var query := _management_facility_search.text.strip_edges().to_lower() if is_instance_valid(_management_facility_search) else ""
	var visible_facility_count := 0
	for listed_facility_id in facility_ids:
		var listed_facility: Dictionary = sim.facilities[listed_facility_id]
		var listed_definition: Dictionary = sim.definitions[str(listed_facility.definitionId)]
		var listed_category := str(listed_definition.category)
		var listed_name := str(listed_definition.get("name", listed_facility.definitionId))
		if not selected_category.is_empty() and listed_category != selected_category:
			continue
		if not query.is_empty() and not listed_name.to_lower().contains(query) and not str(listed_facility.definitionId).to_lower().contains(query):
			continue
		var facility_day_totals: Dictionary = facility_totals.get(int(listed_facility_id), {"income": 0, "cost": 0})
		var income := int(facility_day_totals.income)
		var cost := int(facility_day_totals.cost)
		var contract_text := "なし"
		var listed_contract_id := int(listed_facility.get("contractId", 0))
		if listed_contract_id != 0 and sim.contracts.has(listed_contract_id):
			var listed_contract: Dictionary = sim.contracts[listed_contract_id]
			contract_text = _format_localized("残%d日", [int(listed_contract.daysLeft)])
		var row := make_label(_format_localized("%s  %dF  %s  対象日収入 ¥%s / 費用 ¥%s / 利益 ¥%s  満足度 %.0f  稼働率 %.0f%%  契約 %s  来客(当日) %d", [
			listed_definition.get("name", listed_facility.definitionId), int(listed_facility.floor), _state_label(str(listed_facility.state)),
			_format_yen(income), _format_yen(cost), _format_yen(income - cost), sim.economy.rating(listed_facility),
			float(listed_facility.get("utilityRate", sim.utility.get("ratio", 1.0))) * 100.0, contract_text, int(listed_facility.get("customersToday", 0)),
		]), 12)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_management_facilities.add_child(row)
		visible_facility_count += 1
	if visible_facility_count == 0:
		_management_facilities.add_child(make_label("施設はありません。" if facility_ids.is_empty() else "条件に合う施設がありません。", 13))
	var utility: Dictionary = sim.utility
	var power_ratio := float(utility.get("powerRatio", 1.0))
	var water_ratio := float(utility.get("waterRatio", 1.0))
	_management_utility_summary.text = _format_localized("電力 %.0f / %d kW  (%.0f%%)\n給水 %.0f / %d 単位/日  (%.0f%%)\n全体供給率 %.0f%%  優先順: 設備・ロビー・交通 → 住宅 → 一般施設。同順位は比例配分。", [
		float(utility.get("powerSupply", 0)), int(utility.get("powerDemand", 0)), power_ratio * 100.0,
		float(utility.get("waterSupply", 0)), int(utility.get("waterDemand", 0)), water_ratio * 100.0,
		float(utility.get("ratio", 1.0)) * 100.0,
	])
	_clear_children(_management_utility_facilities)
	var shortage_count := 0
	for shortage_facility_id in facility_ids:
		var shortage_facility: Dictionary = sim.facilities[shortage_facility_id]
		var facility_rate := float(shortage_facility.get("utilityRate", utility.get("ratio", 1.0)))
		if str(shortage_facility.state) != "Operating" or facility_rate >= 0.999:
			continue
		var shortage_definition: Dictionary = sim.definitions[str(shortage_facility.definitionId)]
		_management_utility_facilities.add_child(make_label(_format_localized("%s (%dF) 稼働率 %.0f%%", [shortage_definition.get("name", "施設"), int(shortage_facility.floor), facility_rate * 100.0]), 13))
		shortage_count += 1
	if shortage_count == 0:
		_management_utility_facilities.add_child(make_label("供給不足の稼働施設はありません。", 13))
	_clear_children(_management_daily)
	_management_daily.add_child(make_label("直近の日次実績（最大30日）", 16))
	for report in sim.reports:
		var net_revenue := int(report.get("sales", 0)) + int(report.get("rent", 0))
		var expenses := -int(report.get("variableCost", 0)) - int(report.get("fixedCost", 0))
		_management_daily.add_child(make_label(_format_localized("Day %d  売上 ¥%s / 賃料 ¥%s / 費用 ¥%s / 営業利益 ¥%s / 人口 %d / 満足度 %.0f / 平均待ち %s秒 / P95 %s秒", [
			int(report.get("day", 0)), _format_yen(int(report.get("sales", 0))), _format_yen(int(report.get("rent", 0))),
			_format_yen(expenses), _format_yen(int(report.get("operatingProfit", net_revenue - expenses))),
			int(report.get("population", 0)), float(report.get("satisfaction", 0)),
			_format_seconds(float(report.get("avgWaitSec", -1.0))), _format_seconds(float(report.get("p95WaitSec", -1.0))),
		]), 13))
	if sim.reports.is_empty():
		_management_daily.add_child(make_label("日次締め後に実績が表示されます。", 13))
	_refresh_traffic_shaft_options()
	_refresh_traffic_window()
	_refresh_notification_list()
	_refresh_event_list()
	_last_management_refresh_ms = int(sim.time_ms)


func _refresh_event_list() -> void:
	if not is_instance_valid(_event_rows) or Game.sim == null:
		return
	_clear_children(_event_rows)
	var instances: Array = Game.sim.event_history.duplicate(true)
	instances.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(first.get("startTimeMs", 0)) > int(second.get("startTimeMs", 0))
	)
	for event_instance in instances:
		var definition: Dictionary = Game.sim.event_definitions.get(str(event_instance.get("definitionId", "")), {})
		var target: Dictionary = event_instance.get("targets", {})
		var location := _notification_location(target)
		var count := int(event_instance.get("occurrences", 1))
		var summary := str(event_instance.get("summary", ""))
		var title := str(definition.get("title", event_instance.get("definitionId", "イベント")))
		var time_text := _format_game_time(int(event_instance.get("startTimeMs", 0)))
		var end_time_ms := int(event_instance.get("endTimeMs", event_instance.get("startTimeMs", 0)))
		if end_time_ms > int(event_instance.get("startTimeMs", 0)):
			time_text += "～" + _format_game_time(end_time_ms)
		var instance_state := str(event_instance.get("state", "completed"))
		var state_text := "選択待ち" if instance_state == "choice_pending" else ("発生中" if instance_state == "active" else "終了済み")
		if state_text == "発生中" and end_time_ms > Game.sim.time_ms:
			var remaining_ms: int = end_time_ms - int(Game.sim.time_ms)
			var remaining_minutes := ceili(float(remaining_ms) / 60_000.0)
			state_text += _format_localized("（残り%d日 %02d:%02d）", [int(remaining_minutes / 1440), int((remaining_minutes % 1440) / 60), remaining_minutes % 60])
		var message := _format_localized("%s  %s  %s  ×%d\n%s%s%s", [
			time_text, title, state_text, count,
			_format_localized("場所: %s\n", [location]) if not location.is_empty() else "", summary,
			_format_localized("\n終了: %s", [str(event_instance.endSummary)]) if event_instance.has("endSummary") else "",
		])
		var row := VBoxContainer.new()
		var label := make_label(message, 13)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var actions := HBoxContainer.new()
		if instance_state == "choice_pending":
			for choice in definition.get("choices", []):
				var choose := Button.new()
				var choice_label := str(choice.get("label", choice.get("id", "選択")))
				var choice_cost := int(choice.get("costYen", 0))
				choose.text = "%s%s" % [choice_label, "（%s）" % _format_yen(choice_cost) if choice_cost > 0 else ""]
				choose.pressed.connect(Callable(self, "_resolve_event_choice").bind(int(event_instance.get("id", 0)), str(choice.get("id", ""))))
				actions.add_child(choose)
		elif not target.is_empty():
			var jump := Button.new()
			jump.text = "対象へ"
			jump.pressed.connect(Callable(self, "_jump_to_notification").bind(target.duplicate(true)))
			actions.add_child(jump)
		if actions.get_child_count() > 0:
			row.add_child(actions)
		_event_rows.add_child(row)
	if instances.is_empty():
		_event_rows.add_child(make_label("記録されたイベントはありません。", 13))


func _resolve_event_choice(event_instance_id: int, choice_id: String) -> void:
	if Game.sim == null:
		return
	var result: Dictionary = Game.submit_command("ResolveEventChoice", {
		"eventInstanceId": event_instance_id,
		"choiceId": choice_id,
	})
	if bool(result.get("success", false)):
		_status_label.text = "イベントの選択を適用しました。"
	else:
		_status_label.text = "選択できません: %s" % _reason_label(str(result.get("reasonCode", "EVENT_CHOICE_INVALID")))
	_refresh_event_list()


func _refresh_traffic_shaft_options() -> void:
	if not is_instance_valid(_traffic_shaft_option) or Game.sim == null:
		return
	var previous_id := 0
	if _traffic_shaft_option.selected >= 0:
		previous_id = int(_traffic_shaft_option.get_item_metadata(_traffic_shaft_option.selected))
	_traffic_shaft_option.clear()
	_add_option_item(_traffic_shaft_option, "全EV / 全階")
	_traffic_shaft_option.set_item_metadata(0, 0)
	var shaft_ids: Array = Game.sim.shafts.keys()
	shaft_ids.sort()
	var selection_index := 0
	for shaft_id in shaft_ids:
		var shaft: Dictionary = Game.sim.shafts[shaft_id]
		_add_option_item(_traffic_shaft_option, "EV #%d (%dF～%dF)" % [int(shaft.id), int(shaft.bottom), int(shaft.top)])
		_traffic_shaft_option.set_item_metadata(_traffic_shaft_option.item_count - 1, int(shaft.id))
		if int(shaft_id) == previous_id:
			selection_index = _traffic_shaft_option.item_count - 1
	_traffic_shaft_option.select(selection_index)


func _refresh_traffic_window() -> void:
	if not is_instance_valid(_traffic_rows) or Game.sim == null or not is_instance_valid(_traffic_shaft_option):
		return
	var sim = Game.sim
	var selected_shaft := 0
	if _traffic_shaft_option.selected >= 0:
		selected_shaft = int(_traffic_shaft_option.get_item_metadata(_traffic_shaft_option.selected))
	var window_ms := 1_800_000
	if is_instance_valid(_traffic_window_option) and _traffic_window_option.selected >= 0:
		window_ms = int(_traffic_window_option.get_item_metadata(_traffic_window_option.selected))
	var current_waiting: Dictionary = {}
	var wait_values: Dictionary = {}
	var all_wait_values: Array = []
	var request_rows: Dictionary = {}
	var cutoff_ms := maxi(0, sim.time_ms - window_ms)
	var bucket_ms := 3_600_000 if window_ms >= 86_400_000 else 300_000
	var first_bucket := maxi(0, floori(float(cutoff_ms) / float(bucket_ms)) * bucket_ms)
	var last_bucket := floori(float(sim.time_ms) / float(bucket_ms)) * bucket_ms
	for bucket_start_init in range(first_bucket, last_bucket + 1, bucket_ms):
		request_rows[bucket_start_init] = {"requests": 0, "completed": 0, "pending": 0, "failed": 0, "cancelled": 0, "transported": 0}
	var selected_waiting := 0
	for queue_key in sim.queues:
		var parts := str(queue_key).split(":")
		if parts.size() != 3:
			continue
		var shaft_id := int(parts[0])
		if selected_shaft != 0 and shaft_id != selected_shaft:
			continue
		var queue_floor := int(parts[1])
		var queue_direction := 1 if int(parts[2]) > 0 else -1
		var floor_stats: Dictionary = current_waiting.get(queue_floor, {"up": 0, "down": 0})
		floor_stats["up" if queue_direction > 0 else "down"] = int(floor_stats["up" if queue_direction > 0 else "down"]) + sim.queues[queue_key].size()
		current_waiting[queue_floor] = floor_stats
		selected_waiting += sim.queues[queue_key].size()
	for sample in sim.stats.get("waitSamples", []):
		if sim.time_ms - int(sample[0]) > window_ms:
			continue
		if selected_shaft != 0 and int(sample[1]) != selected_shaft:
			continue
		var sample_floor := int(sample[3])
		var sample_direction := 1 if int(sample[2]) > 0 else -1
		var key := "%d:%d" % [sample_floor, sample_direction]
		var values: Array = wait_values.get(key, [])
		values.append(int(sample[4]))
		wait_values[key] = values
		all_wait_values.append(int(sample[4]))
	var censored_by_floor := {}
	var censored_count := 0
	var abandoned_visitors := 0
	for sample in sim.stats.get("censoredWaits", []):
		if int(sample[0]) < cutoff_ms or int(sample[0]) > sim.time_ms:
			continue
		if selected_shaft != 0 and int(sample[1]) != selected_shaft:
			continue
		var censored_floor := int(sample[3])
		var censored_direction := 1 if int(sample[2]) > 0 else -1
		var censored_entry: Dictionary = censored_by_floor.get(censored_floor, {"up": [], "down": []})
		censored_entry["up" if censored_direction > 0 else "down"].append(int(sample[4]))
		censored_by_floor[censored_floor] = censored_entry
		censored_count += 1
		if str(sample[5]) == "visitor_abandoned":
			abandoned_visitors += 1
	var request_count := 0
	var completed_count := 0
	var pending_count := 0
	var failed_count := 0
	var cancelled_count := 0
	for trip in sim.stats.get("tripSamples", []):
		var start_ms := int(trip.get("startMs", -1))
		if start_ms < cutoff_ms or start_ms > sim.time_ms:
			continue
		if selected_shaft != 0 and not trip.get("shafts", []).has(selected_shaft):
			continue
		var trip_bucket_start := floori(float(start_ms) / float(bucket_ms)) * bucket_ms
		if not request_rows.has(trip_bucket_start):
			continue
		var trip_bucket: Dictionary = request_rows[trip_bucket_start]
		trip_bucket["requests"] = int(trip_bucket.requests) + 1
		match str(trip.get("status", "pending")):
			"completed":
				trip_bucket["completed"] = int(trip_bucket.completed) + 1
				completed_count += 1
			"pending":
				trip_bucket["pending"] = int(trip_bucket.pending) + 1
				pending_count += 1
			"failed":
				trip_bucket["failed"] = int(trip_bucket.failed) + 1
				failed_count += 1
			"cancelled":
				trip_bucket["cancelled"] = int(trip_bucket.cancelled) + 1
				cancelled_count += 1
		request_count += 1
	var period_transported := 0
	var transported_by_floor := {}
	for event in sim.stats.get("transportEvents", []):
		var event_ms := int(event[0])
		if event_ms < cutoff_ms or event_ms > sim.time_ms:
			continue
		if selected_shaft != 0 and int(event[1]) != selected_shaft:
			continue
		var transport_bucket_start := floori(float(event_ms) / float(bucket_ms)) * bucket_ms
		if request_rows.has(transport_bucket_start):
			var transport_bucket: Dictionary = request_rows[transport_bucket_start]
			transport_bucket["transported"] = int(transport_bucket.transported) + 1
			period_transported += 1
		if event.size() > 5:
			var transport_floor := int(event[4])
			var transport_direction := 1 if int(event[5]) > 0 else -1
			var transport_entry: Dictionary = transported_by_floor.get(transport_floor, {"up": 0, "down": 0})
			transport_entry["up" if transport_direction > 0 else "down"] = int(transport_entry["up" if transport_direction > 0 else "down"]) + 1
			transported_by_floor[transport_floor] = transport_entry
	var load_passenger_ms := 0
	var load_capacity_ms := 0
	for load_segment in sim.stats.get("rideLoadSegments", []):
		if selected_shaft != 0 and int(load_segment[2]) != selected_shaft:
			continue
		var occupied_ms := maxi(0, mini(int(load_segment[1]), sim.time_ms) - maxi(int(load_segment[0]), cutoff_ms))
		if occupied_ms <= 0 or int(load_segment[4]) <= 0:
			continue
		load_passenger_ms += occupied_ms * int(load_segment[3])
		load_capacity_ms += occupied_ms * int(load_segment[4])
	var occupancy_text := "—" if load_capacity_ms <= 0 else "%.1f%%" % (100.0 * float(load_passenger_ms) / float(load_capacity_ms))
	var moving := 0
	for person in sim.persons.values():
		if str(person.state) in ["Walking", "StairQueue", "Waiting", "Stairs", "Riding", "Boarding"]:
			moving += 1
	var average: float = sim.transport.average_sec(all_wait_values)
	var p95: float = sim.transport.p95_sec(all_wait_values)
	var transported := int(sim.stats.get("transported", 0))
	if selected_shaft != 0 and sim.shafts.has(selected_shaft):
		transported = int(sim.shafts[selected_shaft].get("transported", 0))
	_traffic_summary.text = _format_localized("現在の待ち人数 %d    館内移動中 %d    EV輸送累計 %d    選択期間輸送 %d\n", [selected_waiting, moving, transported, period_transported])
	_traffic_summary.text += _format_localized("期間内要求 %d / 完了 %d / 未完了 %d / 経路失敗 %d / 再計画取消 %d / 未乗車打切 %d / 訪問者断念 %d    待ち標本 %d / 平均 %s秒 / P95 %s秒 / 移動中乗車率 %s    累計来客発生 %d / 離脱 %d", [
		request_count, completed_count, pending_count, failed_count, cancelled_count, censored_count, abandoned_visitors,
		all_wait_values.size(), _format_seconds(average), _format_seconds(p95),
		occupancy_text,
		int(sim.stats.get("visitorsSpawned", 0)), int(sim.stats.get("visitorsLost", 0)),
	])
	_clear_children(_traffic_rows)
	# Charts first (same numbers as the rows below, which stay for exact values).
	var charts: Control = load("res://src/ui/traffic_charts.gd").new()
	var bucket_keys: Array = request_rows.keys()
	bucket_keys.sort()
	for bucket_key in bucket_keys:
		charts.buckets.append([_traffic_bucket_label(int(bucket_key)), int(request_rows[bucket_key].requests), int(request_rows[bucket_key].transported)])
	var floor_set := {}
	for key in wait_values:
		floor_set[int(str(key).split(":")[0])] = true
	for key in current_waiting:
		floor_set[int(key)] = true
	var floor_rows: Array = []
	for floor_number in floor_set:
		var up: Array = wait_values.get("%d:1" % floor_number, [])
		var down: Array = wait_values.get("%d:-1" % floor_number, [])
		var now: Dictionary = current_waiting.get(floor_number, {"up": 0, "down": 0})
		floor_rows.append([floor_number, Game.sim.transport.average_sec(up) if not up.is_empty() else -1.0, Game.sim.transport.average_sec(down) if not down.is_empty() else -1.0, int(now.up), int(now.down)])
	floor_rows.sort_custom(func(a: Array, b: Array) -> bool: return maxf(float(a[1]), float(a[2])) + float(a[3] + a[4]) > maxf(float(b[1]), float(b[2])) + float(b[3] + b[4]))
	charts.floors = floor_rows
	_traffic_rows.add_child(charts)
	_traffic_rows.add_child(make_label("時間別  要求 / 完了 / 未完了 / 失敗 / 再計画取消 / EV輸送", 14))
	var bucket_times: Array = request_rows.keys()
	bucket_times.sort()
	for bucket_start_display in bucket_times:
		var display_bucket: Dictionary = request_rows[bucket_start_display]
		_traffic_rows.add_child(make_label(_format_localized("%s  %d / %d / %d / %d / %d / %d", [
			_traffic_bucket_label(int(bucket_start_display)), int(display_bucket.requests), int(display_bucket.completed),
			int(display_bucket.pending), int(display_bucket.failed), int(display_bucket.cancelled), int(display_bucket.transported),
		]), 13))
	_traffic_rows.add_child(make_label("階・方向別待ち人数 / 輸送人数 / 輸送完了待ち時間", 14))
	var floor_numbers: Array = current_waiting.keys()
	for key in wait_values:
		var sample_floor := int(str(key).split(":")[0])
		if not floor_numbers.has(sample_floor):
			floor_numbers.append(sample_floor)
	for floor_key in transported_by_floor:
		var transport_floor := int(floor_key)
		if not floor_numbers.has(transport_floor):
			floor_numbers.append(transport_floor)
	floor_numbers.sort()
	for floor_number in floor_numbers:
		var queue_data: Dictionary = current_waiting.get(floor_number, {"up": 0, "down": 0})
		var up_values: Array = wait_values.get("%d:1" % floor_number, [])
		var down_values: Array = wait_values.get("%d:-1" % floor_number, [])
		var transport_data: Dictionary = transported_by_floor.get(floor_number, {"up": 0, "down": 0})
		var row := make_label(_format_localized("%dF  待ち 上り%d / 下り%d    輸送 上り%d / 下り%d    上り平均%s・P95%s・最大%s (%d件)    下り平均%s・P95%s・最大%s (%d件)", [
			int(floor_number), int(queue_data.up), int(queue_data.down),
			int(transport_data.up), int(transport_data.down),
			_format_seconds(sim.transport.average_sec(up_values)), _format_seconds(sim.transport.p95_sec(up_values)), _format_seconds(sim.transport.max_sec(up_values)), up_values.size(),
			_format_seconds(sim.transport.average_sec(down_values)), _format_seconds(sim.transport.p95_sec(down_values)), _format_seconds(sim.transport.max_sec(down_values)), down_values.size(),
		]), 13)
		_traffic_rows.add_child(row)
	if floor_numbers.is_empty():
		_traffic_rows.add_child(make_label("選択期間に待ち行列・完了待ち標本はありません。", 13))
	_traffic_rows.add_child(make_label("未乗車で打ち切られた待ち時間（乗車完了標本とは別集計）", 14))
	var censored_floors: Array = censored_by_floor.keys()
	censored_floors.sort()
	for censored_floor_value in censored_floors:
		var censored_data: Dictionary = censored_by_floor[censored_floor_value]
		var up_censored: Array = censored_data.up
		var down_censored: Array = censored_data.down
		_traffic_rows.add_child(make_label(_format_localized("%dF  上り %d件 / 平均%s秒  下り %d件 / 平均%s秒", [
			int(censored_floor_value), up_censored.size(), _format_seconds(sim.transport.average_sec(up_censored)),
			down_censored.size(), _format_seconds(sim.transport.average_sec(down_censored)),
		]), 13))
	if censored_floors.is_empty():
		_traffic_rows.add_child(make_label("選択期間に打ち切り待ちはありません。", 13))


func _traffic_bucket_label(bucket_start_ms: int) -> String:
	var day := floori(float(bucket_start_ms) / float(Game.sim.DAY_MS)) + 1
	var minute := int((bucket_start_ms % Game.sim.DAY_MS) / 60_000)
	return "Day %d %02d:%02d" % [day, int(minute / 60), minute % 60]


func _refresh_notification_list() -> void:
	if not is_instance_valid(_notification_rows) or Game.sim == null:
		return
	_clear_children(_notification_rows)
	var filter_value := ""
	if is_instance_valid(_notification_filter) and _notification_filter.selected >= 0:
		filter_value = str(_notification_filter.get_item_metadata(_notification_filter.selected))
	var notifications: Array = Game.sim.notifications.duplicate()
	notifications.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(first.get("lastMs", first.get("timeMs", 0))) > int(second.get("lastMs", second.get("timeMs", 0)))
	)
	var shown := 0
	for notification in notifications:
		var severity := str(notification.get("severity", "info"))
		var severity_level := 0
		if severity == "serious":
			severity_level = 2
		elif severity == "warning":
			severity_level = 1
		if severity_level < _notification_min_severity:
			continue
		if filter_value == "info" and severity not in ["info", "success", "celebrate"]:
			continue
		if not filter_value.is_empty() and filter_value != "info" and severity != filter_value:
			continue
		var target: Dictionary = notification.get("target", {})
		var location := _notification_location(target)
		var state := _notification_state(notification)
		var time_text := _format_game_time(int(notification.get("timeMs", 0)))
		var severity_text := _severity_label(severity)
		var message := _format_localized("%s  %s  ×%d  [%s]\n原因: %s  場所: %s\n影響・対策: %s", [
			severity_text, time_text, int(notification.get("count", 1)), state,
			str(notification.get("code", "EVENT")), location, str(notification.get("text", "")),
		])
		var row := HBoxContainer.new()
		var label := make_label(message, 12)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if not target.is_empty():
			var jump := Button.new()
			jump.text = "対象へ"
			jump.pressed.connect(Callable(self, "_jump_to_notification").bind(target.duplicate(true)))
			row.add_child(jump)
		_notification_rows.add_child(row)
		shown += 1
	if shown == 0:
		_notification_rows.add_child(make_label("該当する通知はありません。", 13))


func _notification_state(notification: Dictionary) -> String:
	var severity := str(notification.get("severity", "info"))
	if severity not in ["warning", "serious"]:
		return "記録"
	var target: Dictionary = notification.get("target", {})
	var sim = Game.sim
	match str(notification.get("code", "")):
		"CASH_DEFICIT_ADVICE":
			return "解決" if sim.cash >= 0 else "継続中"
		"UTILITY_SHORTAGE":
			for utility_facility in sim.facilities.values():
				if str(utility_facility.state) == "Operating" and float(utility_facility.get("utilityRate", sim.utility.get("ratio", 1.0))) < 0.95:
					return "継続中"
			for utility_shaft in sim.shafts.values():
				if str(utility_shaft.lifecycle) == "Operating" and bool(utility_shaft.get("powerRestricted", false)):
					return "継続中"
			return "解決"
		"ACCESS_LOST":
			var access_facility_id := int(target.get("facilityId", 0))
			if not sim.facilities.has(access_facility_id):
				return "解決"
			var access_facility: Dictionary = sim.facilities[access_facility_id]
			var access_floor: int = sim.building.facility_entrance_floor(access_facility)
			var access_x: float = sim.building.facility_entrance_x(access_facility)
			return "解決" if sim.transport.is_reachable(access_floor, access_x) else "継続中"
		"PERSON_STRANDED":
			var stranded_floor := int(target.get("floor", 0))
			for person in sim.persons.values():
				if str(person.state) == "Stranded" and int(person.floor) == stranded_floor:
					return "継続中"
			return "解決"
		"CONGESTION":
			var congestion_shaft_id := int(target.get("shaftId", 0))
			if not sim.shafts.has(congestion_shaft_id):
				return "解決"
			var congestion_stats: Dictionary = sim.transport.shaft_stats(congestion_shaft_id)
			var recovered := float(congestion_stats.averageSec) >= 0.0 and float(congestion_stats.averageSec) < 45.0 and float(congestion_stats.currentMaxSec) < 60.0
			if not recovered:
				return "継続中"
			var resolved_since := int(notification.get("resolvedSinceMs", -1))
			if resolved_since < 0:
				return "回復確認中"
			return "解決" if sim.time_ms - resolved_since >= 300_000 else "回復確認中"
		"LONG_EV_WAIT":
			var long_wait_shaft_id := int(target.get("shaftId", 0))
			var long_wait_floor := int(target.get("floor", 0))
			for queue_key in sim.queues:
				var queue_parts := str(queue_key).split(":")
				if queue_parts.size() != 3 or int(queue_parts[0]) != long_wait_shaft_id or int(queue_parts[1]) != long_wait_floor:
					continue
				for waiting_id in sim.queues[queue_key]:
					if not sim.persons.has(int(waiting_id)):
						continue
					var waiting_person: Dictionary = sim.persons[int(waiting_id)]
					if sim.time_ms - int(waiting_person.get("queueEnterMs", sim.time_ms)) >= 600_000:
						return "継続中"
			return "解決"
		"ELEVATOR_POWER_RESTRICTED":
			var power_shaft_id := int(target.get("shaftId", 0))
			return "解決" if not sim.shafts.has(power_shaft_id) or not bool(sim.shafts[power_shaft_id].get("powerRestricted", false)) else "継続中"
		"TENANT_NOTICE", "TENANT_LEFT":
			var tenant_facility_id := int(target.get("facilityId", 0))
			if not sim.facilities.has(tenant_facility_id):
				return "解決"
			var tenant_facility: Dictionary = sim.facilities[tenant_facility_id]
			var tenant_contract_id := int(tenant_facility.get("contractId", 0))
			if not sim.contracts.has(tenant_contract_id):
				return "解決" if str(tenant_facility.state) == "Vacant" else "継続中"
			var tenant_contract: Dictionary = sim.contracts[tenant_contract_id]
			return "解決" if not bool(tenant_contract.get("leaving", false)) else "継続中"
	return "継続中"


func _notification_location(target: Dictionary) -> String:
	if target.has("facilityId"):
		var located_facility_id := int(target.facilityId)
		if Game.sim.facilities.has(located_facility_id):
			var located_facility: Dictionary = Game.sim.facilities[located_facility_id]
			var located_definition: Dictionary = Game.sim.definitions[str(located_facility.definitionId)]
			return "%s・%dF" % [located_definition.get("name", "施設"), int(located_facility.floor)]
		var removed_location := "位置不明"
		if target.has("floor"):
			removed_location = "%dF" % int(target.floor)
		return "撤去済み施設 #%d・%s" % [located_facility_id, removed_location]
	if target.has("shaftId"):
		var located_shaft_id := int(target.shaftId)
		if Game.sim.shafts.has(located_shaft_id):
			var located_shaft: Dictionary = Game.sim.shafts[located_shaft_id]
			return "EV #%d・%dF～%dF" % [located_shaft_id, int(located_shaft.bottom), int(located_shaft.top)]
		return "撤去済みEV #%d" % located_shaft_id
	if target.has("floor"):
		return "%dF" % int(target.floor)
	return "全体"


func _jump_to_notification(target: Dictionary) -> void:
	_management_window.hide()
	_selected_facility_id = 0
	_selected_floor_cell = -1
	var center_x := _world_view.size.x / 2.0
	var focus := Vector2(center_x, _floor_base_line(1) - 200.0)
	if target.has("facilityId") and Game.sim.facilities.has(int(target.facilityId)):
		var focus_facility: Dictionary = Game.sim.facilities[int(target.facilityId)]
		var focus_definition: Dictionary = Game.sim.definitions[str(focus_facility.definitionId)]
		_selected_facility_id = int(focus_facility.id)
		var facility_x := center_x + (float(focus_facility.x) + float(focus_definition.widthCells) / 2.0 - 32.0) * 24.0
		var facility_y := _floor_base_line(int(focus_facility.floor)) - float(focus_definition.heightFloors) * _world_floor_step() * 0.5
		focus = Vector2(facility_x, facility_y)
	elif target.has("shaftId") and Game.sim.shafts.has(int(target.shaftId)):
		var focus_shaft_id := int(target.shaftId)
		var focus_shaft: Dictionary = Game.sim.shafts[focus_shaft_id]
		var shaft_x := center_x + (float(focus_shaft.x) - 32.0) * 24.0 + 24.0
		var shaft_y := _floor_base_line(int(focus_shaft.floor)) - _world_floor_step() * 0.5
		focus = Vector2(shaft_x, shaft_y)
		_bind_shafts()
		for index in _shaft_selector.item_count:
			if int(_shaft_selector.get_item_metadata(index)) == focus_shaft_id:
				_shaft_selector.select(index)
				_refresh_elevator_editor()
				break
	elif target.has("floor"):
		var floor_number := int(target.floor)
		if floor_number != 0:
			_selected_floor_index = floor_number
			var focus_x := center_x
			if target.has("x"):
				focus_x += (float(target.x) - 32.0) * 24.0 + 12.0
			focus = Vector2(focus_x, _floor_base_line(floor_number))
	_camera_offset = _world_view.size / 2.0 - focus * _camera_zoom
	_clamp_camera()
	_redraw_world()
	_refresh()
	if target.has("shaftId") and Game.sim.shafts.has(int(target.shaftId)):
		_elevator_window.popup_centered(Vector2i(480, 620))


func _format_game_time(time_ms: int) -> String:
	var day := floori(float(time_ms) / float(Game.sim.DAY_MS)) + 1
	var minute := int((time_ms % Game.sim.DAY_MS) / 60_000)
	return "Day %d %02d:%02d" % [day, int(minute / 60), minute % 60]


func _severity_label(severity: String) -> String:
	match severity:
		"serious":
			return "重大"
		"warning":
			return "注意"
		"success", "celebrate":
			return "達成"
		_:
			return "情報"


func _clear_children(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _format_seconds(value: float) -> String:
	return "—" if value < 0.0 else "%.1f" % value


func _bind_shafts() -> void:
	_shaft_selector.clear()
	var shaft_ids: Array = Game.sim.shafts.keys()
	shaft_ids.sort()
	for shaft_id in shaft_ids:
		var shaft: Dictionary = Game.sim.shafts[shaft_id]
		_add_option_item(_shaft_selector, "EV #%d / %dF～%dF" % [int(shaft.id), int(shaft.bottom), int(shaft.top)])
		_shaft_selector.set_item_metadata(_shaft_selector.item_count - 1, int(shaft.id))
	if _shaft_selector.item_count > 0:
		_shaft_selector.select(0)
	_refresh_elevator_editor()


func _open_elevator_editor() -> void:
	_bind_shafts()
	if _shaft_selector.item_count == 0:
		_status_label.text = "管理できるEVがありません。先にEVを建設してください。"
		return
	_elevator_window.popup_centered(Vector2i(480, 620))


func _selected_shaft_id() -> int:
	if _shaft_selector.item_count == 0 or _shaft_selector.selected < 0:
		return 0
	return int(_shaft_selector.get_item_metadata(_shaft_selector.selected))


func _refresh_elevator_editor() -> void:
	if not is_instance_valid(_shaft_summary):
		return
	for child in _stops_container.get_children():
		_stops_container.remove_child(child)
		child.queue_free()
	_stop_checks.clear()
	var shaft_id := _selected_shaft_id()
	if shaft_id == 0 or not Game.sim.shafts.has(shaft_id):
		_shaft_summary.text = "EVがありません。"
		_shaft_validation.text = "停止階の変更は適用まで運行に影響しません。"
		return
	var shaft: Dictionary = Game.sim.shafts[shaft_id]
	var occupants: int = shaft.passengers.size() + shaft.boarding.size() + shaft.alighting.size()
	var direction := "上昇" if int(shaft.dir) > 0 else "下降" if int(shaft.dir) < 0 else "待機"
	var state_text := "運休" if str(shaft.state) == "Suspended" else str(shaft.state)
	if bool(shaft.get("powerRestricted", false)) and str(shaft.state) != "Suspended":
		state_text += "（待ち列・乗客を解消後に運休）"
	var stats: Dictionary = Game.sim.transport.shaft_stats(shaft_id)
	var average := "—" if float(stats.averageSec) < 0.0 else _format_localized("%.1f秒", [float(stats.averageSec)])
	var p95 := "—" if float(stats.p95Sec) < 0.0 else _format_localized("%.1f秒", [float(stats.p95Sec)])
	_shaft_summary.text = _format_localized("現在階 %dF / %s / 状態:%s\n定員 %d人・乗車中 %d人 / 待ち %d人\n待ち時間 平均%s・P95%s", [
		int(shaft.floor), direction, state_text, int(shaft.capacity), occupants, int(stats.waiting), average, p95,
	])
	if not shaft.pendingStops.is_empty():
		_shaft_summary.text += _format_localized("\n予約中の停止階: %s", [_floor_list_text(shaft.pendingStops)])
	var per_floor: Dictionary = stats.get("perFloor", {})
	for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
		if floor_number == 0:
			continue
		var queues: Dictionary = per_floor.get(floor_number, {"up": 0, "down": 0})
		var check := CheckButton.new()
		check.text = _format_localized("%dF  上り待ち%d / 下り待ち%d", [floor_number, int(queues.get("up", 0)), int(queues.get("down", 0))])
		var visible_stops: Array = shaft.pendingStops if not shaft.pendingStops.is_empty() else shaft.stops
		check.button_pressed = visible_stops.has(floor_number)
		check.set_meta("floor", floor_number)
		check.toggled.connect(func(_pressed: bool) -> void: _preview_elevator_stops())
		_stops_container.add_child(check)
		_stop_checks.append(check)
	_preview_elevator_stops()


func _draft_elevator_stops() -> Array:
	var stops: Array = []
	for check in _stop_checks:
		if check.button_pressed:
			stops.append(int(check.get_meta("floor")))
	return stops


func _preview_elevator_stops() -> void:
	var shaft_id := _selected_shaft_id()
	if shaft_id == 0:
		return
	var result: Dictionary = Game.sim.preview("SetStops", {"shaftId": shaft_id, "stops": _draft_elevator_stops()})
	if not bool(result.get("ok", false)):
		var affected: Array = result.get("affected", [])
		var targets: Array[String] = []
		for value in affected:
			if int(value) == 0:
				targets.append("人物")
			elif Game.sim.facilities.has(int(value)):
				var facility: Dictionary = Game.sim.facilities[int(value)]
				var definition: Dictionary = Game.sim.definitions[str(facility.definitionId)]
				targets.append("%s (%dF)" % [definition.get("name", "施設"), int(facility.floor)])
		var isolated_targets := Locale.translate_text(" / 孤立対象: ") + ", ".join(PackedStringArray(targets)) if not targets.is_empty() else ""
		_shaft_validation.text = _format_localized("適用できません: %s%s", [
			_reason_label(str(result.get("reason", ""))), isolated_targets,
		])
		return
	_shaft_validation.text = _format_localized("変更案: %s", [_floor_list_text(result.get("stops", []))])
	if bool(result.get("pending", false)):
		_shaft_validation.text += Locale.translate_text("\n乗客または運行中のため、EVが待機状態になってから適用されます。")


func _set_elevator_stop_preset(mode: String) -> void:
	if _stop_checks.is_empty():
		return
	for index in _stop_checks.size():
		var check := _stop_checks[index]
		check.set_pressed_no_signal(mode == "all" or (mode == "low" and index < ceili(float(_stop_checks.size()) / 2.0)) or (mode == "high" and index >= floori(float(_stop_checks.size()) / 2.0)))
	_preview_elevator_stops()


func _apply_elevator_stops() -> void:
	var shaft_id := _selected_shaft_id()
	var stops := _draft_elevator_stops()
	var preview: Dictionary = Game.sim.preview("SetStops", {"shaftId": shaft_id, "stops": stops})
	if not bool(preview.get("ok", false)):
		_preview_elevator_stops()
		return
	var result: Dictionary = Game.submit_command("SetStops", {"shaftId": shaft_id, "stops": stops, "expectedRevision": Game.sim.revision})
	if not result.success:
		_shaft_validation.text = _format_localized("適用できません: %s", [_reason_label(str(result.reasonCode))])
		return
	_status_label.text = "停止階を更新しました。" if not bool(result.get("pending", false)) else "乗客の降車後に停止階を更新します。"
	_bind_shafts()
	_refresh_elevator_editor()


func _cancel_elevator_edit() -> void:
	if is_instance_valid(_elevator_window):
		_elevator_window.hide()
	_bind_shafts()


func _floor_list_text(floors: Array) -> String:
	var labels: Array[String] = []
	for floor_number in floors:
		labels.append("%dF" % int(floor_number))
	return ", ".join(PackedStringArray(labels))


func _on_world_replaced() -> void:
	_autosave_elapsed = 0.0
	_last_report_day = -1
	for panel in [_ev_panel, _dashboard, _daily_report]:
		if is_instance_valid(panel):
			panel.hide()
	_toast_queue.clear()
	_toast_seen.clear()
	if Game.sim != null:
		for notification in Game.sim.notifications:
			var signature := "%d|%s|%s" % [int(notification.get("timeMs", 0)), str(notification.get("code", "")), str(notification.get("targetKey", ""))]
			_toast_seen[signature] = true
	if is_instance_valid(_toast_panel):
		_toast_panel.hide()
	_facility_close_pending_id = 0
	if _vc12_candidate_preview_requested and Game.sim != null and _vc12_candidate_textures.is_empty():
		_load_vc12_candidate_textures()
	if is_instance_valid(_facility_close_dialog):
		_facility_close_dialog.hide()
	_selected_facility_id = 0
	_selected_transport_instance_id = 0
	_selected_transport_instance_kind = ""
	_selected_floor_cell = -1
	_camera_offset = Vector2.ZERO
	_camera_zoom = 1.0
	_set_tool("select")
	_bind_world()
	_fit_initial_site.call_deferred()
	if is_instance_valid(_management_window) and _management_window.visible:
		_refresh_management_window()


func _add_action(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = Locale.translate_text(title)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _add_option_item(option: OptionButton, source_text: String) -> void:
	option.add_item(Locale.translate_text(source_text))


func _set_tool(tool: String) -> void:
	_active_tool = tool
	_dragging_floor = false
	_drag_start_cell = -1
	_preview_cell = -1
	_preview_result.clear()
	var tool_labels := {"select": "選択・調査（クリックで詳細）", "floor": "床建設（ドラッグで範囲 / 右クリック・Escで取消）", "facility": "施設配置（クリックで建設 / 右クリック・Escで取消）", "transport": "交通設備配置（クリックで建設 / 右クリック・Escで取消）"}
	_tool_label.text = _format_localized("ツール: %s", [str(tool_labels.get(tool, tool))])
	if tool == "select":
		_status_label.text = "選択・調査モードです。"
		if is_instance_valid(_build_bar):
			_build_bar.clear_selection()
	else:
		_status_label.text = "ワールド上の配置候補を確認してください。"
		_refresh_preview()
	_redraw_world()


func _on_transport_option_selected(index: int) -> void:
	if index < 0 or index >= _transport_option.item_count:
		return
	_selected_transport_id = str(_transport_option.get_item_metadata(index))
	if _active_tool == "transport":
		_refresh_preview()


func _activate_transport_tool() -> void:
	if _transport_ids.is_empty():
		_status_label.text = "交通設備の定義がありません。"
		return
	_set_tool("transport")


func _transport_preview_spec(x_cell: int) -> Dictionary:
	var lower_floor := int(_floor_selector.value)
	var upper_floor: int = Game.sim.floor_from_index(Game.sim.floor_index(lower_floor) + 1)
	if _selected_transport_id == "stairs":
		return {
			"kind": "BuildStairs",
			"payload": {"lowerFloor": lower_floor, "x": x_cell},
			"lowerFloor": lower_floor,
			"upperFloor": upper_floor,
		}
	return {
		"kind": "BuildElevator",
		"payload": {"minFloor": lower_floor, "maxFloor": upper_floor, "x": x_cell, "stops": [lower_floor, upper_floor]},
		"lowerFloor": lower_floor,
		"upperFloor": upper_floor,
	}


func _on_floor_selector_changed(value: float) -> void:
	if int(value) == 0:
		_floor_selector.set_value_no_signal(-1 if _selected_floor_index < 0 else 1)
	_refresh_preview()


func _cell_at(screen_position: Vector2) -> int:
	var world_position := (screen_position - _camera_offset) / _camera_zoom
	var center_x := _world_view.size.x / 2.0
	return int(floor((world_position.x - center_x) / 24.0)) + 32


func _refresh_preview() -> void:
	if Game.sim == null or _active_tool == "select" or _preview_cell < 0:
		_preview_result.clear()
		if is_instance_valid(_world_view):
			_redraw_world()
		return
	if _active_tool == "facility" and (_facility_ids.is_empty() or _selected_definition_id.is_empty()):
		_preview_result.clear()
		_status_label.text = "配置可能な施設がありません。"
		_redraw_world()
		return
	var floor_number := int(_floor_selector.value)
	if _active_tool == "floor":
		var first := _preview_cell if not _dragging_floor else _drag_start_cell
		_preview_result = Game.sim.preview("BuildFloor", {"floor": floor_number, "xStart": first, "xEnd": _preview_cell})
		var cost := int(_preview_result.get("cost", 0))
		_status_label.text = _format_localized("床範囲 %d～%dセル / ¥%s", [mini(first, _preview_cell), maxi(first, _preview_cell), _format_yen(cost)])
	elif _active_tool == "transport":
		if _transport_ids.is_empty() or not Game.sim.definitions.has(_selected_transport_id):
			_preview_result.clear()
			_status_label.text = "配置可能な交通設備がありません。"
			_redraw_world()
			return
		var spec := _transport_preview_spec(_preview_cell)
		_preview_result = Game.sim.preview(str(spec.kind), spec.payload)
		var transport_definition: Dictionary = Game.sim.definitions[_selected_transport_id]
		var transport_reason := str(_preview_result.get("reason", ""))
		var transport_reason_text := "" if transport_reason.is_empty() else Locale.translate_text(" / ") + _reason_label(transport_reason)
		_status_label.text = _format_localized("%s %dF↔%dF x%d / 工事費¥%s%s", [
			transport_definition.get("name", _selected_transport_id), int(spec.lowerFloor), int(spec.upperFloor), _preview_cell,
			_format_yen(int(_preview_result.get("cost", 0))),
			transport_reason_text,
		])
	else:
		var definition_id := _selected_definition_id
		_preview_result = Game.sim.preview("PlaceFacility", {"definitionId": definition_id, "floor": floor_number, "x": _preview_cell})
		var facility_reason := str(_preview_result.get("reason", ""))
		var warning := " " + Locale.translate_text("接続なしで建設可能") if _preview_result.get("warnings", []).has("WARN_ACCESS_MISSING") else ""
		var facility_reason_text := "" if facility_reason.is_empty() else Locale.translate_text(" / ") + _reason_label(facility_reason)
		var facility_definition: Dictionary = Game.sim.definitions.get(definition_id, {})
		_status_label.text = _format_localized("%s %dF x%d / 工事費¥%s 工期%d時間%s%s", [
			facility_definition.get("name", definition_id), floor_number, _preview_cell,
			_format_yen(int(_preview_result.get("cost", 0))),
			int(int(facility_definition.get("buildDurationMs", 0)) / 3_600_000),
			facility_reason_text, warning,
		])
	_redraw_world()


func _build_sample_floor() -> void:
	_build_floor_at(1, 40, 51)


func _build_floor_at(floor_number: int, first_cell: int, last_cell: int) -> void:
	var result: Dictionary = Game.submit_command("BuildFloor", {"floor": floor_number, "xStart": first_cell, "xEnd": last_cell})
	if not result.success:
		_status_label.text = _format_localized("床を建設できません: %s", [_reason_label(str(result.reasonCode))])
	else:
		_status_label.text = _format_localized("%dFの床を建設しました。支出: ¥%s", [floor_number, _format_yen(int(result.costYen))])
		_refresh()


func _build_office_on_floor(floor_number: int) -> void:
	var start_cell := 34 if floor_number == 1 else 46
	var result: Dictionary = Game.submit_command("PlaceFacility", {"definitionId": "office", "floor": floor_number, "x": start_cell})
	if not result.success:
		_status_label.text = _format_localized("施設を建設できません: %s", [_reason_label(str(result.reasonCode))])
		return
	_selected_facility_id = int(result.affectedIds[0])
	_status_label.text = _format_localized("%dFの一般オフィスの工事を開始しました。", [floor_number])
	if result.get("warnings", []).has("WARN_ACCESS_MISSING"):
		_status_label.text += " 接続が完成するまで入居しません。"
	_refresh()


func _save_game() -> void:
	var result := Game.save_game()
	if result.success:
		var tutorial := Game.tutorial_progress()
		if bool(tutorial.get("enabled", false)) and not tutorial.get("completed", []).has("T09"):
			Game.mark_tutorial_step("T09")
			var progress_save: Dictionary = Game.save_game()
			if not progress_save.success:
				_status_label.text = Locale.translate_text("ゲームは保存しましたが、ガイド進捗の保存に失敗しました。")
				_refresh_tutorial()
				return
		_status_label.text = Locale.translate_text("保存しました。")
	else:
		_status_label.text = _format_localized("保存できません: %s", [_reason_label(str(result.reasonCode))])
	_refresh_tutorial()


func _load_game() -> void:
	if not Game.has_save():
		_status_label.text = "読み込みできません: 保存データがありません。"
		return
	if Game.has_unsaved_changes():
		if not is_instance_valid(_load_dialog):
			_load_dialog = ConfirmationDialog.new()
			_load_dialog.title = "読み込み確認"
			_load_dialog.ok_button_text = "読み込む"
			_load_dialog.cancel_button_text = "キャンセル"
			_load_dialog.dialog_autowrap = true
			_load_dialog.confirmed.connect(_perform_load_game)
			_load_dialog.canceled.connect(_cancel_load_game)
			add_child(_load_dialog)
		_load_dialog.dialog_text = "現在の進行状況を破棄して、最新の保存データを読み込みますか？"
		_load_dialog_resume_speed = Game.speed
		Game.submit_command("Pause", {"paused": true})
		_load_dialog.popup_centered()
		return
	_perform_load_game()


func _perform_load_game() -> void:
	var result := Game.load_game()
	_status_label.text = Locale.translate_text("保存データを読み込みました。") if result.success else _format_localized("読み込みできません: %s", [_reason_label(str(result.reasonCode))])
	if not result.success and _load_dialog_resume_speed > 0:
		Game.submit_command("SetSpeed", {"speed": _load_dialog_resume_speed})
	_load_dialog_resume_speed = 0


func _cancel_load_game() -> void:
	if _load_dialog_resume_speed > 0:
		Game.submit_command("SetSpeed", {"speed": _load_dialog_resume_speed})
	_load_dialog_resume_speed = 0
	_status_label.text = "読み込みをキャンセルしました。"


func _on_world_input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		# Trackpad two-finger scroll pans the view.
		_pan_camera(-(event as InputEventPanGesture).delta * 24.0)
		_world_view.accept_event()
		return
	if event is InputEventMagnifyGesture:
		_zoom_at((event as InputEventMagnifyGesture).position, (event as InputEventMagnifyGesture).factor)
		_world_view.accept_event()
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _drag_pan_button != -1 and not _is_panning:
			if not _drag_pan_moved and motion.position.distance_to(_drag_pan_origin) >= DRAG_PAN_THRESHOLD:
				_drag_pan_moved = true
			if _drag_pan_moved:
				_pan_camera(motion.relative)
				_world_view.accept_event()
				return
		if _is_panning:
			_camera_offset += motion.relative
			_clamp_camera()
			_redraw_world()
			_world_view.accept_event()
		elif _active_tool != "select":
			if not _dragging_floor:
				_follow_cursor_floor(motion.position)
			_preview_cell = _cell_at(motion.position)
			_refresh_preview()
			_redraw_world()
		return
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	# Shift+wheel scrolls sideways, Ctrl+wheel scrolls up/down; the plain wheel keeps zooming (UI-01).
	if mouse_event.pressed and mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and (mouse_event.shift_pressed or mouse_event.ctrl_pressed):
		var step := 90.0 * (1.0 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		_pan_camera(Vector2(step, 0.0) if mouse_event.shift_pressed else Vector2(0.0, step))
		_world_view.accept_event()
		return
	if mouse_event.pressed and mouse_event.button_index in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		_pan_camera(Vector2(90.0 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_LEFT else -90.0, 0.0))
		_world_view.accept_event()
		return
	if mouse_event.button_index == MOUSE_BUTTON_RIGHT or (mouse_event.button_index == MOUSE_BUTTON_LEFT and _active_tool == "select" and not _space_pressed):
		if mouse_event.pressed:
			_drag_pan_button = mouse_event.button_index
			_drag_pan_origin = mouse_event.position
			_drag_pan_moved = false
		elif mouse_event.button_index == _drag_pan_button:
			var was_drag := _drag_pan_moved
			_drag_pan_button = -1
			_drag_pan_moved = false
			if was_drag:
				_world_view.accept_event()
				return
			if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
				_cancel_build_preview()
				return
	if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_event.pressed:
		_zoom_at(mouse_event.position, 1.12)
		_world_view.accept_event()
		return
	if mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_event.pressed:
		_zoom_at(mouse_event.position, 1.0 / 1.12)
		_world_view.accept_event()
		return
	if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
		# Right click (released without dragging) cancels the preview; right-drag pans.
		_world_view.accept_event()
		return
	if mouse_event.button_index == MOUSE_BUTTON_MIDDLE or (mouse_event.button_index == MOUSE_BUTTON_LEFT and _space_pressed):
		if mouse_event.pressed:
			_is_panning = true
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				_space_used_for_pan = true
		else:
			_is_panning = false
		_world_view.accept_event()
		return
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and not mouse_event.pressed and _dragging_floor:
		_preview_cell = _cell_at(mouse_event.position)
		_refresh_preview()
		if bool(_preview_result.get("ok", false)):
			var result: Dictionary = Game.submit_command("BuildFloor", {"floor": int(_floor_selector.value), "xStart": _drag_start_cell, "xEnd": _preview_cell})
			if result.success:
				_status_label.text = _format_localized("床を建設しました。支出: ¥%s", [_format_yen(int(result.costYen))])
			else:
				_status_label.text = _format_localized("床を建設できません: %s", [_reason_label(str(result.reasonCode))])
		else:
			_status_label.text = _format_localized("床を建設できません: %s", [_reason_label(str(_preview_result.get("reason", "")))])
		_dragging_floor = false
		_drag_start_cell = -1
		_preview_cell = -1
		_preview_result.clear()
		_refresh()
		_world_view.accept_event()
		return
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
		return
	var sim = Game.sim
	if _active_tool != "select":
		_follow_cursor_floor(mouse_event.position)
	if _active_tool == "floor":
		_dragging_floor = true
		_drag_start_cell = _cell_at(mouse_event.position)
		_preview_cell = _drag_start_cell
		_refresh_preview()
		_world_view.accept_event()
		return
	if _active_tool == "facility":
		_preview_cell = _cell_at(mouse_event.position)
		_refresh_preview()
		if not bool(_preview_result.get("ok", false)):
			_status_label.text = _format_localized("配置できません: %s", [_reason_label(str(_preview_result.get("reason", "")))])
			_world_view.accept_event()
			return
		var definition_id := _selected_definition_id
		var result: Dictionary = Game.submit_command("PlaceFacility", {"definitionId": definition_id, "floor": int(_floor_selector.value), "x": _preview_cell})
		if result.success:
			_selected_facility_id = int(result.affectedIds[0])
			_status_label.text = _format_localized("施設の工事を開始しました。費用: ¥%s", [_format_yen(int(result.costYen))])
			if result.get("warnings", []).has("WARN_ACCESS_MISSING"):
				_status_label.text += " 交通接続が必要です。"
			_preview_cell = -1
			_preview_result.clear()
		else:
			_status_label.text = _format_localized("配置できません: %s", [_reason_label(str(result.reasonCode))])
		_refresh()
		_world_view.accept_event()
		return
	if _active_tool == "transport":
		_preview_cell = _cell_at(mouse_event.position)
		_refresh_preview()
		if bool(_preview_result.get("ok", false)):
			var spec := _transport_preview_spec(_preview_cell)
			var transport_result: Dictionary = Game.submit_command(str(spec.kind), spec.payload)
			if transport_result.success:
				_selected_transport_instance_id = int(transport_result.affectedIds[0])
				_selected_transport_instance_kind = "stairs" if str(spec.kind) == "BuildStairs" else "elevator"
				_status_label.text = _format_localized("交通設備を配置しました。費用: ¥%s", [_format_yen(int(transport_result.costYen))])
			else:
				_status_label.text = _format_localized("配置できません: %s", [_reason_label(str(transport_result.reasonCode))])
		else:
			_status_label.text = _format_localized("配置できません: %s", [_reason_label(str(_preview_result.get("reason", "")))])
		_preview_cell = -1
		_preview_result.clear()
		_refresh()
		_world_view.accept_event()
		return
	var world_position := (mouse_event.position - _camera_offset) / _camera_zoom
	var center_x := _world_view.size.x / 2.0
	_selected_facility_id = 0
	_selected_transport_instance_id = 0
	_selected_transport_instance_kind = ""
	_selected_floor_cell = -1
	for shaft in sim.shafts.values():
		var shaft_x := center_x + (float(shaft.x) - 32.0) * 24.0
		var shaft_top := _floor_base_line(int(shaft.top)) - (_world_floor_step() - _world_floor_thickness())
		var shaft_bottom := _floor_base_line(int(shaft.bottom)) - _world_floor_thickness()
		var shaft_rect := Rect2(Vector2(shaft_x, shaft_top), Vector2(48.0, shaft_bottom - shaft_top))
		if shaft_rect.has_point(world_position):
			_selected_transport_instance_id = int(shaft.id)
			_selected_transport_instance_kind = "elevator"
			break
	if _selected_transport_instance_id == 0:
		for stair in sim.stairs.values():
			var stair_x := _stair_center_world_x(stair, center_x)
			var stair_margin := _world_floor_step() * 0.09375
			var stair_y1 := _floor_base_line(int(stair.lower)) - _world_floor_thickness()
			var stair_y2 := _floor_base_line(int(stair.upper)) - _world_floor_thickness()
			var stair_rect := Rect2(Vector2(stair_x - 8.0, minf(stair_y1, stair_y2) - stair_margin), Vector2(16.0, absf(stair_y2 - stair_y1) + stair_margin * 2.0))
			if stair_rect.has_point(world_position):
				_selected_transport_instance_id = int(stair.id)
				_selected_transport_instance_kind = "stairs"
				break
	var facility_ids: Array = sim.facilities.keys()
	facility_ids.sort()
	facility_ids.reverse()
	if _selected_transport_instance_id == 0:
		for facility_id in facility_ids:
			var facility: Dictionary = sim.facilities[facility_id]
			var definition: Dictionary = sim.definitions[str(facility.definitionId)]
			var x := center_x + (float(facility.x) - 32.0) * 24.0
			var base_line := _floor_base_line(int(facility.floor))
			var height := float(int(definition.heightFloors)) * _world_floor_step()
			var rect := Rect2(Vector2(x, base_line - height + _world_floor_thickness()), Vector2(float(definition.widthCells) * 24.0, height - _world_floor_thickness()))
			if rect.has_point(world_position):
				_selected_facility_id = int(facility.id)
				break
	if _selected_facility_id == 0 and _selected_transport_instance_id == 0:
		var cell := int(floor((world_position.x - center_x) / 24.0)) + 32
		for floor_number in sim.floors:
			var line := _floor_base_line(int(floor_number))
			var row: Array = sim.floors[floor_number]
			if world_position.y >= line - _world_floor_thickness() and world_position.y <= line and cell >= 0 and cell < sim.width and int(row[cell]) != 0:
				_selected_floor_cell = cell
				_selected_floor_index = int(floor_number)
				break
	_refresh()
	_world_view.accept_event()


func _confirm_remove_selected() -> void:
	if _selected_facility_id <= 0 and _selected_transport_instance_id <= 0 and _selected_floor_cell < 0:
		return
	if _selected_facility_id > 0 and Game.sim.facilities.has(_selected_facility_id):
		var facility: Dictionary = Game.sim.facilities[_selected_facility_id]
		var definition: Dictionary = Game.sim.definitions[str(facility.definitionId)]
		var contract_id := int(facility.get("contractId", 0))
		var fee := 0
		if contract_id != 0 and Game.sim.contracts.has(contract_id):
			fee = int(Game.sim.contracts[contract_id].rent) * 2
		_remove_dialog.dialog_text = _format_localized("%sを撤去します。", [str(definition.get("name", "施設"))])
		_remove_dialog.dialog_text += "\n" + _facility_removal_impact(facility, definition)
		if fee > 0:
			_remove_dialog.dialog_text += _format_localized(" 契約解約費は¥%sです。", [_format_yen(fee)])
		else:
			_remove_dialog.dialog_text += Locale.translate_text(" 建設費は返金されません。")
	elif _selected_transport_instance_id > 0:
		var kind_name := "階段" if _selected_transport_instance_kind == "stairs" else "一般EV"
		_remove_dialog.dialog_text = _format_localized("%s #%dを撤去します。利用中の乗客がいる場合や、施設・人物が孤立する場合は撤去できません。", [kind_name, _selected_transport_instance_id])
		var change := {"excludeStair": _selected_transport_instance_id} if _selected_transport_instance_kind == "stairs" else {"excludeShaft": _selected_transport_instance_id}
		_remove_dialog.dialog_text += "\n" + _transport_removal_impact(change, _selected_transport_instance_id)
	else:
		_remove_dialog.dialog_text = _format_localized("%dFの床セル%dを撤去します。支持・交通接続に必要な床は撤去できません。", [_selected_floor_index, _selected_floor_cell])
		var structure_id: int = Game.sim.building.structure_at(_selected_floor_index, _selected_floor_cell)
		if structure_id > 0:
			_remove_dialog.dialog_text += "\n" + _format_localized("セル上の設備: %s", [_structure_name(structure_id)])
		var dependent_floors := _dependent_support_floors_for_cell(_selected_floor_index, _selected_floor_cell)
		if not dependent_floors.is_empty():
			_remove_dialog.dialog_text += "\n" + _format_localized("このセルに支持される階: %s", [", ".join(PackedStringArray(dependent_floors))])
		var removed_cells := {_selected_floor_index: {_selected_floor_cell: true}}
		var impact: Dictionary = Game.sim.transport.isolation_impact({"removedCells": removed_cells})
		_remove_dialog.dialog_text += "\n" + _isolation_impact_text(impact)
	_remove_dialog.popup_centered()


func _facility_removal_impact(facility: Dictionary, definition: Dictionary) -> String:
	var facility_id := int(facility.id)
	var contract_id := int(facility.get("contractId", 0))
	var rent_per_day := int(Game.sim.contracts.get(contract_id, {}).get("rent", 0)) if contract_id > 0 else 0
	var income_text: String
	if str(definition.get("lifecycleKind", "")) == "directly_operated":
		var sales_today := 0
		var current_day: int = Game.sim.day_number()
		for entry in Game.sim.ledger:
			if int(entry.get("facilityId", 0)) == facility_id and int(entry.get("day", -1)) == current_day and str(entry.get("category", "")) == "sales":
				sales_today += int(entry.get("amountYen", 0))
		income_text = _format_localized("本日の直営売上累計: ¥%s", [_format_yen(sales_today)])
	else:
		income_text = _format_localized("契約日額賃料: ¥%s/日", [_format_yen(rent_per_day)])
	var contract_people := int(Game.sim.contracts.get(contract_id, {}).get("people", 0)) if contract_id > 0 else 0
	var people_text := _format_localized(
		"契約人数: %d人 / 館内: %d人 / 利用中: %d人 / 待ち: %d人",
		[contract_people, int(facility.get("present", 0)), int(facility.get("inUse", 0)), facility.get("queue", []).size()]
	)
	return "%s\n%s" % [income_text, people_text]


func _transport_removal_impact(change: Dictionary, transport_id: int) -> String:
	var impact: Dictionary = Game.sim.transport.isolation_impact(change)
	var active_people := {}
	if _selected_transport_instance_kind == "stairs":
		for person in Game.sim.persons.values():
			if str(person.get("state", "")) in ["Stairs", "StairQueue"] and int(person.get("legRef", 0)) == transport_id:
				active_people[int(person.id)] = true
	else:
		var shaft: Dictionary = Game.sim.shafts.get(transport_id, {})
		var passengers: Array = shaft.get("passengers", [])
		var boarding: Array = shaft.get("boarding", [])
		for person_id in passengers + boarding:
			if Game.sim.persons.has(int(person_id)):
				active_people[int(person_id)] = true
		for queue_key in Game.sim.queues:
			if str(queue_key).begins_with("%d:" % transport_id):
				for person_id in Game.sim.queues[queue_key]:
					if Game.sim.persons.has(int(person_id)):
						active_people[int(person_id)] = true
	var lines := PackedStringArray([
		_format_localized("現在この交通設備を利用中・待機中の人物: %d人", [active_people.size()]),
		_isolation_impact_text(impact),
	])
	return "\n".join(lines)


func _isolation_impact_text(impact: Dictionary) -> String:
	var facility_names: Array[String] = []
	for facility_id in impact.get("facilityIds", []):
		facility_names.append(_structure_name(int(facility_id)))
	var people_count: int = impact.get("personIds", []).size()
	var names_text := Locale.translate_text("依存施設なし") if facility_names.is_empty() else ", ".join(PackedStringArray(facility_names))
	return "%s\n%s" % [
		_format_localized("退出経路を失う施設: %s", [names_text]),
		_format_localized("退出経路を失う人物: %d人", [people_count]),
	]


func _structure_name(structure_id: int) -> String:
	if Game.sim.facilities.has(structure_id):
		var facility: Dictionary = Game.sim.facilities[structure_id]
		var definition: Dictionary = Game.sim.definitions.get(str(facility.get("definitionId", "")), {})
		return _format_localized("%s %dF", [Locale.translate_text(str(definition.get("name", "施設"))), int(facility.get("floor", 0))])
	if Game.sim.stairs.has(structure_id):
		var stairs: Dictionary = Game.sim.stairs[structure_id]
		return _format_localized("階段 #%d (%dF–%dF)", [structure_id, int(stairs.get("lower", 0)), int(stairs.get("upper", 0))])
	if Game.sim.shafts.has(structure_id):
		var shaft: Dictionary = Game.sim.shafts[structure_id]
		return _format_localized("一般EV #%d (%dF–%dF)", [structure_id, int(shaft.get("bottom", 0)), int(shaft.get("top", 0))])
	return _format_localized("設備 #%d", [structure_id])


func _dependent_support_floors_for_cell(floor_number: int, cell: int) -> Array[String]:
	var candidates: Array[int] = [2, -1] if floor_number == 1 else ([floor_number + 1] if floor_number > 1 else [floor_number - 1])
	var dependent: Array[String] = []
	for candidate in candidates:
		if Game.sim.has_floor(candidate, cell):
			dependent.append("%dF" % candidate)
	return dependent


func _remove_selected() -> void:
	var result: Dictionary
	if _selected_facility_id > 0:
		result = Game.submit_command("RemoveFacility", {"facilityId": _selected_facility_id, "confirmTermination": true})
	elif _selected_transport_instance_id > 0:
		result = Game.submit_command("RemoveTransport", {"transportId": _selected_transport_instance_id})
	else:
		result = Game.submit_command("RemoveFloor", {"floor": _selected_floor_index, "xStart": _selected_floor_cell, "xEnd": _selected_floor_cell})
	if result.success:
		_status_label.text = "撤去を開始しました。"
		_selected_facility_id = 0
		_selected_transport_instance_id = 0
		_selected_transport_instance_kind = ""
		_selected_floor_cell = -1
	else:
		_status_label.text = _format_localized("撤去できません: %s", [_reason_label(str(result.reasonCode))])
	_refresh()


func _extend_selected_shaft(upward: bool) -> void:
	if not Game.sim.shafts.has(_selected_transport_instance_id):
		return
	var shaft: Dictionary = Game.sim.shafts[_selected_transport_instance_id]
	var new_bottom := int(shaft.bottom)
	var new_top := int(shaft.top)
	if upward:
		new_top = Game.sim.floor_from_index(Game.sim.floor_index(new_top) + 1)
	else:
		new_bottom = Game.sim.floor_from_index(Game.sim.floor_index(new_bottom) - 1)
	var payload := {"shaftId": _selected_transport_instance_id, "minFloor": new_bottom, "maxFloor": new_top}
	var preview: Dictionary = Game.sim.preview("ExtendShaft", payload)
	if not bool(preview.get("ok", false)):
		_status_label.text = _format_localized("EVを延長できません: %s", [_reason_label(str(preview.get("reason", "")))])
		return
	var result: Dictionary = Game.submit_command("ExtendShaft", payload)
	if result.success:
		var duration_min := ceili(float(preview.get("buildDurationMs", 0)) / 60_000.0)
		_status_label.text = _format_localized("EVの延長工事を開始しました。費用: ¥%s / 工期: %d分", [_format_yen(int(result.costYen)), duration_min])
	else:
		_status_label.text = _format_localized("EVを延長できません: %s", [_reason_label(str(result.reasonCode))])
	_refresh()


func _toggle_selected_facility_state() -> void:
	if not Game.sim.facilities.has(_selected_facility_id):
		return
	var facility: Dictionary = Game.sim.facilities[_selected_facility_id]
	var command := "OpenFacility" if str(facility.state) == "Closed" else "CloseFacility"
	var payload := {"facilityId": _selected_facility_id}
	var preview: Dictionary = Game.sim.preview(command, payload)
	if not bool(preview.get("ok", false)):
		if command == "CloseFacility" and str(preview.get("reason", "")) == "CONTRACT_ACTIVE":
			var contract_id := int(facility.get("contractId", 0))
			var fee := int(Game.sim.contracts.get(contract_id, {}).get("rent", 0)) * 2
			_facility_close_pending_id = _selected_facility_id
			_facility_close_dialog.dialog_text = _format_localized("契約を終了して施設を閉鎖します。解約費¥%sが発生します。", [_format_yen(fee)])
			_facility_close_dialog.popup_centered()
			return
		_status_label.text = _format_localized("施設を操作できません: %s", [_reason_label(str(preview.get("reason", "")))])
		return
	var result: Dictionary = Game.submit_command(command, payload)
	if result.success:
		_status_label.text = Locale.translate_text("施設を再開しました。") if command == "OpenFacility" else Locale.translate_text("施設の閉鎖処理を開始しました。")
	else:
		_status_label.text = _format_localized("施設を操作できません: %s", [_reason_label(str(result.reasonCode))])
	_refresh()


func _confirm_close_selected_facility() -> void:
	if _facility_close_pending_id <= 0 or not Game.sim.facilities.has(_facility_close_pending_id):
		_facility_close_pending_id = 0
		return
	var result: Dictionary = Game.submit_command("CloseFacility", {"facilityId": _facility_close_pending_id, "confirmTermination": true})
	_status_label.text = Locale.translate_text("施設の閉鎖を開始しました。") if result.success else _format_localized("施設を閉鎖できません: %s", [_reason_label(str(result.reasonCode))])
	_facility_close_pending_id = 0
	_refresh()


func _draw_world() -> void:
	var sim = Game.sim
	if sim == null:
		return
	_draw_target = _static_canvas
	if is_instance_valid(_minimap) and _minimap.visible:
		_minimap.queue_redraw()
	var area := _world_view.size
	var center_x := area.x / 2.0
	var daylight := _daylight_factor(int(sim.time_ms))
	var night_amount := 1.0 - daylight
	var ground_y := _floor_base_line(1)
	var art_mode := not _color_vision_assist and not _vc12_candidate_components_preview and _vc12_candidate_textures.is_empty()
	if not (art_mode and _world_renderer.draw_backdrop(self, area, ground_y * _camera_zoom + _camera_offset.y)):
		_draw_sky_and_city(area, daylight, ground_y * _camera_zoom + _camera_offset.y)
	_draw_target.draw_set_transform(_camera_offset, 0.0, Vector2(_camera_zoom, _camera_zoom))
	_draw_site(center_x, ground_y, daylight)
	if art_mode:
		_world_renderer.render(self, center_x, area, daylight, night_amount)
		return
	var candidate_foreground_draws: Array[Dictionary] = []
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		var line := _floor_base_line(int(floor_number))
		for cell in sim.width:
			if int(row[cell]) == 0:
				continue
			var x := center_x + float(cell - 32) * 24.0
			var color := Color("#476b83") if int(floor_number) > 0 else Color("#718477")
			if _color_vision_assist:
				color = Color("#527ba4") if int(floor_number) > 0 else Color("#6f7785")
			color = color.lerp(Color("#1d2a3c"), night_amount * 0.72)
			var floor_texture: Texture2D = _vc12_candidate_component_textures.get("floor")
			if _vc12_candidate_components_preview and floor_texture != null:
				_draw_target.draw_texture_rect(floor_texture, Rect2(Vector2(x, line - 3.0), Vector2(24.0, 3.0)), false)
			else:
				_draw_target.draw_rect(Rect2(Vector2(x, line - _world_floor_thickness()), Vector2(24.0, _world_floor_thickness())), color)
			if _selected_floor_cell == cell and _selected_floor_index == int(floor_number):
				_draw_target.draw_rect(Rect2(Vector2(x - 2.0, line - 14.0), Vector2(28.0, 16.0)), Color("#d19b4a"), false, 3.0)
	var facility_ids: Array = sim.facilities.keys()
	facility_ids.sort()
	for facility_id in facility_ids:
		var facility: Dictionary = sim.facilities[facility_id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var line := _floor_base_line(int(facility.floor))
		var x := center_x + (float(facility.x) - 32.0) * 24.0
		var w := float(definition.widthCells) * 24.0
		var h := float(definition.heightFloors) * _world_floor_step() - _world_floor_thickness()
		var color := Color("#70a4aa") if str(facility.state) == "Operating" else Color("#aab7c2")
		var candidate_texture: Texture2D = _vc12_candidate_textures.get(str(definition.get("assetId", "")))
		var candidate_foreground: Texture2D
		if _vc12_candidate_foreground_occlusion_preview:
			var facility_asset_id := str(definition.get("assetId", ""))
			candidate_foreground = _vc12_candidate_foreground_layers.get(facility_asset_id)
			var foreground_background: Texture2D = _vc12_candidate_foreground_backgrounds.get(facility_asset_id)
			if foreground_background != null:
				candidate_texture = foreground_background
		if str(facility.state) == "BlockedAccess":
			color = Color("#d6a15d")
		if _color_vision_assist:
			color = Color("#4e85b6") if str(facility.state) == "Operating" else Color("#c3ccd6")
			if str(facility.state) == "BlockedAccess":
				color = Color("#f0c44e")
		color = color.lerp(Color("#18263a"), night_amount * 0.74)
		var facility_rect := Rect2(Vector2(x, line - h), Vector2(w, h))
		if candidate_texture != null:
			var candidate_rect := facility_rect
			if _vc12_candidate_preserve_aspect:
				var uniform_scale := w / float(candidate_texture.get_width())
				candidate_rect.size.y = float(candidate_texture.get_height()) * uniform_scale
				candidate_rect.position.y = line - candidate_rect.size.y
			_draw_target.draw_texture_rect(candidate_texture, candidate_rect, false)
			if candidate_foreground != null:
				candidate_foreground_draws.append({"texture": candidate_foreground, "rect": candidate_rect})
		else:
			_draw_target.draw_rect(facility_rect, color)
			_draw_target.draw_rect(facility_rect, Color("#365163"), false, 2.0)
		if candidate_texture == null and night_amount > 0.12 and not _color_vision_assist:
			var window_color := Color(1.0, 0.79, 0.43, 0.28 + night_amount * 0.58)
			var window_y := line - h + 5.0
			while window_y + 7.0 <= line - _world_floor_thickness() - 4.0:
				var window_x := x + 7.0
				while window_x + 6.0 < x + w - 5.0:
					_draw_target.draw_rect(Rect2(Vector2(window_x, window_y), Vector2(6.0, 7.0)), window_color)
					window_x += 14.0
				window_y += 18.0
		if _color_vision_assist and candidate_texture == null:
			var state_mark := "—"
			if str(facility.state) == "Operating":
				state_mark = "OK"
			elif str(facility.state) == "BlockedAccess":
				state_mark = "!"
			_draw_target.draw_string(ThemeDB.fallback_font, Vector2(x + 5.0, line - h + 14.0), state_mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#122432"))
		if int(facility.id) == _selected_facility_id:
			_draw_target.draw_rect(Rect2(Vector2(x - 2.0, line - h - 2.0), Vector2(w + 4.0, h + 4.0)), Color("#d19b4a"), false, 3.0)
		var facility_label_color := Color("#122432").lerp(Color("#eff5fc"), night_amount * 0.9)
		if candidate_texture == null:
			_draw_target.draw_string(ThemeDB.fallback_font, Vector2(x + 5.0, line - 20.0), str(definition.get("name", "施設")), HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 12, facility_label_color)
	for stair in sim.stairs.values():
		var x := _stair_center_world_x(stair, center_x)
		var y1 := _floor_base_line(int(stair.lower)) - _world_floor_thickness()
		var y2 := _floor_base_line(int(stair.upper)) - _world_floor_thickness()
		var stair_color := Color("#b26c39") if str(stair.get("lifecycle", "Operating")) == "Operating" else Color("#caa866")
		var stair_shadow := stair_color.darkened(0.38)
		var stair_texture: Texture2D = _vc12_candidate_component_textures.get("stairs")
		if _vc12_candidate_components_preview and stair_texture != null:
			var source_scale := 24.0 / 128.0
			var lower_line := _floor_base_line(int(stair.lower))
			var stair_left := center_x + (float(stair.x) - 32.0) * 24.0 + 6.0
			_draw_target.draw_texture_rect(stair_texture, Rect2(Vector2(stair_left, lower_line - 304.0 * source_scale), Vector2(128.0 * source_scale, 320.0 * source_scale)), false)
		else:
			var stair_left := x - 9.0
			var stair_right := x + 9.0
			_draw_target.draw_line(Vector2(x, y1), Vector2(stair_left, y1), stair_color, 2.0)
			_draw_target.draw_line(Vector2(stair_right, y2), Vector2(x, y2), stair_color, 2.0)
			var step_count := 12
			var tread_width := (stair_right - stair_left) / float(step_count)
			var step_rise := (y1 - y2) / float(step_count)
			var step_x := stair_left
			var step_y := y1
			for step_index in step_count:
				var next_x := stair_left + tread_width * float(step_index + 1)
				var next_y := y1 - step_rise * float(step_index + 1)
				_draw_target.draw_line(Vector2(step_x, step_y), Vector2(next_x, step_y), stair_color, 2.0)
				_draw_target.draw_line(Vector2(next_x, step_y), Vector2(next_x, next_y), stair_shadow, 1.5)
				step_x = next_x
				step_y = next_y
	var render_ms := float(sim.time_ms) + Game.interpolation_ms()
	for shaft in sim.shafts.values():
		var x := center_x + (float(shaft.x) - 32.0) * 24.0
		var top := _floor_base_line(int(shaft.top)) - (_world_floor_step() - _world_floor_thickness())
		var bottom := _floor_base_line(int(shaft.bottom)) - _world_floor_thickness()
		var car_index: float = sim.transport.car_position(shaft, render_ms)
		var elevator_background: Texture2D = _vc12_candidate_component_textures.get("elevatorBackground")
		var elevator_car: Texture2D = _vc12_candidate_component_textures.get("elevatorCar")
		var elevator_doors_closed: Texture2D = _vc12_candidate_component_textures.get("elevatorDoorsClosed")
		var elevator_doors_open: Texture2D = _vc12_candidate_component_textures.get("elevatorDoorsOpen")
		if _vc12_candidate_components_preview and elevator_background != null and elevator_doors_closed != null and elevator_doors_open != null and elevator_car != null:
			var source_scale := 24.0 / 128.0
			for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
				var floor_line := _floor_base_line(floor_number)
				var module_rect := Rect2(Vector2(x, floor_line - 144.0 * source_scale), Vector2(256.0 * source_scale, 160.0 * source_scale))
				_draw_target.draw_texture_rect(elevator_background, module_rect, false)
			var car_floor_line := area.y - _world_ground_height() - car_index * _world_floor_step()
			var car_rect := Rect2(
				Vector2(x + 128.0 * source_scale - 32.0 * source_scale, car_floor_line - 104.0 * source_scale),
				Vector2(64.0 * source_scale, 104.0 * source_scale)
			)
			_draw_target.draw_texture_rect(elevator_car, car_rect, false)
			_draw_elevator_passenger_markers(shaft, car_rect)
			for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
				var floor_line := _floor_base_line(floor_number)
				var module_rect := Rect2(Vector2(x, floor_line - 144.0 * source_scale), Vector2(256.0 * source_scale, 160.0 * source_scale))
				var door_fraction: float = sim.transport.door_open_fraction(shaft, floor_number, render_ms)
				_draw_vc12_candidate_elevator_doors(elevator_doors_closed, module_rect, door_fraction)
		else:
			_draw_target.draw_rect(Rect2(Vector2(x, top), Vector2(48.0, bottom - top)), Color("#4f7d9a"), false, 3.0)
			var car_height := 30.0
			var car_y: float = area.y - _world_ground_height() - car_index * _world_floor_step() - (car_height + _world_floor_thickness())
			var car_color := Color("#94bdc3") if str(shaft.lifecycle) == "Operating" else Color("#b7a67c")
			var car_rect := Rect2(Vector2(x + 4.0, car_y), Vector2(40.0, car_height))
			_draw_target.draw_rect(car_rect, car_color)
			_draw_elevator_passenger_markers(shaft, car_rect)
			for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
				var landing_line := _floor_base_line(floor_number)
				var door_rect := Rect2(Vector2(x + 4.0, landing_line - 18.0), Vector2(40.0, 15.0))
				var door_frame := Color("#294352")
				var door_panel := Color("#7997a4")
				var door_open_fraction: float = sim.transport.door_open_fraction(shaft, floor_number, render_ms)
				_draw_target.draw_rect(door_rect, Color("#263942"))
				var panel_width := door_rect.size.x * 0.5 * (1.0 - door_open_fraction)
				if panel_width > 0.0:
					_draw_target.draw_rect(Rect2(door_rect.position, Vector2(panel_width, door_rect.size.y)), door_panel)
					_draw_target.draw_rect(Rect2(Vector2(door_rect.end.x - panel_width, door_rect.position.y), Vector2(panel_width, door_rect.size.y)), door_panel)
				_draw_target.draw_rect(door_rect, door_frame, false, 1.0)
	if _camera_zoom <= AgentLodRenderer.INDIVIDUAL_ZOOM_THRESHOLD:
		for batch in AgentLodRenderer.build_batches(
				sim.persons,
				_camera_zoom,
				true,
				Game.interpolation_ms(),
				float(Game.sim.transport.WALK_CELLS_PER_SEC)):
			var px := center_x + (float(batch.x) - 32.0) * 24.0 + 12.0
			var py := _floor_base_line(int(batch.floor)) - 13.0
			var person_color := Color("#bb5369") if bool(batch.visitor) else Color("#365d96")
			var radius := clampf(2.0 + sqrt(float(batch.count)), 3.0, 7.0)
			_draw_target.draw_circle(Vector2(px, py), radius, person_color)
		for person in sim.persons.values():
			if str(person.get("state", "")) != "Stairs":
				continue
			var stair_px := center_x + (_render_person_world_x(person) - 32.0) * 24.0 + 12.0
			var stair_py := _render_person_floor_line(person) - 13.0
			var stair_person_color := Color("#bb5369") if str(person.get("kind", "")) == "visitor" else Color("#365d96")
			_draw_target.draw_circle(Vector2(stair_px, stair_py), 3.0, stair_person_color)
	else:
		for person in sim.persons.values():
			if str(person.state) in ["Outside", "Riding", "Boarding"]:
				continue
			var px := center_x + (_render_person_world_x(person) - 32.0) * 24.0 + 12.0
			var person_floor_line := _render_person_floor_line(person)
			var py := person_floor_line - 13.0
			var person_state := str(person.get("state", ""))
			var review_action := str(person.get("candidateReviewAction", "")) if _vc12_candidate_components_preview else ""
			var candidate_action := CharacterStateRenderer.candidate_animation_for_state(person_state, review_action)
			var candidate_frames: Array[Texture2D] = []
			var frame_interval_ms := 100.0
			if candidate_action == "walk":
				candidate_frames = _vc12_candidate_character_frames
			elif candidate_action == "idle":
				candidate_frames = _vc12_candidate_idle_frames
				frame_interval_ms = 250.0
			elif candidate_action == "sit":
				candidate_frames = _vc12_candidate_sit_frames
				frame_interval_ms = 250.0
			if _vc12_candidate_components_preview and not candidate_frames.is_empty():
				var frame_index := posmod(floori(render_ms / frame_interval_ms), candidate_frames.size())
				var character_texture: Texture2D = candidate_frames[frame_index]
				if candidate_action == "walk":
					var leg_index := int(person.get("legIndex", -1))
					var legs: Array = person.get("legs", [])
					if leg_index >= 0 and leg_index < legs.size():
						var leg: Dictionary = legs[leg_index]
						var person_floor := int(person.get("floor", 0))
						var flip_walk := CharacterStateRenderer.candidate_walk_flips_horizontally(
							person_state,
							float(person.get("x", 0.0)),
							float(leg.get("x", person.get("x", 0.0))),
							int(leg.get("from", person_floor)),
							int(leg.get("to", person_floor))
						)
						if flip_walk and _vc12_candidate_character_frames_flipped.size() == candidate_frames.size():
							character_texture = _vc12_candidate_character_frames_flipped[frame_index]
				var character_scale := 24.0 / 128.0
				_draw_target.draw_texture_rect(character_texture, Rect2(Vector2(px - 48.0 * character_scale, person_floor_line - 88.0 * character_scale), Vector2(96.0 * character_scale, 96.0 * character_scale)), false)
			else:
				_draw_target.draw_circle(Vector2(px, py), 4.0, Color("#bb5369") if str(person.kind) == "visitor" else Color("#365d96"))
	if _vc12_candidate_components_preview and not _vc12_candidate_character_frames.is_empty() and sim.persons.is_empty():
		var preview_floor := 1
		var preview_x := center_x + (23.5 - 32.0) * 24.0 + 12.0
		var preview_floor_line := _floor_base_line(preview_floor)
		var preview_scale := 24.0 / 128.0
		var preview_frame_index := posmod(floori(render_ms / 100.0), _vc12_candidate_character_frames.size())
		var preview_frame := _vc12_candidate_character_frames[preview_frame_index]
		_draw_target.draw_texture_rect(preview_frame, Rect2(Vector2(preview_x - 48.0 * preview_scale, preview_floor_line - 88.0 * preview_scale), Vector2(96.0 * preview_scale, 96.0 * preview_scale)), false)
	for foreground_draw in candidate_foreground_draws:
		_draw_target.draw_texture_rect(foreground_draw.texture, foreground_draw.rect, false)
	_draw_build_preview(center_x)
	var caption_color := Color("#526a79").lerp(Color("#d7e5f3"), night_amount * 0.9)
	_draw_target.draw_string(ThemeDB.fallback_font, Vector2(20.0, 28.0), "正面断面 / 1セル=4m", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, caption_color)
	_draw_floor_labels()
	_draw_guide_callout()
	_draw_ev_overlay()
	_draw_target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _vc12_candidate_textures.is_empty():
		_draw_target.draw_rect(Rect2(Vector2(10.0, 8.0), Vector2(minf(742.0, area.x - 20.0), 28.0)), Color("#fff0d8"))
		var scale_mode := "uniform source ratio + floor scale" if _vc12_candidate_match_floor_scale else ("uniform source ratio" if _vc12_candidate_preserve_aspect else "fit current floor slot")
		var component_suffix := " / floor-stair-elevator-character" if _vc12_candidate_components_preview else ""
		if _vc12_candidate_foreground_occlusion_preview:
			component_suffix += " / foreground-layer-candidate"
		var candidate_variant_suffix := " / lobby flat v2" if _vc12_candidate_lobby_v2_preview else ""
		_draw_target.draw_string(ThemeDB.fallback_font, Vector2(18.0, 27.0), "VC-12 ART PREVIEW / candidate only / %s%s%s" % [scale_mode, component_suffix, candidate_variant_suffix], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#8b2e36"))


func _draw_elevator_passenger_markers(shaft: Dictionary, car_rect: Rect2) -> void:
	var markers := ElevatorPassengerRenderer.marker_layout(shaft, Game.sim.persons, car_rect, _camera_zoom)
	for marker in markers:
		var person_id := int(marker.get("personId", -1))
		var passenger: Dictionary = Game.sim.persons.get(person_id, {})
		var candidate_action := CharacterStateRenderer.candidate_animation_for_state(str(passenger.get("state", "")))
		if _vc12_candidate_components_preview and candidate_action == "idle" and not _vc12_candidate_idle_frames.is_empty() and marker.has("personId"):
			var frame_index := posmod(floori((float(Game.sim.time_ms) + Game.interpolation_ms()) / 250.0), _vc12_candidate_idle_frames.size())
			# Interior glass bounds match elevator_car_64x104.svg (x=12..52, y=14..70).
			var glass_left := car_rect.position.x + car_rect.size.x * 12.0 / 64.0
			var glass_top := car_rect.position.y + car_rect.size.y * 14.0 / 104.0
			var glass_width := car_rect.size.x * 40.0 / 64.0
			var glass_height := car_rect.size.y * 56.0 / 104.0
			var sprite_size := glass_height
			var visible_half_width := sprite_size * 8.0 / 96.0
			var sprite_center_x := clampf(float(marker.position.x), glass_left + visible_half_width, glass_left + glass_width - visible_half_width)
			var sprite_rect := Rect2(Vector2(sprite_center_x - sprite_size * 0.5, glass_top), Vector2(sprite_size, sprite_size))
			_draw_target.draw_texture_rect(_vc12_candidate_idle_frames[frame_index], sprite_rect, false)
			continue
		var position: Vector2 = marker.position
		var radius := float(marker.radius)
		_draw_target.draw_circle(position, radius + 0.8, Color("#24333c"))
		_draw_target.draw_circle(position, radius, marker.color)


func _draw_vc12_candidate_elevator_doors(closed_doors: Texture2D, module_rect: Rect2, open_fraction: float) -> void:
	var scale_x := module_rect.size.x / 256.0
	var scale_y := module_rect.size.y / 160.0
	var frame_rect := Rect2(module_rect.position + Vector2(80.0 * scale_x, 28.0 * scale_y), Vector2(96.0 * scale_x, 116.0 * scale_y))
	_draw_target.draw_rect(frame_rect, Color("#526268"), false, maxf(1.0, 3.0 * scale_x))
	var button_rect := Rect2(module_rect.position + Vector2(178.0 * scale_x, 113.0 * scale_y), Vector2(8.0 * scale_x, 20.0 * scale_y))
	_draw_target.draw_rect(button_rect, Color("#526166"))
	_draw_target.draw_circle(module_rect.position + Vector2(182.0 * scale_x, 119.0 * scale_y), maxf(0.7, 1.5 * scale_x), Color("#d7c88c"))
	var fraction := clampf(open_fraction, 0.0, 1.0)
	var panel_width := lerpf(32.0, 13.0, fraction)
	var left_x := lerpf(96.0, 84.0, fraction)
	var right_x := lerpf(128.0, 159.0, fraction)
	var panel_height := 105.0 * scale_y
	var panel_y := module_rect.position.y + 39.0 * scale_y
	var left_rect := Rect2(module_rect.position.x + left_x * scale_x, panel_y, panel_width * scale_x, panel_height)
	var right_rect := Rect2(module_rect.position.x + right_x * scale_x, panel_y, panel_width * scale_x, panel_height)
	_draw_target.draw_texture_rect_region(closed_doors, left_rect, Rect2(96.0, 39.0, 32.0, 105.0))
	_draw_target.draw_texture_rect_region(closed_doors, right_rect, Rect2(128.0, 39.0, 32.0, 105.0))


func _daylight_factor(time_ms: int) -> float:
	var day_ms: int = posmod(time_ms, Game.sim.DAY_MS)
	var hour := float(day_ms) / 3_600_000.0
	if hour < 5.0 or hour >= 21.0:
		return 0.06
	if hour < 7.0:
		return lerpf(0.06, 1.0, (hour - 5.0) / 2.0)
	if hour < 18.0:
		return 1.0
	return lerpf(1.0, 0.06, (hour - 18.0) / 3.0)


func _draw_build_preview(center_x: float) -> void:
	if _active_tool == "select" or _preview_cell < 0 or _preview_result.is_empty():
		return
	var valid := bool(_preview_result.get("ok", false))
	var color := Color(0.12, 0.72, 0.34, 0.34) if valid else Color(0.86, 0.14, 0.12, 0.34)
	var outline := Color("#168c45") if valid else Color("#c63731")
	if _color_vision_assist:
		color = Color(0.12, 0.38, 0.82, 0.30) if valid else Color(0.96, 0.68, 0.08, 0.38)
		outline = Color("#225c9a") if valid else Color("#986400")
	var floor_number := int(_floor_selector.value)
	var floor_line := _floor_base_line(floor_number)
	if _active_tool == "floor":
		var first := _preview_cell if not _dragging_floor else _drag_start_cell
		var low := mini(first, _preview_cell)
		var high := maxi(first, _preview_cell)
		for cell in range(low, high + 1):
			var x := center_x + float(cell - 32) * 24.0
			var rect := Rect2(Vector2(x, floor_line - _world_floor_thickness()), Vector2(24.0, _world_floor_thickness()))
			_draw_target.draw_rect(rect, color)
			_draw_target.draw_rect(rect, outline, false, 2.0)
		var label := "¥%s" % _format_yen(int(_preview_result.get("cost", 0)))
		if _color_vision_assist:
			label = "%s  %s" % ["OK" if valid else "!", label]
		_draw_target.draw_string(ThemeDB.fallback_font, Vector2(center_x + float(low - 32) * 24.0, floor_line - 20.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, outline)
		return
	if _active_tool == "transport":
		if not Game.sim.definitions.has(_selected_transport_id):
			return
		var spec := _transport_preview_spec(_preview_cell)
		var transport_definition: Dictionary = Game.sim.definitions[_selected_transport_id]
		var x := center_x + float(_preview_cell - 32) * 24.0
		var lower_line := _floor_base_line(int(spec.lowerFloor))
		var upper_line := _floor_base_line(int(spec.upperFloor))
		if _selected_transport_id == "stairs":
			_draw_target.draw_line(Vector2(x + 12.0, lower_line - _world_floor_thickness()), Vector2(x + 12.0, upper_line - _world_floor_thickness()), outline, maxf(2.0, _world_floor_step() * 0.125))
		else:
			var shaft_rect := Rect2(Vector2(x, upper_line - (_world_floor_step() - _world_floor_thickness())), Vector2(float(transport_definition.widthCells) * 24.0, lower_line - upper_line + _world_floor_step() - 2.0 * _world_floor_thickness()))
			_draw_target.draw_rect(shaft_rect, color)
			_draw_target.draw_rect(shaft_rect, outline, false, 3.0)
		var mark := "OK" if valid else "!"
		var transport_text := "%s %s / ¥%s" % [mark if _color_vision_assist else "", transport_definition.get("name", _selected_transport_id), _format_yen(int(_preview_result.get("cost", 0)))]
		_draw_target.draw_string(ThemeDB.fallback_font, Vector2(x, upper_line - _world_floor_step()), transport_text, HORIZONTAL_ALIGNMENT_LEFT, 200.0, 13, outline)
		return
	var definition_id := _selected_definition_id
	var definition: Dictionary = Game.sim.definitions.get(definition_id, {})
	if definition.is_empty():
		return
	var x := center_x + float(_preview_cell - 32) * 24.0
	var width := float(definition.widthCells) * 24.0
	var height := float(definition.heightFloors) * _world_floor_step() - _world_floor_thickness()
	var facility_rect := Rect2(Vector2(x, floor_line - height), Vector2(width, height))
	_draw_target.draw_rect(facility_rect, color)
	_draw_target.draw_rect(facility_rect, outline, false, 3.0)
	var state_mark := ("OK " if valid else "! ") if _color_vision_assist else ""
	var label_text := "%s%s / ¥%s" % [state_mark, definition.get("name", definition_id), _format_yen(int(_preview_result.get("cost", 0)))]
	_draw_target.draw_string(ThemeDB.fallback_font, Vector2(x, floor_line - height - 5.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(width, 180.0), 13, outline)


func _load_vc12_candidate_textures() -> void:
	for facility_id in VC12_CANDIDATE_ART_PATHS:
		if facility_id == "power" and not _vc12_candidate_six_floor_preview:
			continue
		if not Game.sim.definitions.has(facility_id):
			continue
		var path := VC12_LOBBY_FLAT_V2_CANDIDATE_PATH if facility_id == "lobby" and _vc12_candidate_lobby_v2_preview else str(VC12_CANDIDATE_ART_PATHS[facility_id])
		var image := Image.new()
		var load_error := image.load(ProjectSettings.globalize_path(path))
		var definition: Dictionary = Game.sim.definitions[facility_id]
		var expected_size := Vector2i(int(definition.widthCells) * 128, int(definition.heightFloors) * 160)
		if load_error != OK or image.get_size() != expected_size:
			push_warning("VC12 candidate preview skipped %s: size=%s expected=%s error=%s" % [facility_id, image.get_size(), expected_size, load_error])
			continue
		_vc12_candidate_textures[facility_id] = ImageTexture.create_from_image(image)
	print("VC12 candidate art preview enabled for %d facilities; candidates are not runtime assets." % _vc12_candidate_textures.size())
	if _vc12_candidate_components_preview:
		_load_vc12_candidate_component_textures()
	if _vc12_candidate_foreground_occlusion_preview:
		_load_vc12_candidate_foreground_layers()


func _load_vc12_candidate_foreground_layers() -> void:
	for facility_asset_id in _vc12_candidate_textures:
		if not Game.sim.definitions.has(facility_asset_id):
			continue
		var definition: Dictionary = Game.sim.definitions[facility_asset_id]
		var expected_size := Vector2i(int(definition.widthCells) * 128, int(definition.heightFloors) * 160)
		var background_path := "%s/%s_background_for_character.png" % [VC12_FOREGROUND_REVIEW_DIR, facility_asset_id]
		var foreground_path := "%s/%s_foreground_candidate.png" % [VC12_FOREGROUND_REVIEW_DIR, facility_asset_id]
		for entry in [{"path": background_path, "destination": _vc12_candidate_foreground_backgrounds}, {"path": foreground_path, "destination": _vc12_candidate_foreground_layers}]:
			var path := str(entry.path)
			var image := Image.new()
			var load_error := image.load(ProjectSettings.globalize_path(path))
			if load_error != OK or image.get_size() != expected_size:
				push_warning("VC12 foreground candidate skipped %s: size=%s expected=%s error=%s" % [path, image.get_size(), expected_size, load_error])
				continue
			(entry.destination as Dictionary)[facility_asset_id] = ImageTexture.create_from_image(image)
	print("VC12 candidate foreground review loaded %d/%d background and foreground layer pairs; masks remain unapproved." % [_vc12_candidate_foreground_layers.size(), _vc12_candidate_textures.size()])


func _load_vc12_candidate_component_textures() -> void:
	var base_path := "res://mockups/art_candidates/vc12_method_a_v1/structure/"
	var component_paths := {
		"floor": base_path + "floor_slab_128x16.png",
		"stairs": base_path + "stairs_two_floor_128x320.png",
		"elevatorBackground": base_path + "elevator_shaft_bg_256x160.png",
		"elevatorDoorsClosed": base_path + "elevator_doors_closed_256x160.png",
		"elevatorDoorsOpen": base_path + "elevator_doors_open_256x160.png",
		"elevatorCar": base_path + "elevator_car_64x104.png",
	}
	var expected_sizes := {
		"floor": Vector2i(128, 16),
		"stairs": Vector2i(128, 320),
		"elevatorBackground": Vector2i(256, 160),
		"elevatorDoorsClosed": Vector2i(256, 160),
		"elevatorDoorsOpen": Vector2i(256, 160),
		"elevatorCar": Vector2i(64, 104),
	}
	for component_id in component_paths:
		var path := str(component_paths[component_id])
		var image := Image.new()
		var load_error := image.load(ProjectSettings.globalize_path(path))
		var expected_size: Vector2i = expected_sizes[component_id]
		if load_error != OK or image.get_size() != expected_size:
			push_warning("VC12 component preview skipped %s: size=%s expected=%s error=%s" % [component_id, image.get_size(), expected_size, load_error])
			continue
		_vc12_candidate_component_textures[component_id] = ImageTexture.create_from_image(image)
	var character_path := "res://mockups/art_candidates/vc12_method_a_v1/character_walk_candidate_v7/walk_right_sheet_8f.png"
	var character_image := Image.new()
	var character_error := character_image.load(ProjectSettings.globalize_path(character_path))
	if character_error == OK and character_image.get_size() == Vector2i(768, 96):
		for frame_index in 8:
			var frame_image := character_image.get_region(Rect2i(frame_index * 96, 0, 96, 96))
			_vc12_candidate_character_frames.append(ImageTexture.create_from_image(frame_image))
			var flipped_frame_image := frame_image.duplicate()
			flipped_frame_image.flip_x()
			_vc12_candidate_character_frames_flipped.append(ImageTexture.create_from_image(flipped_frame_image))
	else:
		push_warning("VC12 character preview skipped: size=%s expected=768×96 error=%s" % [character_image.get_size(), character_error])
	var idle_path := "res://mockups/art_candidates/vc12_method_a_v1/character_idle_loop_candidate_v2/idle_right_sheet_4f.png"
	var idle_image := Image.new()
	var idle_error := idle_image.load(ProjectSettings.globalize_path(idle_path))
	if idle_error == OK and idle_image.get_size() == Vector2i(384, 96):
		for frame_index in 4:
			var frame_image := idle_image.get_region(Rect2i(frame_index * 96, 0, 96, 96))
			_vc12_candidate_idle_frames.append(ImageTexture.create_from_image(frame_image))
	else:
		push_warning("VC12 idle candidate skipped: size=%s expected=384×96 error=%s" % [idle_image.get_size(), idle_error])
	var sit_path := "res://mockups/art_candidates/vc12_method_a_v1/character_sit_loop_candidate_v2/sit_right_sheet_4f.png"
	var sit_image := Image.new()
	var sit_error := sit_image.load(ProjectSettings.globalize_path(sit_path))
	if sit_error == OK and sit_image.get_size() == Vector2i(384, 96):
		for frame_index in 4:
			var frame_image := sit_image.get_region(Rect2i(frame_index * 96, 0, 96, 96))
			_vc12_candidate_sit_frames.append(ImageTexture.create_from_image(frame_image))
	else:
		push_warning("VC12 sit candidate skipped: size=%s expected=384×96 error=%s" % [sit_image.get_size(), sit_error])
	print("VC12 structure preview loaded %d components, %d walk frames, %d idle frames and %d sit frames; candidates are not runtime assets." % [_vc12_candidate_component_textures.size(), _vc12_candidate_character_frames.size(), _vc12_candidate_idle_frames.size(), _vc12_candidate_sit_frames.size()])


func _refresh_simulation_delay_label() -> void:
	if not is_instance_valid(_simulation_delay_label):
		return
	_simulation_delay_label.visible = Game.slowed
	if Game.slowed:
		_simulation_delay_label.text = _format_localized(
			"処理遅延: ゲーム時間%d秒が未処理です",
			[maxi(1, floori(float(Game.accumulator)))]
		)


var _bench_refresh_usec: int = 0


func _refresh() -> void:
	var refresh_started := Time.get_ticks_usec()
	_refresh_body()
	_bench_refresh_usec += Time.get_ticks_usec() - refresh_started


func _refresh_body() -> void:
	if Game.sim == null or not is_instance_valid(_clock_label):
		return
	_refresh_simulation_delay_label()
	var sim = Game.sim
	if is_instance_valid(_management_window) and _management_window.visible and sim.time_ms - _last_management_refresh_ms >= 60_000:
		_refresh_management_window()
	_refresh_overlay_panels()
	_floor_selector.min_value = sim.min_floor
	_floor_selector.max_value = sim.max_floor
	if int(_floor_selector.value) == 0:
		_floor_selector.set_value_no_signal(1)
	var date: Dictionary = sim.calendar()
	_clock_label.text = _format_localized("%d年目 %d月", [int(date.year), int(date.month)]) + "  " + sim.format_clock()
	_cash_label.text = _header_yen(int(sim.cash))
	_refresh_guide()
	if sim.reports.is_empty():
		_profit_label.text = "—"
	else:
		var latest_report: Dictionary = sim.reports[-1]
		var latest_profit := int(latest_report.get("operatingProfit", 0))
		var profit_sign := "−" if latest_profit < 0 else "+"
		_profit_label.text = "%s %s¥%s" % ["▲" if latest_profit >= 0 else "▼", profit_sign, _format_yen(absi(latest_profit))]
		_profit_label.add_theme_color_override("font_color", UiTheme.SUCCESS if latest_profit >= 0 else UiTheme.DANGER)
		_profit_label.tooltip_text = _format_localized("Day %d の営業利益", [int(latest_report.get("day", 0))])
	_population_label.text = _format_localized("%d人／館内%d", [sim.population(), sim.people_in_building()])
	_rank_label.text = "★ %d" % int(sim.rank)
	if _facility_card_rank != int(sim.rank):
		_facility_card_rank = int(sim.rank)
		_refresh_facility_cards()
	for value in _speed_buttons:
		_speed_buttons[value].button_pressed = Game.speed == int(value)
	_refresh_tutorial()
	if is_instance_valid(_world_view):
		_redraw_world()
	if _active_tool != "select" and _preview_cell >= 0:
		_refresh_preview()
	if not is_instance_valid(_details_label):
		return
	_remove_button.visible = (_selected_facility_id > 0 and sim.facilities.has(_selected_facility_id)) or (_selected_transport_instance_id > 0 and (sim.stairs.has(_selected_transport_instance_id) or sim.shafts.has(_selected_transport_instance_id))) or _selected_floor_cell >= 0
	_facility_state_button.visible = false
	_extend_shaft_up_button.visible = false
	_extend_shaft_down_button.visible = false
	_remove_button.disabled = false
	if _selected_facility_id > 0 and sim.facilities.has(_selected_facility_id):
		var facility: Dictionary = sim.facilities[_selected_facility_id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var remaining := maxi(0, int(facility.get("remainingMs", 0)))
		var displayed_state := _state_label(str(facility.state))
		if str(facility.state) == "Closing" and bool(facility.get("closeOnEmpty", false)):
			displayed_state = "閉鎖処理中"
		_details_label.text = _format_localized("%s\n階:%dF  状態:%s\n工事残り:%d秒\n利用:%d/%d  待ち:%d", [
			definition.get("name", "施設"), int(facility.floor), displayed_state, ceili(float(remaining) / 1000.0),
			int(facility.get("inUse", 0)), sim.economy.effective_capacity(facility), facility.get("queue", []).size(),
		])
		var contract_id := int(facility.get("contractId", 0))
		if contract_id != 0 and sim.contracts.has(contract_id):
			var contract: Dictionary = sim.contracts[contract_id]
			_details_label.text += "\n" + _format_localized("賃料:¥%s/日  契約残り:%d日", [_format_yen(int(contract.rent)), int(contract.daysLeft)])
		_details_label.text += "\n" + _format_localized("満足度:%d  接続:%s", [int(sim.economy.rating(facility)), "可" if float(facility.get("accessSec", -1.0)) >= 0.0 else "不可"])
		_remove_button.text = "選択施設を撤去"
		var facility_state := str(facility.state)
		if facility_state == "Closed":
			_facility_state_button.visible = true
			_facility_state_button.text = "施設を再開"
		elif facility_state in ["Operating", "Vacant", "BlockedAccess"]:
			_facility_state_button.visible = true
			_facility_state_button.text = "施設を閉鎖"
	elif _selected_transport_instance_id > 0 and (sim.stairs.has(_selected_transport_instance_id) or sim.shafts.has(_selected_transport_instance_id)):
		_remove_button.text = "選択交通設備を撤去"
		if _selected_transport_instance_kind == "stairs" and sim.stairs.has(_selected_transport_instance_id):
			var stair: Dictionary = sim.stairs[_selected_transport_instance_id]
			var stair_remaining := maxi(0, int(stair.get("remainingMs", 0)))
			var stair_definition: Dictionary = sim.definitions.get("stairs", {})
			_details_label.text = _format_localized("階段 #%d\n接続: %dF ↔ %dF\nセル: %d\n状態: %s\n工事残り:%d秒\n定員:%d人/秒", [
				_selected_transport_instance_id, int(stair.lower), int(stair.upper), int(stair.x),
				_state_label(str(stair.get("lifecycle", "Operating"))), ceili(float(stair_remaining) / 1000.0), int(stair_definition.get("capacity", 6)),
			])
		else:
			var shaft: Dictionary = sim.shafts[_selected_transport_instance_id]
			var extension_remaining := int(shaft.get("extensionRemainingMs", 0))
			_details_label.text = _format_localized("一般EV #%d\n範囲: %dF～%dF\n停止階: %d\n状態: %s\n乗客: %d", [
				_selected_transport_instance_id, int(shaft.bottom), int(shaft.top), shaft.stops.size(), _state_label(str(shaft.lifecycle)), shaft.passengers.size() + shaft.boarding.size(),
			])
			if bool(shaft.get("powerRestricted", false)):
				_details_label.text += Locale.translate_text("\n電力不足: 既存の待ち列と乗客を解消してから運休します。")
			if extension_remaining > 0:
				_details_label.text += _format_localized("\n延長工事残り:%d分", [ceili(float(extension_remaining) / 60_000.0)])
			_extend_shaft_up_button.visible = true
			_extend_shaft_down_button.visible = true
			_remove_button.disabled = extension_remaining > 0
			var up_floor: int = sim.floor_from_index(sim.floor_index(int(shaft.top)) + 1)
			var up_payload := {"shaftId": _selected_transport_instance_id, "minFloor": int(shaft.bottom), "maxFloor": up_floor}
			var up_preview: Dictionary = sim.preview("ExtendShaft", up_payload)
			_extend_shaft_up_button.disabled = not bool(up_preview.get("ok", false))
			_extend_shaft_up_button.text = _format_localized("上へ%dF / ¥%s", [up_floor, _format_yen(int(up_preview.get("cost", 0)))]) if bool(up_preview.get("ok", false)) else _format_localized("上へ延長不可: %s", [_reason_label(str(up_preview.get("reason", "")))])
			var down_floor: int = sim.floor_from_index(sim.floor_index(int(shaft.bottom)) - 1)
			var down_payload := {"shaftId": _selected_transport_instance_id, "minFloor": down_floor, "maxFloor": int(shaft.top)}
			var down_preview: Dictionary = sim.preview("ExtendShaft", down_payload)
			_extend_shaft_down_button.disabled = not bool(down_preview.get("ok", false))
			_extend_shaft_down_button.text = _format_localized("下へ%dF / ¥%s", [down_floor, _format_yen(int(down_preview.get("cost", 0)))]) if bool(down_preview.get("ok", false)) else _format_localized("下へ延長不可: %s", [_reason_label(str(down_preview.get("reason", "")))])
	elif _selected_floor_cell >= 0:
		_remove_button.text = "選択床を撤去"
		var floor_unit_cost := 200_000 if _selected_floor_index < 0 else 100_000
		var floor_cost := int(round(float(floor_unit_cost) * float(sim.scenario.get("constructionCostMultiplier", 1.0))))
		_details_label.text = _format_localized("%dF 床セル %d\n床費:¥%s", [_selected_floor_index, _selected_floor_cell, _format_yen(floor_cost)])
	else:
		_remove_button.text = "選択施設を撤去"
		_details_label.text = "施設・交通設備・床を選択すると詳細を表示します。"


func _confirm_result(result: Dictionary, success_text: String) -> void:
	_status_label.text = Locale.translate_text(success_text) if result.success else _format_localized("操作できません: %s", [_reason_label(str(result.reasonCode))])


## Text is at least 14 px at 100 % UI scale (SCREEN_FLOW_SPEC 5, UI-02).
const MIN_LABEL_FONT_PX := 14


func make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.add_theme_font_size_override("font_size", maxi(font_size, MIN_LABEL_FONT_PX))
	label.add_theme_color_override("font_color", UiTheme.TEXT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _format_localized(source_text: String, values: Array) -> String:
	var localized_values := values.duplicate()
	for index in range(localized_values.size()):
		if localized_values[index] is String:
			localized_values[index] = Locale.translate_text(str(localized_values[index]))
	return Locale.translate_text(source_text) % localized_values


func style_panel(control: Control, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	control.add_theme_stylebox_override("panel", style)


func _format_yen(value: int) -> String:
	var source := str(value)
	var sign := ""
	if source.begins_with("-"):
		sign = "-"
		source = source.substr(1)
	var result := ""
	while source.length() > 3:
		result = "," + source.substr(source.length() - 3) + result
		source = source.substr(0, source.length() - 3)
	return sign + source + result


func _floor_base_line(floor_number: int) -> float:
	var level_offset: int = Game.sim.floor_index(floor_number)
	return _world_view.size.y - _world_ground_height() - float(level_offset) * _world_floor_step()


func _render_person_floor_line(person: Dictionary) -> float:
	var floor_line := _floor_base_line(int(person.floor))
	if str(person.get("state", "")) != "Stairs":
		return floor_line
	var leg_index := int(person.get("legIndex", -1))
	var legs: Array = person.get("legs", [])
	if leg_index < 0 or leg_index >= legs.size():
		return floor_line
	var leg: Dictionary = legs[leg_index]
	if str(leg.get("type", "")) != "stair":
		return floor_line
	var duration_ms: float = Game.sim.transport.stair_travel_sec() * 1000.0
	if duration_ms <= 0.0:
		return floor_line
	var remaining_ms := float(person.get("legTimerMs", 0)) - Game.interpolation_ms()
	var progress := clampf(1.0 - remaining_ms / duration_ms, 0.0, 1.0)
	var from_line := _floor_base_line(int(leg.get("from", person.floor)))
	var to_line := _floor_base_line(int(leg.get("to", person.floor)))
	return lerpf(from_line, to_line, progress)


func _render_person_world_x(person: Dictionary) -> float:
	var person_x := float(person.get("x", 0.0))
	var person_state := str(person.get("state", ""))
	if person_state == "Walking":
		var walk_leg_index := int(person.get("legIndex", -1))
		var walk_legs: Array = person.get("legs", [])
		if walk_leg_index >= 0 and walk_leg_index < walk_legs.size():
			var walk_leg: Dictionary = walk_legs[walk_leg_index]
			if str(walk_leg.get("type", "")) == "walk":
				return CharacterStateRenderer.interpolated_walk_x(
					person_state,
					person_x,
					float(walk_leg.get("x", person_x)),
					Game.interpolation_ms(),
					float(Game.sim.transport.WALK_CELLS_PER_SEC)
				)
	if person_state != "Stairs":
		return person_x
	var leg_index := int(person.get("legIndex", -1))
	var legs: Array = person.get("legs", [])
	if leg_index < 0 or leg_index >= legs.size():
		return person_x
	var leg: Dictionary = legs[leg_index]
	if str(leg.get("type", "")) != "stair":
		return person_x
	var duration_ms: float = Game.sim.transport.stair_travel_sec() * 1000.0
	if duration_ms <= 0.0:
		return person_x
	var remaining_ms := float(person.get("legTimerMs", 0)) - Game.interpolation_ms()
	var progress := clampf(1.0 - remaining_ms / duration_ms, 0.0, 1.0)
	var from_index: int = Game.sim.floor_index(int(leg.get("from", person.floor)))
	var to_index: int = Game.sim.floor_index(int(leg.get("to", person.floor)))
	var flight_progress := progress if from_index < to_index else 1.0 - progress
	var lower_landing_progress := 0.08
	var upper_landing_progress := 0.92
	var lateral_offset_cells: float
	if flight_progress < lower_landing_progress:
		lateral_offset_cells = lerpf(0.0, -0.375, flight_progress / lower_landing_progress)
	elif flight_progress > upper_landing_progress:
		lateral_offset_cells = lerpf(0.375, 0.0, (flight_progress - upper_landing_progress) / (1.0 - upper_landing_progress))
	else:
		var tread_progress := (flight_progress - lower_landing_progress) / (upper_landing_progress - lower_landing_progress)
		lateral_offset_cells = lerpf(-0.375, 0.375, tread_progress)
	return person_x + lateral_offset_cells


func _world_floor_step() -> float:
	return 64.0 if _vc12_legacy_floor_scale_preview else 30.0


func _stair_center_world_x(stair: Dictionary, center_x: float) -> float:
	return center_x + (float(stair.x) + 0.5 - 32.0) * 24.0 + 12.0


func _world_floor_thickness() -> float:
	return 12.0 if _vc12_legacy_floor_scale_preview else 3.0


func _world_ground_height() -> float:
	return 90.0 * _world_floor_step() / 64.0


func _pan_camera(delta: Vector2) -> void:
	_camera_offset += delta
	_clamp_camera()
	_redraw_world()


func _cancel_build_preview() -> void:
	_dragging_floor = false
	_drag_start_cell = -1
	_preview_cell = -1
	_preview_result.clear()
	_status_label.text = "未確定の建設プレビューを解除しました。"
	_redraw_world()
	_world_view.accept_event()


## WASD / arrow keys pan while held (Shift = faster), unless a text field or spin box has focus.
func _key_pan(delta: float) -> void:
	if not is_instance_valid(_world_view) or not _world_view.is_visible_in_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or focus is SpinBox:
		return
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y -= 1.0
	if direction == Vector2.ZERO:
		return
	var speed := KEY_PAN_SPEED * (2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	_pan_camera(direction.normalized() * speed * delta)


func _zoom_at(screen_position: Vector2, factor: float) -> void:
	var old_zoom := _camera_zoom
	var next_zoom := _camera_zoom * factor
	if old_zoom < 0.05:
		_camera_zoom = minf(next_zoom, 4.0) if factor > 1.0 else old_zoom
	else:
		_camera_zoom = clampf(next_zoom, 0.05, 4.0)
	var world_position := (screen_position - _camera_offset) / old_zoom
	_camera_offset = screen_position - world_position * _camera_zoom
	_clamp_camera()
	_redraw_world()


func _fit_building() -> void:
	if Game.sim == null:
		return
	var center_x := _world_view.size.x / 2.0
	var ground_y := _floor_base_line(1)
	# Fit what is built (plus headroom), not the rank's floor cap: at 200 floors the cap would shrink a
	# 20-storey tower to a sliver.
	var extent := _built_extent()
	var top_floor := mini(int(Game.sim.max_floor), int(extent.top) + 1)
	var top_y := ground_y - float(Game.sim.floor_index(top_floor) + 1) * _world_floor_step()
	var bottom_y := ground_y - float(Game.sim.floor_index(int(extent.bottom))) * _world_floor_step() + _world_ground_height()
	var first := maxi(0, int(extent.first) - 4)
	var last := mini(int(Game.sim.width) - 1, int(extent.last) + 4)
	var bounds := Rect2(
		Vector2(center_x + float(first - 32) * 24.0, top_y),
		Vector2(float(last - first + 1) * 24.0, bottom_y - top_y)
	)
	_fit_camera_to_rect(bounds)


## Highest/lowest built floor and first/last built cell (defaults to the 1F lot centre when empty).
func _built_extent() -> Dictionary:
	var sim = Game.sim
	var extent := {"top": 1, "bottom": 1, "first": 24, "last": 40}
	var any := false
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		for cell in row.size():
			if int(row[cell]) == 0:
				continue
			if not any:
				extent = {"top": int(floor_number), "bottom": int(floor_number), "first": cell, "last": cell}
				any = true
			extent.top = maxi(int(extent.top), int(floor_number))
			extent.bottom = mini(int(extent.bottom), int(floor_number))
			extent.first = mini(int(extent.first), cell)
			extent.last = maxi(int(extent.last), cell)
	return extent


func _fit_selection() -> void:
	if Game.sim == null:
		return
	var center_x := _world_view.size.x / 2.0
	var bounds := Rect2()
	if Game.sim.facilities.has(_selected_facility_id):
		var facility: Dictionary = Game.sim.facilities[_selected_facility_id]
		var definition: Dictionary = Game.sim.definitions[str(facility.definitionId)]
		var x := center_x + (float(facility.x) - 32.0) * 24.0
		var floor_line := _floor_base_line(int(facility.floor))
		var height := float(definition.heightFloors) * _world_floor_step()
		bounds = Rect2(Vector2(x, floor_line - height), Vector2(float(definition.widthCells) * 24.0, height))
	elif Game.sim.stairs.has(_selected_transport_instance_id):
		var stair: Dictionary = Game.sim.stairs[_selected_transport_instance_id]
		var x := _stair_center_world_x(stair, center_x)
		var lower_line := _floor_base_line(int(stair.lower))
		var upper_line := _floor_base_line(int(stair.upper))
		var top := minf(lower_line, upper_line)
		var bottom := maxf(lower_line, upper_line)
		bounds = Rect2(Vector2(x - 24.0, top - _world_floor_step()), Vector2(48.0, bottom - top + _world_floor_step()))
	elif Game.sim.shafts.has(_selected_transport_instance_id):
		var shaft: Dictionary = Game.sim.shafts[_selected_transport_instance_id]
		var x := center_x + (float(shaft.x) - 32.0) * 24.0
		var bottom_line := _floor_base_line(int(shaft.bottom))
		var top_line := _floor_base_line(int(shaft.top))
		var top := minf(bottom_line, top_line)
		var bottom := maxf(bottom_line, top_line)
		bounds = Rect2(Vector2(x, top - _world_floor_step()), Vector2(48.0, bottom - top + _world_floor_step()))
	elif _selected_floor_cell >= 0:
		var x := center_x + float(_selected_floor_cell - 32) * 24.0
		var floor_line := _floor_base_line(_selected_floor_index)
		bounds = Rect2(Vector2(x, floor_line - _world_floor_step()), Vector2(24.0, _world_floor_step()))
	else:
		var floor_line := _floor_base_line(_selected_floor_index)
		bounds = Rect2(Vector2(center_x - float(Game.sim.width) * 12.0, floor_line - _world_floor_step()), Vector2(float(Game.sim.width) * 24.0, _world_floor_step()))
	_fit_camera_to_rect(bounds)


func _fit_camera_to_rect(bounds: Rect2) -> void:
	var available := _world_view.size - Vector2(48.0, 48.0)
	if available.x <= 0.0 or available.y <= 0.0 or bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	_camera_zoom = minf(minf(available.x / bounds.size.x, available.y / bounds.size.y), 4.0)
	_camera_offset = _world_view.size / 2.0 - bounds.get_center() * _camera_zoom
	_clamp_camera()
	_redraw_world()


func _clamp_camera() -> void:
	# Keep at least a margin of the buildable lot (all cells, lowest to highest allowed floor) on screen.
	var center_x := _world_view.size.x / 2.0
	var half := float(Game.sim.width) * 12.0
	var top := _floor_base_line(Game.sim.max_floor) - _world_floor_step()
	var bottom := _floor_base_line(Game.sim.min_floor) + _world_ground_height()
	var margin := 40.0
	var left_px := (center_x - half) * _camera_zoom
	var right_px := (center_x + half) * _camera_zoom
	_camera_offset.x = clampf(_camera_offset.x, margin - right_px, _world_view.size.x - margin - left_px)
	_camera_offset.y = clampf(_camera_offset.y, margin - bottom * _camera_zoom, _world_view.size.y - margin - top * _camera_zoom)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not is_instance_valid(_game_root):
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			_confirm_exit()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_settings_window) and _settings_window.visible:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if key_event.keycode == KEY_SPACE:
		if key_event.pressed and not key_event.echo:
			_space_pressed = true
		elif not key_event.pressed:
			if not _space_used_for_pan:
				Game.submit_command("Pause", {"paused": Game.speed != 0})
			_space_pressed = false
			_space_used_for_pan = false
		get_viewport().set_input_as_handled()
		return
	if not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_ESCAPE:
			if _active_tool != "select":
				_set_tool("select")
			elif _remove_dialog.visible:
				_remove_dialog.hide()
		KEY_DELETE:
			_confirm_remove_selected()
		KEY_1:
			Game.submit_command("SetSpeed", {"speed": 1})
		KEY_2:
			Game.submit_command("SetSpeed", {"speed": 2})
		KEY_3:
			Game.submit_command("SetSpeed", {"speed": 4})
		KEY_4:
			Game.submit_command("SetSpeed", {"speed": 8})
		KEY_F:
			_fit_selection()
		KEY_HOME:
			_fit_building()
		KEY_V:
			_cycle_analysis_mode()
	get_viewport().set_input_as_handled()


func _state_label(state: String) -> String:
	var labels := {
		"Constructing": "工事中", "BlockedAccess": "接続待ち", "Vacant": "空室",
		"Operating": "営業中", "Closing": "処理中", "Closed": "休業中",
	}
	return str(labels.get(state, state))


func _reason_label(reason_code: String) -> String:
	var labels := {
		"OUT_OF_BOUNDS": "建設可能な範囲外です", "NO_SUPPORT": "支持床がありません",
		"ROOF_ONLY": "屋上（上に床の無い地上階）にだけ置けます", "ROOF_FACILITY_BELOW": "下に屋上施設があるため床を建てられません",
		"UNDERGROUND_ONLY": "地下（B1〜B5）にだけ置けます", "LOT_EDGE_ONLY": "区画の左端か右端に接するように置いてください",
		"OCCUPIED": "別の構造物があります", "DEPENDENT_STRUCTURE": "他の構造物が参照しています",
		"WOULD_ISOLATE": "接続中の施設や人物が孤立します", "INSUFFICIENT_FUNDS": "資金が足りません",
		"RANK_LOCKED": "ランク条件を満たしていません", "WARN_ACCESS_MISSING": "交通接続がありません",
		"UNKNOWN_FACILITY": "施設定義が見つかりません", "CONTRACT_ACTIVE": "賃貸契約の解約確認が必要です",
		"ALREADY_CLOSED": "施設はすでに閉鎖されています", "INVALID_FACILITY_STATE": "この状態では施設を操作できません",
		"ACCESS_MISSING": "交通接続がないため再開できません", "ALREADY_CLOSING": "すでに処理中です",
		"ACTIVE_PASSENGERS": "乗客が降りるまで撤去できません", "NOT_FOUND": "対象が見つかりません",
		"SHAFT_EXTENDING": "シャフト工事中または設定変更中です", "INVALID_EXTENSION": "延長先は現在の範囲の外側に指定してください",
		"INVALID_STOP": "停止階の設定が不正です", "STALE_REVISION": "状態が更新されました。操作をやり直してください",
		"SAVE_NOT_FOUND": "保存データがありません", "SAVE_PARSE_FAILED": "保存データを読み取れません",
		"NO_ACTIVE_GAME": "保存できるゲームがありません",
		"EVENT_CHOICE_UNAVAILABLE": "このイベントの選択期限が過ぎています", "EVENT_CHOICE_INVALID": "選択肢の定義が不正です",
		"CHALLENGE_NOT_ACTIVE": "交通チャレンジ中ではありません", "CHALLENGE_TRIAL_RUNNING": "現在のトレースが完了するまでお待ちください",
		"CHALLENGE_BASELINE_REQUIRED": "基準トレースを先に完了してください",
		"EMPLOYMENT_TUTORIAL_UNAVAILABLE": "出勤チュートリアルを開始できない状態です",
		"EMPLOYMENT_TUTORIAL_NOT_ACTIVE": "出勤チュートリアル中ではありません",
		"EMPLOYMENT_TUTORIAL_SETUP_CONTRACT_FAILED": "出勤チュートリアルの契約を設定できませんでした",
		"CHALLENGE_TRIAL_NOT_READY": "トレースを開始できる状態ではありません", "CHALLENGE_CHECKPOINT_MISSING": "復帰用チェックポイントがありません",
	}
	return str(labels.get(reason_code, reason_code))


## --- First-play UX (guide panel, build bar, cursor floor, site framing) ---------------------------

func _toggle_advanced_tools() -> void:
	_advanced_tools.visible = not _advanced_tools.visible
	_advanced_toggle.text = Locale.translate_text("詳細ツール ▾" if _advanced_tools.visible else "詳細ツール ▸")
	_update_stage_panels()


func _refresh_guide() -> void:
	if not is_instance_valid(_guide_panel) or Game.sim == null:
		return
	var progress := Game.tutorial_progress()
	var enabled := bool(progress.get("enabled", false))
	_guide_panel.visible = enabled
	if not enabled:
		if is_instance_valid(_hint_panel):
			_hint_panel.visible = false
		return
	_update_tutorial_world_steps(progress)
	_guide_panel.refresh(TUTORIAL_STEPS, Game.tutorial_progress())
	if is_instance_valid(_hint_panel):
		_hint_panel.visible = not _guide_panel.current_hints.is_empty()
		_hint_panel.show_hints(_guide_panel.current_hints)


## "やってみる": prepare the tool, floor and camera for the current step. Completion is still judged
## by world state, so the player may solve the step any other valid way.
func _on_guide_try(step_id: String) -> void:
	match step_id:
		"T01":
			_on_build_pick("floor", "floor")
			_build_bar.highlight("floor", "floor", "basic")
			_floor_selector.set_value_no_signal(2)
			_focus_floor(2)
			_status_label.text = "2Fの空いている所を左ドラッグしてください（16マス以上）。"
		"T02":
			_on_build_pick("facility", "office")
			_build_bar.highlight("facility", "office", "office")
			_floor_selector.set_value_no_signal(2)
			_focus_floor(2)
			_status_label.text = "2Fの床の上をクリックしてオフィスを置きます。"
		"T03":
			_on_build_pick("transport", "stairs")
			_build_bar.highlight("transport", "stairs", "basic")
			_floor_selector.set_value_no_signal(1)
			_focus_floor(1)
			_status_label.text = "1Fの床の上をクリックして階段を置き、2Fとつなぎます。"
		"T04", "T06":
			_open_tutorial()
			if Game.speed == 0:
				Game.submit_command("SetSpeed", {"speed": 1})
		"T05":
			_open_management_tab(3)
		"T07":
			_build_bar.highlight("", "", "food")
			_status_label.text = "飲食カテゴリから店を選んで、床の上に置いてください。"
		"T08":
			_open_dashboard(0)
		"T09":
			_save_game()


func _on_guide_skip(step_id: String) -> void:
	if not step_id.is_empty():
		Game.skip_tutorial_step(step_id)
	_refresh_guide()


func _on_guide_finish() -> void:
	Game.skip_tutorial()
	_refresh_guide()


func _on_build_pick(kind: String, id: String) -> void:
	match kind:
		"floor":
			_set_tool("floor")
			_status_label.text = "建てたい階で左ドラッグすると床ができます。右クリックで取消。"
		"facility":
			_select_facility_card(id)
			_set_tool("facility")
			var definition: Dictionary = Game.sim.definitions.get(id, {})
			_status_label.text = _format_localized("%s: 床の上をクリックして配置します。右クリックで取消。", [str(definition.get("name", id))])
		"transport":
			_selected_transport_id = id
			var index := _transport_ids.find(id)
			if index >= 0:
				_transport_option.select(index)
			_activate_transport_tool()
			_status_label.text = "下の階の床の上をクリックすると、上の階とつながります。"


## Placement follows the floor under the cursor instead of a separate floor selector.
func _follow_cursor_floor(screen_position: Vector2) -> void:
	if Game.sim == null:
		return
	var world_y := (screen_position.y - _camera_offset.y) / _camera_zoom
	var level_offset := int(floor((_world_view.size.y - _world_ground_height() - world_y) / _world_floor_step()))
	var max_index: int = Game.sim.floor_index(Game.sim.max_floor)
	var min_index: int = Game.sim.floor_index(Game.sim.min_floor)
	level_offset = clampi(level_offset, min_index, max_index)
	var floor_number: int = Game.sim.floor_from_index(level_offset)
	if int(_floor_selector.value) != floor_number:
		_floor_selector.set_value_no_signal(floor_number)


func _focus_floor(floor_number: int) -> void:
	if Game.sim == null or not is_instance_valid(_world_view):
		return
	var center_x := _world_view.size.x / 2.0
	var line := _floor_base_line(floor_number)
	var bounds := Rect2(Vector2(center_x - 18.0 * 24.0, line - _world_floor_step() * 3.0), Vector2(36.0 * 24.0, _world_floor_step() * 4.0 + 40.0))
	_fit_camera_to_rect(bounds)


## Frame the starting lot (1F floor and a few storeys above) so a new player sees where to build.
func _fit_initial_site() -> void:
	await get_tree().process_frame
	if Game.sim == null or not is_instance_valid(_world_view) or _world_view.size.x <= 0.0:
		return
	var center_x := _world_view.size.x / 2.0
	var ground := _floor_base_line(1)
	var step := _world_floor_step()
	# Frame the built tower (at least 5 storeys above ground) so it fills the view, like the mockup.
	var first := 32 - 8
	var last := 32 + 7
	var top_index := 4
	var bottom_index := 0
	for floor_number in Game.sim.floors:
		var row: Array = Game.sim.floors[floor_number]
		for cell in row.size():
			if int(row[cell]) != 0:
				first = mini(first, cell)
				last = maxi(last, cell)
				top_index = maxi(top_index, Game.sim.floor_index(int(floor_number)))
				bottom_index = mini(bottom_index, Game.sim.floor_index(int(floor_number)))
	var left := center_x + float(first - 32 - 1) * 24.0
	var right := center_x + float(last - 32 + 2) * 24.0
	var top := ground - float(top_index + 1) * step - step * 0.6
	var bottom := ground - float(bottom_index) * step + _world_ground_height() * 0.6
	_fit_camera_to_rect(Rect2(Vector2(left, top), Vector2(right - left, bottom - top)))


## Background: sky gradient and a distant skyline in screen space (decoration only, no game data).
func _draw_sky_and_city(area: Vector2, daylight: float, horizon_y: float) -> void:
	var top := Color("#0b1426").lerp(Color("#5d8fc9"), daylight)
	var bottom := Color("#26304d").lerp(UiTheme.ACCENT_DARK, daylight)
	_draw_target.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(area.x, 0), Vector2(area.x, area.y), Vector2(0, area.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	var far := Color("#1a2540").lerp(Color("#a9bfd6"), daylight).lerp(bottom, 0.45)
	var near := Color("#141d33").lerp(Color("#8ea7c2"), daylight).lerp(bottom, 0.25)
	var lit := Color(1.0, 0.82, 0.5, 0.75 * (1.0 - daylight))
	for layer in 2:
		var color := far if layer == 0 else near
		var x := -40.0 + float(layer) * 23.0
		var index := 0
		while x < area.x + 40.0:
			var seed := (index * 2654435761 + layer * 40503) % 1000
			var w := 34.0 + float(seed % 5) * 12.0
			var h := (36.0 + float(seed % 9) * 12.0) * (0.75 if layer == 0 else 1.0) * clampf(_camera_zoom, 0.5, 1.5)
			var rect := Rect2(Vector2(x, horizon_y - h), Vector2(w, h))
			_draw_target.draw_rect(rect, color)
			if lit.a > 0.05 and layer == 1:
				var wy := rect.position.y + 8.0
				while wy < horizon_y - 8.0:
					var wx := rect.position.x + 5.0
					while wx < rect.end.x - 6.0:
						if (int(wx) + int(wy) + seed) % 3 != 0:
							_draw_target.draw_rect(Rect2(Vector2(wx, wy), Vector2(4, 5)), lit)
						wx += 10.0
					wy += 12.0
			x += w + 6.0 + float(seed % 4) * 8.0
			index += 1


## Ground, street, the buildable lot grid and floor numbers, in world coordinates.
func _draw_site(center_x: float, ground_y: float, daylight: float) -> void:
	var sim = Game.sim
	var span := 6000.0
	var lot_left := center_x - float(sim.width) * 12.0
	var lot_width := float(sim.width) * 24.0
	var sidewalk := Color("#2b3442").lerp(Color("#c3ccd5"), daylight)
	var road := Color("#1c222c").lerp(Color("#59616e"), daylight)
	var earth := Color("#171b22").lerp(Color("#6f6656"), daylight)
	var below := float(maxi(0, -sim.floor_index(sim.min_floor))) * _world_floor_step() + 240.0
	_draw_target.draw_rect(Rect2(Vector2(center_x - span, ground_y), Vector2(span * 2.0, below)), earth)
	_draw_target.draw_rect(Rect2(Vector2(center_x - span, ground_y), Vector2(span * 2.0, 12.0)), sidewalk)
	_draw_target.draw_rect(Rect2(Vector2(center_x - span, ground_y + 12.0), Vector2(span * 2.0, 36.0)), road)
	var dash := center_x - span
	while dash < center_x + span:
		_draw_target.draw_rect(Rect2(Vector2(dash, ground_y + 29.0), Vector2(18.0, 2.0)), Color(1, 1, 1, 0.45))
		dash += 40.0
	# Buildable lot: faint storey lines from the lowest to the highest allowed floor.
	var top_line := _floor_base_line(sim.max_floor) - _world_floor_step()
	var bottom_line := _floor_base_line(sim.min_floor)
	var grid := Color(1, 1, 1, 0.10 + 0.06 * daylight)
	# The lot grid is a build aid: shown only while a build tool is active, so the sky stays clean otherwise.
	var building_tool := _active_tool != "select"
	if building_tool:
		_draw_target.draw_rect(Rect2(Vector2(lot_left, top_line), Vector2(lot_width, bottom_line - top_line)), Color(1, 1, 1, 0.03))
	for floor_number in range(sim.min_floor, sim.max_floor + 1):
		if not building_tool:
			break
		if floor_number == 0:
			continue
		var line := _floor_base_line(floor_number)
		_draw_target.draw_line(Vector2(lot_left, line), Vector2(lot_left + lot_width, line), grid, 1.0)
	if building_tool:
		_draw_target.draw_rect(Rect2(Vector2(lot_left, top_line), Vector2(lot_width, bottom_line - top_line)), Color(1, 1, 1, 0.22), false, 1.0)
	# While a build tool is active, highlight the storey under the cursor (where the click will build).
	if _active_tool != "select" and is_instance_valid(_floor_selector):
		var target := int(_floor_selector.value)
		if target != 0 and target >= sim.min_floor and target <= sim.max_floor:
			var target_line := _floor_base_line(target)
			_draw_target.draw_rect(Rect2(Vector2(lot_left, target_line - _world_floor_step()), Vector2(lot_width, _world_floor_step())), Color(0.26, 0.73, 0.91, 0.14))
			_draw_target.draw_rect(Rect2(Vector2(lot_left, target_line - _world_floor_step()), Vector2(lot_width, _world_floor_step())), Color(0.5, 0.85, 1.0, 0.55), false, 2.0)


## Storey numbers pinned to the left edge of the view so they stay readable at any pan/zoom.
## Header cash: full digits up to 1 billion yen, then a compact unit (¥94.0億 / ¥9.40B) so the bar never wraps.
func _header_yen(value: int) -> String:
	if absi(value) < 1_000_000_000:
		return "¥%s" % _format_yen(value)
	if Locale.active_locale == "ja":
		return "¥%.1f億" % (float(value) / 100_000_000.0)
	return "¥%.2fB" % (float(value) / 1_000_000_000.0)


func _draw_floor_labels() -> void:
	var sim = Game.sim
	_draw_target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var target := int(_floor_selector.value) if _active_tool != "select" and is_instance_valid(_floor_selector) else 0
	# When storeys are shorter than a chip, label every 2nd/5th/10th storey counted from 1F (plus the build target).
	var storey_px := _world_floor_step() * _camera_zoom
	var stride := 1
	for candidate in [1, 2, 5, 10]:
		stride = candidate
		if storey_px * float(candidate) >= 28.0:
			break
	for floor_number in range(sim.min_floor, sim.max_floor + 1):
		if floor_number == 0:
			continue
		if stride > 1 and posmod(sim.floor_index(floor_number) - sim.floor_index(1), stride) != 0 and floor_number != target:
			continue
		var y := (_floor_base_line(floor_number) - _world_floor_step() * 0.5) * _camera_zoom + _camera_offset.y
		if y < 12.0 or y > _world_view.size.y - 4.0:
			continue
		var label := "%dF" % floor_number if floor_number > 0 else "B%d" % -floor_number
		var chip := Rect2(Vector2(6.0, y - 13.0), Vector2(44.0, 26.0))
		var active := floor_number == target
		_draw_target.draw_rect(chip, Color("#42b9e8") if active else UiTheme.PANEL_GLASS)
		_draw_target.draw_string(ThemeDB.fallback_font, Vector2(6.0, y + 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 16, Color.WHITE)


func _logo_block() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(Icons.new("skyline", UiTheme.GOLD, 40.0))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -4)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Label.new()
	title.text = "VERTICAL CITY SIM"
	title.add_theme_font_override("font", load("res://src/ui/title_screen.gd").serif_font())
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#F4D58D"))
	stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = Locale.translate_text("タワー経営シミュレーション")
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color("#C9D8E6"))
	stack.add_child(subtitle)
	row.add_child(stack)
	return row


## World overlay for the current guide step: highlighted target cells, a callout bubble and, for
## drag steps, an animated arrow along the drag path. Drawn in screen space for crisp text.
func _draw_guide_callout() -> void:
	if not is_instance_valid(_guide_panel) or not _guide_panel.visible:
		return
	var callout: Dictionary = _guide_panel.current_callout
	if callout.is_empty() or Game.sim == null:
		return
	_draw_target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var center_x := _world_view.size.x / 2.0
	var floor_number := int(callout.floor)
	var line := _floor_base_line(floor_number)
	var to_screen := func(world: Vector2) -> Vector2: return world * _camera_zoom + _camera_offset
	var left_world := center_x + (float(callout.from) - 32.0) * 24.0
	var right_world := center_x + (float(callout.to) - 32.0 + 1.0) * 24.0
	var top_left: Vector2 = to_screen.call(Vector2(left_world, line - _world_floor_step()))
	var bottom_right: Vector2 = to_screen.call(Vector2(right_world, line))
	var band := Rect2(top_left, bottom_right - top_left)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	_draw_target.draw_rect(band, Color(0.26, 0.73, 0.91, 0.16 + 0.1 * pulse))
	var cell_w := 24.0 * _camera_zoom
	var x := band.position.x + cell_w
	while x < band.end.x - 1.0:
		_draw_target.draw_line(Vector2(x, band.position.y + 4.0), Vector2(x, band.end.y - 4.0), Color(0.6, 0.9, 1.0, 0.25), 1.0)
		x += cell_w
	_draw_dashed_rect(band, Color(0.62, 0.92, 1.0, 0.9), 2.0)
	var bubble_text := Locale.translate_text(str(callout.text))
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	var bubble_size := Vector2(text_size.x + 64.0, 46.0)
	var arrow_top := band.position.y - 18.0 - 46.0 * 0.0
	var bubble_pos := Vector2(band.get_center().x - bubble_size.x / 2.0, band.position.y - bubble_size.y - 46.0)
	bubble_pos.x = clampf(bubble_pos.x, 56.0, _world_view.size.x - bubble_size.x - 8.0)
	bubble_pos.y = maxf(bubble_pos.y, 6.0)
	if bool(callout.get("drag", false)):
		var start := Vector2(band.position.x + cell_w * 0.5, band.get_center().y)
		var finish := Vector2(band.end.x - cell_w * 0.5, band.get_center().y)
		var control := Vector2((start.x + finish.x) / 2.0, band.position.y - 40.0)
		var points := PackedVector2Array()
		for i in 25:
			var tt := i / 24.0
			points.append(start.lerp(control, tt).lerp(control.lerp(finish, tt), tt))
		_draw_target.draw_polyline(points, Color("#F2C96B"), 3.0, true)
		var tail := points[points.size() - 2]
		var direction := (finish - tail).normalized()
		var normal := Vector2(-direction.y, direction.x)
		_draw_target.draw_colored_polygon(PackedVector2Array([finish + direction * 4.0, finish - direction * 12.0 + normal * 7.0, finish - direction * 12.0 - normal * 7.0]), Color("#F2C96B"))
		_draw_target.draw_circle(start, 7.0, Color("#F2C96B"))
		_draw_target.draw_circle(start, 4.0, Color("#fff6dc"))
		var phase := fmod(Time.get_ticks_msec() / 1400.0, 1.0)
		var moving: Vector2 = start.lerp(control, phase).lerp(control.lerp(finish, phase), phase)
		_draw_target.draw_circle(moving, 6.0, Color(1, 1, 1, 0.9))
	else:
		var target := Vector2(band.get_center().x, band.position.y - 4.0)
		_draw_target.draw_colored_polygon(PackedVector2Array([target, target + Vector2(-9, -14 - 6 * pulse), target + Vector2(9, -14 - 6 * pulse)]), Color("#F2C96B"))
	var bubble := Rect2(bubble_pos, bubble_size)
	var bubble_style := UiTheme.box(UiTheme.PANEL_GLASS, Color("#F2C96B"), 12, 2, 0)
	bubble_style.shadow_color = Color(1.0, 0.8, 0.35, 0.3)
	bubble_style.shadow_size = 6
	_draw_target.draw_style_box(bubble_style, bubble)
	var tip := Vector2(clampf(band.get_center().x, bubble.position.x + 16.0, bubble.end.x - 16.0), bubble.end.y)
	_draw_target.draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -1), tip + Vector2(9, -1), tip + Vector2(0, 11)]), Color("#F2C96B"))
	Icons.paint(_world_view, "mouse", Rect2(bubble.position + Vector2(12, 9), Vector2(28, 28)), Color.WHITE, 2.0)
	_draw_target.draw_string(font, bubble.position + Vector2(48, 30), bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _draw_dashed_rect(rect: Rect2, color: Color, width: float) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var direction := (b - a) / maxf(length, 0.001)
		var d := 0.0
		while d < length:
			_draw_target.draw_line(a + direction * d, a + direction * minf(d + 8.0, length), color, width)
			d += 14.0


## Small glyph for the side-panel toggles: a panel outline with the left or right column filled.
func _panel_toggle_icon(side: String) -> Control:
	var glyph := Control.new()
	glyph.custom_minimum_size = Vector2(40, 40)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.draw.connect(func() -> void:
		var frame := Rect2(Vector2(10, 11), Vector2(20, 18))
		glyph.draw_rect(frame, UiTheme.ACCENT_DARK, false, 2.0)
		var column := Rect2(frame.position, Vector2(7, 18)) if side == "left" else Rect2(Vector2(frame.end.x - 7, frame.position.y), Vector2(7, 18))
		glyph.draw_rect(column, UiTheme.ACCENT_DARK))
	return glyph


## Mockup screens layered over the world view: management dashboard and the daily report.
## Both are read-only views of Game.sim; the EV panel lives in the right column.
func _build_overlay_panels() -> void:
	_dashboard = load("res://src/ui/dashboard_panel.gd").new()
	_dashboard.visible = false
	_dashboard.open_details.connect(_open_management_tab)
	_dashboard.open_report.connect(func(day: int) -> void:
		_dashboard.hide()
		_show_daily_report(day))
	_dashboard.open_traffic.connect(func() -> void:
		_dashboard.hide()
		_show_ev_panel())
	_dashboard.pick_build.connect(func(kind: String, id: String) -> void:
		_dashboard.hide()
		var definition: Dictionary = Game.sim.definitions.get(id, {})
		_build_bar.highlight(kind, id, str(definition.get("category", "basic")))
		_on_build_pick(kind, id))
	_game_root.add_child(_dashboard)
	_daily_report = load("res://src/ui/daily_report_panel.gd").new()
	_daily_report.visible = false
	_daily_report.open_events.connect(func() -> void: _open_management_tab(5))
	_daily_report.open_traffic.connect(func() -> void:
		_daily_report.hide()
		_show_ev_panel())
	_game_root.add_child(_daily_report)
	_event_cg = load("res://src/ui/event_cg_popup.gd").new()
	_game_root.add_child(_event_cg)
	_event_button = Button.new()
	_event_button.visible = false
	_event_button.custom_minimum_size = Vector2(0, 36)
	_event_button.add_theme_color_override("font_color", Color("#1c2230"))
	_event_button.add_theme_stylebox_override("normal", UiTheme.box(Color("#F2C96B"), Color("#fff1c4"), 18, 1, 8))
	_event_button.add_theme_stylebox_override("hover", UiTheme.box(Color("#ffd98a"), Color.WHITE, 18, 1, 8))
	_event_button.anchor_left = 0.5
	_event_button.anchor_right = 0.5
	_event_button.anchor_top = 1.0
	_event_button.anchor_bottom = 1.0
	_event_button.offset_top = -48.0
	_event_button.offset_bottom = -12.0
	_event_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_event_button.pressed.connect(func() -> void:
		_event_cg.open_pending()
		_update_event_button())
	_stage.add_child(_event_button)
	_event_cg.available.connect(func(_title: String) -> void: _update_event_button())
	_world_view.resized.connect(_layout_overlays)
	_world_view.visibility_changed.connect(_layout_overlays)


## Mockup placement: the dashboard spans the world view and the right column, the daily report sits
## over the left column. Both stay between the header and the build bar.
func _layout_overlays() -> void:
	if not is_instance_valid(_dashboard) or not is_instance_valid(_world_view):
		return
	var world := _world_view.get_global_rect()
	_overlay_layout_rect = world
	var screen := _game_root.get_global_rect()
	var top := world.position.y + 8.0
	var height := world.size.y - 16.0
	if height < 360.0:  # tiny world view at high UI scale: also cover the build bar while open
		height = screen.end.y - top - 8.0
	# On narrow screens (high UI scale) the dashboard also covers the left column instead of overflowing.
	var dashboard_left := minf(world.position.x + 8.0, screen.end.x - _dashboard.get_combined_minimum_size().x - 8.0)
	dashboard_left = maxf(8.0, dashboard_left)
	_dashboard.position = Vector2(dashboard_left, top)
	_dashboard.size = Vector2(screen.end.x - dashboard_left - 8.0, height)
	var report_width := minf(620.0, screen.size.x - 16.0)
	_daily_report.position = Vector2(8.0, top)
	_daily_report.size = Vector2(report_width, height)
	_overlay_sizes = [_dashboard.size, Vector2(report_width, height)]


func _open_dashboard(tab_index: int = 0) -> void:
	if not is_instance_valid(_dashboard):
		return
	_layout_overlays()
	_dashboard.visible = true
	_dashboard.show_tab(tab_index)
	if tab_index == 0:
		Game.mark_tutorial_step("T08")
	_refresh_tutorial()


func _toggle_ev_panel() -> void:
	if is_instance_valid(_ev_panel) and _ev_panel.visible:
		_ev_panel.hide()
		_redraw_world()
		return
	_show_ev_panel()


func _show_ev_panel() -> void:
	if not is_instance_valid(_ev_panel):
		return
	_ev_panel.visible = true
	_ev_panel.select_shaft(_ev_panel.selected_shaft_id)
	if Game.sim.shafts.is_empty():
		_status_label.text = "管理できるEVがありません。「増設を検討」からEVを建設してください。"
	_redraw_world()


func _open_elevator_details(shaft_id: int) -> void:
	_bind_shafts()
	for index in _shaft_selector.item_count:
		if int(_shaft_selector.get_item_metadata(index)) == shaft_id:
			_shaft_selector.select(index)
			_refresh_elevator_editor()
			break
	_open_elevator_editor()


func _show_daily_report(day: int) -> void:
	_layout_overlays()
	if is_instance_valid(_daily_report):
		_daily_report.show_day(day)
		_layout_overlays.call_deferred()


## Called from _refresh. Pops the daily report once per newly closed day (compares the last closed day,
## because sim.reports is capped at 30). A load or new world only records the current day.
func _refresh_overlay_panels() -> void:
	var sim = Game.sim
	if is_instance_valid(_event_cg):
		_event_cg.refresh()
	_update_stage_panels()
	if is_instance_valid(_assistant_panel):
		_assistant_panel.visible = not _assistant_hidden and not (is_instance_valid(_right_panel_scroll) and _right_panel_scroll.visible)
		if _assistant_panel.visible:
			_assistant_panel.refresh()
	if is_instance_valid(_facility_card):
		var wanted := _selected_facility_id if sim.facilities.has(_selected_facility_id) else 0
		if wanted != _facility_card.facility_id or _facility_card.visible != (wanted > 0):
			_facility_card.show_facility(wanted)
		else:
			_facility_card.refresh()
	if is_instance_valid(_ev_panel) and _ev_panel.visible and Time.get_ticks_msec() - _ev_refresh_ms >= 250:
		_ev_refresh_ms = Time.get_ticks_msec()
		_ev_panel.refresh()
	if is_instance_valid(_dashboard) and _dashboard.visible:
		_dashboard.refresh()
	# Autowrapped labels report a huge minimum height before their first layout, which grows the panel;
	# re-apply the target size until it sticks.
	if (_dashboard.visible or _daily_report.visible) and (_world_view.get_global_rect() != _overlay_layout_rect or _dashboard.size != _overlay_sizes[0] or _daily_report.size != _overlay_sizes[1]):
		_layout_overlays()
	var last_day := 0 if sim.reports.is_empty() else int(sim.reports[-1].day)
	if _last_report_day < 0:
		_last_report_day = last_day
		return
	if last_day > _last_report_day:
		_last_report_day = last_day
		_show_daily_report(last_day)


## Highlights the shaft selected in the EV panel, its stops and the people waiting on each floor.
func _draw_ev_overlay() -> void:
	if not is_instance_valid(_ev_panel) or not _ev_panel.visible or Game.sim == null:
		return
	var shaft_id: int = _ev_panel.selected_shaft_id
	if not Game.sim.shafts.has(shaft_id):
		return
	var shaft: Dictionary = Game.sim.shafts[shaft_id]
	_draw_target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var center_x := _world_view.size.x / 2.0
	var to_screen := func(world: Vector2) -> Vector2: return world * _camera_zoom + _camera_offset
	var left := center_x + (float(shaft.x) - 32.0) * 24.0
	var top_left: Vector2 = to_screen.call(Vector2(left - 4.0, _floor_base_line(int(shaft.top)) - _world_floor_step() + 4.0))
	var bottom_right: Vector2 = to_screen.call(Vector2(left + 52.0, _floor_base_line(int(shaft.bottom)) - 1.0))
	var column := Rect2(top_left, bottom_right - top_left)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 300.0)
	_draw_target.draw_rect(column, Color(0.26, 0.73, 0.91, 0.1 + 0.06 * pulse))
	_draw_target.draw_rect(column.grow(2.0), Color(0.5, 0.9, 1.0, 0.35 + 0.3 * pulse), false, 3.0)
	var font := ThemeDB.fallback_font
	var ids: Array = Game.sim.shafts.keys()
	ids.sort()
	var tag := "EV-%d" % (ids.find(shaft_id) + 1)
	var tag_rect := Rect2(Vector2(column.get_center().x - 34.0, column.position.y - 30.0), Vector2(68, 26))
	_draw_target.draw_style_box(UiTheme.box(Color("#0f3a52"), Color("#80D9FF"), 6, 2, 0), tag_rect)
	_draw_target.draw_string(font, tag_rect.position + Vector2(0, 19), tag, HORIZONTAL_ALIGNMENT_CENTER, tag_rect.size.x, 15, Color.WHITE)
	var stats: Dictionary = Game.sim.transport.shaft_stats(shaft_id)
	var per_floor: Dictionary = stats.get("perFloor", {})
	var stops: Array = _ev_panel.draft_stops
	for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
		if floor_number == 0:
			continue
		var mid: Vector2 = to_screen.call(Vector2(left + 24.0, _floor_base_line(floor_number) - _world_floor_step() * 0.5))
		if stops.has(floor_number):
			_draw_target.draw_circle(Vector2(column.end.x + 10.0, mid.y), 6.0, Color("#80D9FF"))
			_draw_target.draw_circle(Vector2(column.end.x + 10.0, mid.y), 3.0, Color.WHITE)
		else:
			_draw_target.draw_line(Vector2(column.end.x + 5.0, mid.y), Vector2(column.end.x + 15.0, mid.y), Color(1, 1, 1, 0.35), 2.0)
		var queue: Dictionary = per_floor.get(floor_number, {})
		var waiting := int(queue.get("up", 0)) + int(queue.get("down", 0))
		if waiting <= 0:
			continue
		var text := Locale.translate_text("待ち %d人") % waiting
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 36.0
		var bubble := Rect2(Vector2(column.position.x - width - 10.0, mid.y - 14.0), Vector2(width, 28))
		var heavy := waiting >= int(shaft.capacity)
		var border := UiTheme.DANGER if heavy else Color("#F2C96B")
		_draw_target.draw_style_box(UiTheme.box(UiTheme.PANEL_GLASS, border, 8, 2, 0), bubble)
		_draw_target.draw_colored_polygon(PackedVector2Array([Vector2(bubble.end.x, mid.y - 6.0), Vector2(bubble.end.x + 8.0, mid.y), Vector2(bubble.end.x, mid.y + 6.0)]), border)
		Icons.paint(_world_view, "people", Rect2(bubble.position + Vector2(6, 5), Vector2(18, 18)), border, 1.5)
		_draw_target.draw_string(font, bubble.position + Vector2(28, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# ---------------------------------------------------------------- full-width stage (GAMEPLAY_UI_REDESIGN_V09)

## Floats a side column over the world view instead of reserving screen width for it.
func _float_panel(panel: ScrollContainer, left_side: bool, width: float) -> void:
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_top = 8.0
	panel.offset_bottom = -8.0
	if left_side:
		panel.anchor_left = 0.0
		panel.anchor_right = 0.0
		panel.offset_left = 60.0
		panel.offset_right = 60.0 + width
	else:
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.offset_left = -width - 8.0
		panel.offset_right = -8.0


## Slim line between the world and the build bar: active tool with how to confirm/cancel, then the latest
## status message. It is always visible, so the player can tell what a click will do.
func _build_status_strip() -> Control:
	var strip := PanelContainer.new()
	var style := UiTheme.box(Color(1, 1, 1, 0.82), Color(UiTheme.BORDER, 0.9), 0, 1, 4)
	style.border_width_left = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	style.content_margin_left = 12
	style.content_margin_right = 12
	strip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	strip.add_child(row)
	row.add_child(_tool_label)
	row.add_child(_status_label)
	row.add_child(_simulation_delay_label)
	_simulation_delay_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return strip


func _rail_button(icon: String, title: String, help: String, callback: Callable) -> Button:
	var button := Button.new()
	# 40 px rail buttons; build / traffic / revenue live in the bottom menu, so the rail holds only tools and
	# views (8 buttons fit the stage even while the build panel is open at 720 px).
	button.custom_minimum_size = Vector2(40, 40)
	button.tooltip_text = Locale.translate_text(title) + "\n" + Locale.translate_text(help)
	button.add_theme_stylebox_override("normal", UiTheme.pill(UiTheme.PANEL_GLASS, 14, 4.0))
	button.add_theme_stylebox_override("hover", UiTheme.pill(Color("#E3F3FC"), 14, 4.0))
	button.add_theme_stylebox_override("pressed", UiTheme.pill(UiTheme.HIGHLIGHT, 14, 4.0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(Icons.new(icon, UiTheme.ACCENT_DARK, 22.0))
	button.add_child(holder)
	button.pressed.connect(callback)
	_tool_rail.add_child(button)
	return button


## Small vertical icon rail on the left of the world (select / build / remove / camera / overlays).
func _build_tool_rail() -> void:
	_tool_rail = VBoxContainer.new()
	_tool_rail.add_theme_constant_override("separation", 5)
	_tool_rail.position = Vector2(8, 8)
	_stage.add_child(_tool_rail)
	_rail_button("mouse", "選択・調査", "施設・EV・床をクリックすると詳細を表示します（Esc）。", func() -> void: _set_tool("select"))
	_rail_button("power", "撤去", "選択中の施設・交通設備・床を撤去します。", func() -> void:
		if _selected_facility_id <= 0 and _selected_transport_instance_id <= 0 and _selected_floor_cell < 0:
			_status_label.text = Locale.translate_text("撤去する対象を先にクリックで選択してください。")
		else:
			_confirm_remove_selected())
	_rail_button("skyline", "全体表示", "ビル全体を画面に収めます（Home）。選択中はFで対象へ移動。", _fit_building)
	_rail_button("eye", "分析表示", "通常表示 → カテゴリ → 利用率 → 電力・給水 を切り替えます（V）。", _cycle_analysis_mode)
	_rail_button("gear", "設備表示", "電力・給水の供給状況を表示します。", func() -> void: _open_management_tab(1))
	_rail_button("question", "アシスタント", "アシスタントの表示・非表示を切り替えます。", func() -> void:
		_assistant_hidden = not _assistant_hidden
		_refresh_overlay_panels())
	_rail_button("book", "ヘルプ", "遊び方と操作方法を表示します。", _open_help)
	_rail_button("grid", "詳細ツール", "デバッグ・検証用の詳細ツールを開閉します。", _toggle_advanced_tools)
	# Top-right chip; the right column replaces it while something is selected.
	_assistant_panel.anchor_left = 1.0
	_assistant_panel.anchor_right = 1.0
	_assistant_panel.offset_left = -368.0
	_assistant_panel.offset_right = -8.0
	_assistant_panel.offset_top = 8.0
	_stage.add_child(_assistant_panel)
	_minimap = load("res://src/ui/minimap.gd").new()
	_minimap.main = self
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.anchor_top = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = -158.0
	_minimap.offset_right = -8.0
	_minimap.offset_top = -178.0
	_minimap.offset_bottom = -8.0
	_stage.add_child(_minimap)
	_stage.move_child(_left_panel_scroll, -1)
	_stage.move_child(_right_panel_scroll, -1)


## Side columns only appear when they have something to show.
func _update_stage_panels() -> void:
	if not is_instance_valid(_stage):
		return
	var guide_open := is_instance_valid(_guide_panel) and _guide_panel.visible
	_left_panel_scroll.visible = guide_open or _advanced_tools.visible
	var selection := _selected_facility_id > 0 or _selected_transport_instance_id > 0 or _selected_floor_cell >= 0
	_status_box.visible = selection
	# With the facility card open, the debug text is redundant; only the action buttons stay.
	_details_label.visible = not (Game.sim != null and Game.sim.facilities.has(_selected_facility_id))
	var wants_right := selection or _ev_panel.visible or _hint_panel.visible or _facility_card.visible
	_right_panel_scroll.visible = wants_right
	if is_instance_valid(_minimap):
		_minimap.visible = not wants_right



func _update_event_button() -> void:
	if not is_instance_valid(_event_button):
		return
	_event_button.visible = _event_cg.has_pending()
	if _event_button.visible:
		_event_button.text = "★ " + _format_localized("イベント: %s（クリックで見る）", [_event_cg.pending_title()])



func _cycle_analysis_mode() -> void:
	var index := ANALYSIS_MODES.find(analysis_mode)
	analysis_mode = ANALYSIS_MODES[(index + 1) % ANALYSIS_MODES.size()]
	_status_label.text = Locale.translate_text(str(ANALYSIS_LABELS[analysis_mode]))
	_redraw_world()



## Sub-windows draw no background of their own (they showed black behind ink text in the light theme):
## give each one a white panel behind its content.
func _add_window_backdrop(window: Window) -> void:
	var backdrop := Panel.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, Color(0, 0, 0, 0), 0, 0, 0))
	window.add_child(backdrop)



## Redraw policy: the dynamic overlay every time; the static layer (building, interiors, background, labels)
## only when something it shows changed: camera, view size, a 10-game-minute time bucket (sky and lights),
## facility set/state, floors (command revision), selection, tool, analysis view, weather or colour assist.
func _redraw_world() -> void:
	if not is_instance_valid(_world_view):
		return
	if is_instance_valid(_world_overlay):
		_world_overlay.queue_redraw()
	if is_instance_valid(_fx_overlay):
		_fx_overlay.queue_redraw()
	var sim = Game.sim
	var signature := ""
	if sim != null:
		signature = "%s|%s|%.4f|%s|%d|%d|%d|%d|%d|%d|%s|%s|%d|%s|%s" % [
			str(_camera_offset.round()), str(_world_view.size), _camera_zoom, str(_color_vision_assist),
			int(sim.time_ms / 600_000), int(sim.facility_epoch), int(sim.revision), _selected_facility_id,
			_selected_floor_cell, _selected_transport_instance_id, _active_tool, analysis_mode,
			int(_floor_selector.value) if is_instance_valid(_floor_selector) else 0,
			sim.event_system.weather(), str(_vc12_candidate_components_preview)]
	var art_mode := not _color_vision_assist and not _vc12_candidate_components_preview and _vc12_candidate_textures.is_empty()
	# Colour-assist / candidate previews draw everything in one pass, so they always redraw.
	if is_instance_valid(_static_viewport) and not art_mode:
		_static_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not art_mode or signature != _static_signature or signature.is_empty():
		_static_signature = signature
		if is_instance_valid(_static_canvas):
			_static_canvas.queue_redraw()
			if art_mode:
				_static_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_request_people_redraw(signature)


func _draw_world_overlay() -> void:
	var sim = Game.sim
	if sim == null or not is_instance_valid(_world_overlay):
		return
	var art_mode := not _color_vision_assist and not _vc12_candidate_components_preview and _vc12_candidate_textures.is_empty()
	if not art_mode:
		return
	_draw_target = _world_overlay
	var area := _world_view.size
	_world_renderer.render_dynamic(self, area.x / 2.0, area, 1.0 - _daylight_factor(int(sim.time_ms)))
	_draw_target = _static_canvas



## People redraw: every frame at close zoom; every third frame when figures are tiny (whole-tower view);
## while paused only when the view or the world changed.
func _request_people_redraw(signature: String) -> void:
	if not is_instance_valid(_people_overlay):
		return
	_people_frame += 1
	var tiny := _world_floor_step() * _camera_zoom * 30.0 / 64.0 < 0.45 * 30.0
	var changed := signature != _people_signature
	if changed or (Game.speed > 0 and (not tiny or _people_frame % 3 == 0)):
		_people_signature = signature
		_people_overlay.queue_redraw()


func _draw_people_overlay() -> void:
	var sim = Game.sim
	if sim == null or not (not _color_vision_assist and not _vc12_candidate_components_preview and _vc12_candidate_textures.is_empty()):
		return
	_world_renderer.render_people(self, _world_view.size.x / 2.0, 1.0 - _daylight_factor(int(sim.time_ms)))


func _draw_fx_overlay() -> void:
	var sim = Game.sim
	if sim == null or not (not _color_vision_assist and not _vc12_candidate_components_preview and _vc12_candidate_textures.is_empty()):
		return
	_draw_target = _fx_overlay
	_world_renderer.render_fx(self, _world_view.size.x / 2.0)
	_draw_target = _static_canvas



## Frame-time benchmark for builds (exported or editor): `--vcs-bench` after `--`. Loads the bundled demo
## and QA towers in memory (never writes a save), measures whole-tower paused / 1x / 8x and close-up 8x,
## prints the results and writes them to user://vcs_bench.txt, then quits.
func _run_frame_benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in 10:
		await get_tree().process_frame
	var lines: Array = ["build=%s debug=%s" % [Engine.get_version_info().string, str(OS.is_debug_build())]]
	for path in [DEMO_SAVE_PATH, "res://data/demo/qa_tall_tower_save.json"]:
		var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not document is Dictionary:
			lines.append("%s: load failed" % path)
			continue
		_clear_game_ui()
		_clear_title()
		_build_ui()
		Game.load_document(document)
		for i in 10:
			await get_tree().process_frame
		_on_world_replaced()
		_fit_building()
		for i in 10:
			await get_tree().process_frame
		var label := str(path).get_file().get_basename()
		for case in [["whole paused", 0, false], ["whole 1x", 1, false], ["whole 8x", 8, false], ["close 8x", 8, true]]:
			Game.set_speed(int(case[1]))
			if bool(case[2]):
				_camera_zoom = 2.6
				_redraw_world()
			var samples: Array = []
			var sim_total := 0
			_bench_refresh_usec = 0
			var game_ms_start := int(Game.sim.time_ms)
			var bench_start := Time.get_ticks_usec()
			var last := Time.get_ticks_usec()
			for i in 240:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				samples.append(now - last)
				sim_total += Game.last_frame_sim_usec
				last = now
			var refresh_total := _bench_refresh_usec
			# Effective speed: game seconds advanced per real second / 60 (1x = 60 game s per real s).
			var rate := float(int(Game.sim.time_ms) - game_ms_start) / 1000.0 / (float(Time.get_ticks_usec() - bench_start) / 1_000_000.0) / 60.0
			samples.sort()
			var total := 0
			for value in samples:
				total += int(value)
			lines.append("%s %s avg=%.2fms p95=%.2fms sim=%.2fms ui=%.2fms speed=%.1fx" % [label, str(case[0]), float(total) / samples.size() / 1000.0, float(samples[int(samples.size() * 0.95)]) / 1000.0, float(sim_total) / samples.size() / 1000.0, float(refresh_total) / samples.size() / 1000.0, rate])
		Game.set_speed(0)
	var report := "
".join(lines)
	print(report)
	var file := FileAccess.open("user://vcs_bench.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(report + "
")
		file.close()
	get_tree().quit()



func _resize_static_cache() -> void:
	if not is_instance_valid(_static_viewport):
		return
	var pixels := Vector2i(maxi(1, int(_world_view.size.x)), maxi(1, int(_world_view.size.y)))
	_static_viewport.size = pixels
	_static_canvas.size = _world_view.size
	_static_signature = ""
	_redraw_world()
