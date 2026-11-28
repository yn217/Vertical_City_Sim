extends RefCounted
## Shared visual theme (v1.0 "console light"): white panels with soft shadows, sky-blue primary, warm yellow
## for the selected/primary action, dark ink text. Japanese home-console style: big rounded pills, clear
## primary/secondary hierarchy, few outlines. Applied to the root window so every Control picks it up.
## (Provisional design tokens pending SPEC review; the dark v0.4 tokens are retired.)

const BACKGROUND := Color("#EAF2F8")
const PANEL := Color("#FFFFFF")
const PANEL_RAISED := Color("#F2F7FB")
const PANEL_GLASS := Color(1, 1, 1, 0.94)
const BORDER := Color("#D3DEE8")
const TEXT := Color("#22344A")
const MUTED := Color("#6B7F92")
const ACCENT := Color("#2B9FD9")
const ACCENT_DARK := Color("#1C6FA3")
const HIGHLIGHT := Color("#FFD24A")
const SUCCESS := Color("#2FA36B")
const WARNING := Color("#D98A1C")
const DANGER := Color("#D9534F")
const SELECTION := Color("#2B9FD9")
const GOLD := Color("#C98A12")
const SHADOW := Color(0.12, 0.25, 0.4, 0.18)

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


## Rounded pill/panel with a soft drop shadow (no outline by default).
static func pill(bg: Color, radius: int = 18, margin: float = 10.0, shadow: bool = true) -> StyleBoxFlat:
	var style := box(bg, Color(0, 0, 0, 0), radius, 0, margin)
	if shadow:
		style.shadow_color = SHADOW
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 2)
	return style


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
		theme.set_color("font_hover_color", type, ACCENT_DARK)
		theme.set_color("font_pressed_color", type, TEXT)
		theme.set_color("font_focus_color", type, TEXT)
		theme.set_color("font_disabled_color", type, Color(MUTED, 0.55))
	for type in ["Button", "OptionButton", "MenuButton"]:
		theme.set_stylebox("normal", type, pill(PANEL, 14))
		theme.set_stylebox("hover", type, pill(Color("#E3F3FC"), 14))
		theme.set_stylebox("pressed", type, pill(HIGHLIGHT, 14))
		theme.set_stylebox("hover_pressed", type, pill(HIGHLIGHT.lightened(0.15), 14))
		theme.set_stylebox("disabled", type, pill(Color("#EEF2F5"), 14, 10.0, false))
		theme.set_stylebox("focus", type, box(Color(0, 0, 0, 0), ACCENT, 14, 2))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", pill(PANEL_GLASS, 16))
	theme.set_stylebox("panel", "Panel", pill(PANEL_GLASS, 16))
	theme.set_stylebox("normal", "LineEdit", box(PANEL_RAISED, BORDER, 10))
	theme.set_stylebox("focus", "LineEdit", box(PANEL, ACCENT, 10))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.75))
	theme.set_stylebox("panel", "PopupMenu", box(PANEL, BORDER))
	theme.set_stylebox("hover", "PopupMenu", box(Color("#E3F3FC"), ACCENT))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_color("font_hover_color", "PopupMenu", ACCENT_DARK)
	theme.set_stylebox("panel", "TooltipPanel", pill(PANEL, 10, 8.0))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_stylebox("embedded_border", "Window", box(PANEL, BORDER, 10, 1, 8))
	theme.set_stylebox("embedded_unfocused_border", "Window", box(PANEL, BORDER, 10, 1, 8))
	theme.set_color("title_color", "Window", TEXT)
	theme.set_stylebox("panel", "AcceptDialog", box(PANEL, BORDER, 10))
	for tab_type in ["TabContainer", "TabBar"]:
		theme.set_stylebox("tab_selected", tab_type, pill(HIGHLIGHT, 12, 10.0, false))
		theme.set_stylebox("tab_unselected", tab_type, pill(PANEL_RAISED, 12, 10.0, false))
		theme.set_stylebox("tab_hovered", tab_type, pill(Color("#E3F3FC"), 12, 10.0, false))
		theme.set_color("font_selected_color", tab_type, TEXT)
		theme.set_color("font_unselected_color", tab_type, MUTED)
		theme.set_color("font_hovered_color", tab_type, ACCENT_DARK)
	theme.set_stylebox("panel", "TabContainer", pill(PANEL, 12))
	theme.set_stylebox("tabbar_background", "TabContainer", box(PANEL_RAISED, Color(0, 0, 0, 0), 12, 0, 4))
	theme.set_color("title_color", "Window", TEXT)
	theme.set_stylebox("embedded_border", "Window", pill(PANEL, 16, 8.0))
	theme.set_stylebox("embedded_unfocused_border", "Window", pill(PANEL, 16, 8.0))
	for range_type in ["ProgressBar"]:
		theme.set_stylebox("background", range_type, box(Color("#E2EAF1"), Color(0, 0, 0, 0), 6, 0, 0))
		theme.set_stylebox("fill", range_type, box(ACCENT, Color(0, 0, 0, 0), 6, 0, 0))
	return theme


## A chip with an optional line icon and a small muted caption above a value ("資金 / ¥100,000,000").
static func hud_chip(caption: String, value_label: Label, icon: String = "") -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 0, 6))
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
	value_label.add_theme_font_size_override("font_size", 18)
	value_label.add_theme_color_override("font_color", TEXT)
	stack.add_child(value_label)
	row.add_child(stack)
	chip.add_child(row)
	return chip
