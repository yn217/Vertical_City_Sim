extends PanelContainer
## Right-side "いま何をすればいい？" card list for the current guide step (icon, title, detail).

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")

var _cards: VBoxContainer
var _shown := ""


func _ready() -> void:
	var style := UiTheme.box(Color(0.06, 0.11, 0.21, 0.88), Color(UiTheme.ACCENT, 0.75), 14, 1, 12)
	style.shadow_color = Color(UiTheme.ACCENT, 0.18)
	style.shadow_size = 8
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(Icons.new("question", Color("#F2C96B"), 26.0))
	var label := Label.new()
	label.text = Locale.translate_text("いま何をすればいい？")
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	title.add_child(label)
	column.add_child(title)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(UiTheme.GOLD, 0.5)
	column.add_child(rule)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 6)
	column.add_child(_cards)


func show_hints(hints: Array) -> void:
	var key := str(hints)
	if key == _shown:
		return
	_shown = key
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for hint in hints:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.box(Color(0.09, 0.16, 0.28, 0.9), Color(UiTheme.BORDER, 0.9), 10, 1, 8))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := Icons.new(str(hint[0]), Color("#BFE6FA"), 34.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 1)
		var heading := Label.new()
		heading.text = Locale.translate_text(str(hint[1]))
		heading.add_theme_font_size_override("font_size", 16)
		heading.add_theme_color_override("font_color", Color("#F6DFA0"))
		text.add_child(heading)
		var detail := Label.new()
		detail.text = Locale.translate_text(str(hint[2]))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_theme_font_size_override("font_size", 14)
		detail.add_theme_color_override("font_color", Color("#C9D8E6"))
		text.add_child(detail)
		row.add_child(text)
		card.add_child(row)
		_cards.add_child(card)
