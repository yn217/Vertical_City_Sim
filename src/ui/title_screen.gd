extends Control
## Title screen (UI_DESIGN_SYSTEM "title": full-screen building background, logo, vertical menu).
## Text is drawn by Controls, never baked into images. Art files are prototype candidates.

const UiTheme := preload("res://src/ui/ui_theme.gd")

signal new_game_requested
signal continue_requested
signal settings_requested
signal exit_requested
signal help_requested
signal credits_requested

const BACKGROUND_PATH := "res://assets/ui/title/background.png"
const CHARACTER_PATH := "res://assets/characters/koharu_rikka/title_present.png"
const CHARACTER_FALLBACK := "res://assets/characters/koharu_rikka/standing_joy.png"

var message := ""
var continue_enabled := false
var continue_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _texture(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _build() -> void:
	var base := ColorRect.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.color = UiTheme.BACKGROUND
	add_child(base)
	var background := TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture = _texture(BACKGROUND_PATH)
	add_child(background)
	# Left-to-right shade keeps the menu readable over any background.
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.06, 0.12, 0.82))
	gradient.set_color(1, Color(0.03, 0.06, 0.12, 0.05))
	gradient.add_point(0.55, Color(0.03, 0.06, 0.12, 0.55))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(1, 0)
	shade.texture = gradient_texture
	add_child(shade)

	var character := TextureRect.new()
	character.anchor_left = 0.0
	character.anchor_right = 0.34
	character.anchor_top = 0.08
	character.anchor_bottom = 1.0
	character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var character_texture := _texture(CHARACTER_PATH)
	character.texture = character_texture if character_texture != null else _texture(CHARACTER_FALLBACK)
	character.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(character)

	var column := VBoxContainer.new()
	column.anchor_left = 0.30
	column.anchor_right = 0.72
	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	add_child(column)

	var logo := Label.new()
	logo.text = "VERTICAL CITY"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 56)
	logo.add_theme_color_override("font_color", UiTheme.GOLD)
	logo.add_theme_color_override("font_outline_color", Color("#2a1d08"))
	logo.add_theme_constant_override("outline_size", 8)
	logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	logo.add_theme_constant_override("shadow_offset_y", 4)
	column.add_child(logo)
	var subtitle := Label.new()
	subtitle.text = Locale.translate_text("バーティカルシティ ― タワー経営シミュレーション")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", UiTheme.TEXT)
	subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	subtitle.add_theme_constant_override("outline_size", 4)
	column.add_child(subtitle)
	var tagline := Label.new()
	tagline.text = Locale.translate_text("一本のビルに、ひとつの都市を。")
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 18)
	tagline.add_theme_color_override("font_color", Color("#dbe8f5"))
	tagline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tagline.add_theme_constant_override("outline_size", 4)
	column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)
	if not message.is_empty():
		var message_label := Label.new()
		message_label.text = message
		message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		message_label.add_theme_font_size_override("font_size", 15)
		message_label.add_theme_color_override("font_color", UiTheme.WARNING)
		column.add_child(message_label)

	_menu_button(column, "新しいゲーム", "はじめから建設を始める", new_game_requested, true)
	continue_button = _menu_button(column, "続きから", "最後のセーブから再開", continue_requested, false)
	continue_button.disabled = not continue_enabled
	_menu_button(column, "設定", "画面・音量・言語", settings_requested, false)
	_menu_button(column, "終了", "ゲームを閉じる", exit_requested, false)
	var small_row := HBoxContainer.new()
	small_row.alignment = BoxContainer.ALIGNMENT_CENTER
	small_row.add_theme_constant_override("separation", 16)
	_small_button(small_row, "遊び方", help_requested)
	_small_button(small_row, "クレジット", credits_requested)
	column.add_child(small_row)
	var version := Label.new()
	version.text = Locale.translate_text("試作版 / 数値・画像は調整中")
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_size_override("font_size", 14)
	version.add_theme_color_override("font_color", Color(UiTheme.MUTED, 0.85))
	column.add_child(version)


func _menu_button(parent: Control, title: String, hint: String, signal_ref: Signal, primary: bool) -> Button:
	var holder := CenterContainer.new()
	parent.add_child(holder)
	var button := Button.new()
	button.text = "%s   ›" % Locale.translate_text(title)
	button.tooltip_text = Locale.translate_text(hint)
	button.custom_minimum_size = Vector2(380, 58 if primary else 50)
	button.add_theme_font_size_override("font_size", 24 if primary else 20)
	var normal := UiTheme.box(Color(0.06, 0.12, 0.24, 0.86), UiTheme.GOLD if primary else Color(UiTheme.GOLD, 0.55), 26, 2, 16)
	var hover := UiTheme.box(Color(0.12, 0.22, 0.40, 0.95), UiTheme.GOLD, 26, 3, 16)
	var pressed := UiTheme.box(Color(0.20, 0.30, 0.48, 0.95), Color.WHITE, 26, 3, 16)
	var disabled := UiTheme.box(Color(0.06, 0.10, 0.18, 0.6), Color(UiTheme.MUTED, 0.3), 26, 1, 16)
	if primary:
		normal.shadow_color = Color(UiTheme.GOLD, 0.35)
		normal.shadow_size = 10
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color("#fff6df") if primary else UiTheme.TEXT)
	button.pressed.connect(func() -> void: signal_ref.emit())
	holder.add_child(button)
	return button


func _small_button(parent: Control, title: String, signal_ref: Signal) -> void:
	var button := Button.new()
	button.text = Locale.translate_text(title)
	button.custom_minimum_size = Vector2(150, 40)
	button.add_theme_stylebox_override("normal", UiTheme.box(Color(0.06, 0.12, 0.24, 0.8), Color(UiTheme.GOLD, 0.45), 20, 1, 12))
	button.add_theme_stylebox_override("hover", UiTheme.box(Color(0.12, 0.22, 0.40, 0.95), UiTheme.GOLD, 20, 2, 12))
	button.add_theme_stylebox_override("pressed", UiTheme.box(Color(0.20, 0.30, 0.48, 0.95), Color.WHITE, 20, 2, 12))
	button.pressed.connect(func() -> void: signal_ref.emit())
	parent.add_child(button)
