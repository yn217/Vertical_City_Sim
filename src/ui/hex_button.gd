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
	var w := size.x
	var h := size.y
	var tip := h * 0.42
	var outline := PackedVector2Array([
		Vector2(tip, 0), Vector2(w - tip, 0), Vector2(w, h / 2.0), Vector2(w - tip, h), Vector2(tip, h), Vector2(0, h / 2.0),
	])
	var hovered := is_hovered() and not disabled
	var down := is_pressed()
	var edge := Color("#F2D28A") if primary else accent
	if disabled:
		edge = Color(0.6, 0.66, 0.72, 0.35)
	var top := Color(0.16, 0.24, 0.42, 0.92) if not primary else Color(0.33, 0.26, 0.12, 0.95)
	var bottom := Color(0.05, 0.09, 0.2, 0.92) if not primary else Color(0.12, 0.09, 0.05, 0.95)
	if hovered:
		top = top.lightened(0.15)
		bottom = bottom.lightened(0.1)
	if down:
		top = top.darkened(0.2)
	draw_polygon(outline, PackedColorArray([top, top, bottom, bottom, bottom, top]))
	if primary or hovered:
		var glow := outline.duplicate()
		for i in glow.size():
			glow[i] = (glow[i] - size / 2.0) * 1.03 + size / 2.0
		glow.append(glow[0])
		draw_polyline(glow, Color(edge, 0.35), 4.0, true)
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, edge, 2.0 if not primary else 2.5, true)
	var inner := PackedVector2Array()
	for point in outline:
		inner.append((point - size / 2.0) * Vector2((w - 10.0) / w, (h - 8.0) / h) + size / 2.0)
	inner.append(inner[0])
	draw_polyline(inner, Color(edge, 0.25), 1.0, true)
	var text_color := Color("#FFF4DA") if primary else Color("#F3F6FA")
	if disabled:
		text_color = Color(0.7, 0.75, 0.8, 0.5)
	var icon_size := h * 0.42
	var icon_x := tip + 18.0
	Icons.paint(self, icon_name, Rect2(Vector2(icon_x, (h - icon_size) / 2.0), Vector2(icon_size, icon_size)), edge if primary else text_color, 2.0)
	var sep_x := icon_x + icon_size + 16.0
	draw_line(Vector2(sep_x, h * 0.28), Vector2(sep_x, h * 0.72), Color(text_color, 0.45), 1.5)
	var font := get_theme_font("font")
	var font_size := font_px
	var baseline := (h + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(sep_x + 22.0, baseline), label_text, HORIZONTAL_ALIGNMENT_LEFT, w - sep_x - tip - 50.0, font_size, text_color)
	if chevron:
		var cx := w - tip - 14.0
		draw_polyline(PackedVector2Array([Vector2(cx - 5, h * 0.36), Vector2(cx + 3, h / 2.0), Vector2(cx - 5, h * 0.64)]), text_color, 2.0, true)
