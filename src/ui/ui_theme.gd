extends RefCounted
## Shared visual theme built from the UI_DESIGN_SYSTEM tokens (provisional values, v0.4).
## Applied to the root window so every Control and sub-Window picks it up.

const BACKGROUND := Color("#101C2B")
const PANEL := Color("#1C2C40")
const PANEL_RAISED := Color("#263C52")
const BORDER := Color("#435C73")
const TEXT := Color("#F3F6FA")
const MUTED := Color("#A8BBCB")
const ACCENT := Color("#42B9E8")
const SUCCESS := Color("#7BDD9D")
const WARNING := Color("#F5C66C")
const DANGER := Color("#FF8582")
const SELECTION := Color("#80D9FF")
const GOLD := Color("#E9C77B")

## Category colours used for build cards and facility blocks (colour is never the only cue: cards
## always show the name).
const CATEGORY_COLORS := {
	"basic": Color("#5B8DB8"),
	"office": Color("#4F8FD8"),
	"residential": Color("#E8C84A"),
	"hotel": Color("#3FA7B5"),
	"retail": Color("#D86B8F"),
	"food": Color("#E58A4E"),
	"public": Color("#6BBF8E"),
	"management": Color("#9A8FD6"),
	"utility": Color("#8BA3B8"),
	"transport": Color("#4FC3C9"),
}


static func box(bg: Color, border: Color = BORDER, radius: int = 6, border_width: int = 1, margin: float = 10.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin * 0.6
	style.content_margin_bottom = margin * 0.6
	return style


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	for type in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, Color.WHITE)
		theme.set_color("font_pressed_color", type, Color.WHITE)
		theme.set_color("font_focus_color", type, TEXT)
		theme.set_color("font_disabled_color", type, Color(MUTED, 0.55))
	for type in ["Button", "OptionButton", "MenuButton"]:
		theme.set_stylebox("normal", type, box(PANEL_RAISED))
		theme.set_stylebox("hover", type, box(PANEL_RAISED.lightened(0.12), ACCENT))
		theme.set_stylebox("pressed", type, box(ACCENT.darkened(0.45), SELECTION))
		theme.set_stylebox("hover_pressed", type, box(ACCENT.darkened(0.35), SELECTION))
		theme.set_stylebox("disabled", type, box(Color(PANEL_RAISED, 0.5), Color(BORDER, 0.5)))
		theme.set_stylebox("focus", type, box(Color(0, 0, 0, 0), SELECTION, 6, 2))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", box(PANEL, BORDER, 10))
	theme.set_stylebox("panel", "Panel", box(PANEL, BORDER, 10))
	theme.set_stylebox("normal", "LineEdit", box(BACKGROUND, BORDER))
	theme.set_stylebox("focus", "LineEdit", box(BACKGROUND, ACCENT))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.75))
	theme.set_stylebox("panel", "PopupMenu", box(PANEL, BORDER))
	theme.set_stylebox("hover", "PopupMenu", box(ACCENT.darkened(0.4), ACCENT))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	theme.set_stylebox("panel", "TooltipPanel", box(PANEL_RAISED, ACCENT))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_stylebox("embedded_border", "Window", box(PANEL, BORDER, 10, 1, 8))
	theme.set_stylebox("embedded_unfocused_border", "Window", box(PANEL, BORDER, 10, 1, 8))
	theme.set_color("title_color", "Window", TEXT)
	theme.set_stylebox("panel", "AcceptDialog", box(PANEL, BORDER, 10))
	theme.set_stylebox("tab_selected", "TabContainer", box(PANEL_RAISED, ACCENT))
	theme.set_stylebox("tab_unselected", "TabContainer", box(PANEL, BORDER))
	theme.set_stylebox("tab_hovered", "TabContainer", box(PANEL_RAISED.lightened(0.08), ACCENT))
	theme.set_stylebox("panel", "TabContainer", box(PANEL, BORDER, 6))
	theme.set_stylebox("tab_selected", "TabBar", box(PANEL_RAISED, ACCENT))
	theme.set_stylebox("tab_unselected", "TabBar", box(PANEL, BORDER))
	theme.set_stylebox("tab_hovered", "TabBar", box(PANEL_RAISED.lightened(0.08), ACCENT))
	return theme


## A chip with an optional line icon and a small muted caption above a value ("資金 / ¥100,000,000").
static func hud_chip(caption: String, value_label: Label, icon: String = "") -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", box(Color(0.06, 0.11, 0.21, 0.92), Color(BORDER, 0.9), 8, 1, 7))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if not icon.is_empty():
		var glyph: Control = load("res://src/ui/icons.gd").new(icon, GOLD, 20.0)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(glyph)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -2)
	var caption_label := Label.new()
	caption_label.text = Locale.translate_text(caption)
	caption_label.add_theme_font_size_override("font_size", 14)
	caption_label.add_theme_color_override("font_color", MUTED)
	stack.add_child(caption_label)
	value_label.add_theme_font_size_override("font_size", 16)
	stack.add_child(value_label)
	row.add_child(stack)
	chip.add_child(row)
	return chip
