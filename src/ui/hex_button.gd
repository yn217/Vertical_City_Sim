extends Button
## Chevron-ended menu button: icon | separator | label ... ›  (title screen and primary actions).
## The visible label is drawn here; `text` stays empty and `tooltip_text` carries the label so
## generic layout checks do not treat the custom drawing as clipped text.

const Icons := preload("res://src/ui/icons.gd")

var label_text := ""
var icon_name := "play"
var primary := false
var accent := Color("#42B9E8")
var font_px := 22
var chevron := true


func _init(title: String = "", icon_id: String = "play", is_primary: bool = false, accent_color: Color = Color("#42B9E8"), height: float = 54.0) -> void:
	label_text = Locale.translate_text(title)
	icon_name = icon_id
	primary = is_primary
	accent = accent_color
	tooltip_text = label_text
	custom_minimum_size = Vector2(380, height)
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _draw() -> void:
	# Console-light pill (v1.0 theme): white with a soft shadow, the primary action in warm yellow, ink text,
	# a sky-blue icon and a chevron. Hover tints blue, pressed sinks slightly.
	var w := size.x
	var h := size.y
	var hovered := is_hovered() and not disabled
	var down := is_pressed()
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(int(h * 0.5))
	style.bg_color = Color("#FFD24A") if primary else Color(1, 1, 1, 0.95)
	if hovered:
		style.bg_color = Color("#FFDF73") if primary else Color("#E3F3FC")
	if disabled:
		style.bg_color = Color(0.93, 0.95, 0.96, 0.85)
	style.shadow_color = Color(0.05, 0.12, 0.25, 0.28)
	style.shadow_size = 2 if down else 8
	style.shadow_offset = Vector2(0, 1 if down else 3)
	draw_style_box(style, Rect2(Vector2(0, 1.0 if down else 0.0), size))
	var text_color := Color("#22344A")
	if disabled:
		text_color = Color(0.45, 0.5, 0.56, 0.7)
	var icon_size := h * 0.42
	var icon_x := h * 0.45
	var icon_color := Color("#8A5A00") if primary else Color("#1C6FA3")
	Icons.paint(self, icon_name, Rect2(Vector2(icon_x, (h - icon_size) / 2.0), Vector2(icon_size, icon_size)), icon_color if not disabled else text_color, 2.0)
	var sep_x := icon_x + icon_size + 14.0
	draw_line(Vector2(sep_x, h * 0.3), Vector2(sep_x, h * 0.7), Color(text_color, 0.25), 1.5)
	var font := get_theme_font("font")
	var font_size := font_px
	var baseline := (h + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(sep_x + 20.0, baseline), label_text, HORIZONTAL_ALIGNMENT_LEFT, w - sep_x - h * 0.9 - 30.0, font_size, text_color)
	if chevron:
		var cx := w - h * 0.5
		draw_polyline(PackedVector2Array([Vector2(cx - 5, h * 0.36), Vector2(cx + 3, h / 2.0), Vector2(cx - 5, h * 0.64)]), Color(text_color, 0.7), 2.0, true)
