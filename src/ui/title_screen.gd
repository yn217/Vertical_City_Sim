extends Control
## Title screen (UI_DESIGN_SYSTEM "title"): full-screen tower background, assistant, emblem + logo,
## chevron menu (新しいゲーム/続きから/設定/遊び方/クレジット/終了). Text is drawn by Controls,
## never baked into images. Art files are prototype candidates.

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const HexButton := preload("res://src/ui/hex_button.gd")

signal new_game_requested
signal continue_requested
signal settings_requested
signal exit_requested
signal help_requested
signal credits_requested

const BACKGROUND_PATH := "res://assets/ui/title/background.png"
## Daytime background for the console-light UI (owner approved 2026-11-28); falls back to the dusk one.
const BACKGROUND_DAY_PATH := "res://assets/ui/title/background_day.png"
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


static func serif_font(bold: bool = true) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Optima", "Georgia", "Times New Roman", "serif"])
	font.font_weight = 700 if bold else 400
	return font


func _build() -> void:
	var base := ColorRect.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.color = UiTheme.BACKGROUND
	add_child(base)
	var background := TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var day_texture := _texture(BACKGROUND_DAY_PATH)
	background.texture = day_texture if day_texture != null else _texture(BACKGROUND_PATH)
	add_child(background)
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	# Soft white veil behind the menu column so ink text stays readable on the bright sky.
	gradient.set_color(0, Color(1, 1, 1, 0.1))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.add_point(0.5, Color(1, 1, 1, 0.38))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(1, 0)
	shade.texture = gradient_texture
	add_child(shade)

	var character := TextureRect.new()
	character.anchor_left = -0.02
	character.anchor_right = 0.4
	character.anchor_top = 0.04
	character.anchor_bottom = 1.06
	character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var character_texture := _texture(CHARACTER_PATH)
	character.texture = character_texture if character_texture != null else _texture(CHARACTER_FALLBACK)
	character.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(character)

	var column := VBoxContainer.new()
	column.anchor_left = 0.33
	column.anchor_right = 0.78
	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var emblem_holder := CenterContainer.new()
	column.add_child(emblem_holder)
	emblem_holder.add_child(Icons.new("skyline", UiTheme.GOLD, 74.0))

	var logo := Label.new()
	logo.text = "VERTICAL CITY"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", serif_font())
	logo.add_theme_font_size_override("font_size", 64)
	logo.add_theme_color_override("font_color", Color("#F4D58D"))
	logo.add_theme_color_override("font_outline_color", Color("#3a2608"))
	logo.add_theme_constant_override("outline_size", 6)
	logo.add_theme_color_override("font_shadow_color", Color(1.0, 0.8, 0.4, 0.35))
	logo.add_theme_constant_override("shadow_offset_y", 0)
	logo.add_theme_constant_override("shadow_outline_size", 14)
	column.add_child(logo)

	column.add_child(_ruled_label("バーティカルシティ ― タワー経営シミュレーション", 20))
	var tagline := _plain_label("一本のビルに、ひとつの都市を。", 20)
	column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	column.add_child(gap)
	if not message.is_empty():
		var message_label := _plain_label(message, 15)
		message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		message_label.add_theme_color_override("font_color", UiTheme.WARNING)
		column.add_child(message_label)

	_menu(column, "新しいゲーム", "play", new_game_requested, true, 500.0, 60.0)
	continue_button = _menu(column, "続きから", "folder", continue_requested, false, 470.0, 52.0)
	continue_button.disabled = not continue_enabled
	_menu(column, "設定", "gear", settings_requested, false, 462.0, 52.0)
	_menu(column, "遊び方", "book", help_requested, false, 454.0, 52.0)
	_menu(column, "クレジット", "credits", credits_requested, false, 446.0, 52.0)
	_menu(column, "終了", "power", exit_requested, false, 438.0, 52.0)
	var version := _plain_label("試作版 / 数値・画像は調整中", 14)
	version.add_theme_color_override("font_color", Color(UiTheme.MUTED, 0.8))
	column.add_child(version)


func _plain_label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = Locale.translate_text(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", UiTheme.TEXT)
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _ruled_label(text: String, size: int) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for side in 2:
		var rule := ColorRect.new()
		rule.custom_minimum_size = Vector2(56, 1)
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rule.color = Color(UiTheme.GOLD, 0.7)
		row.add_child(rule)
		if side == 0:
			row.add_child(_plain_label(text, size))
	return row


func _menu(parent: Control, title: String, icon: String, signal_ref: Signal, primary: bool, width: float, height: float) -> Button:
	var holder := CenterContainer.new()
	parent.add_child(holder)
	var button: Button = HexButton.new(title, icon, primary, Color("#5CC8F0"), height)
	button.custom_minimum_size.x = width
	button.font_px = 26 if primary else 22
	button.pressed.connect(func() -> void: signal_ref.emit())
	holder.add_child(button)
	return button
