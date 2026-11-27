extends Control
## Line icons drawn with canvas primitives (no bundled icon font or image needed).
## Use as a Control (set `icon` and `color`) or call Icons.paint(canvas_item, name, rect, color).

@export var icon := "star"
@export var color := Color.WHITE
@export var line_width := 2.0


func _init(icon_name: String = "star", icon_color: Color = Color.WHITE, size_px: float = 22.0) -> void:
	icon = icon_name
	color = icon_color
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	paint(self, icon, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)), color, line_width * side / 22.0)


static func paint(ci: CanvasItem, name: String, r: Rect2, c: Color, w: float = 2.0) -> void:
	var x := r.position.x
	var y := r.position.y
	var s := r.size.x
	var p := func(fx: float, fy: float) -> Vector2: return Vector2(x + fx * s, y + fy * s)
	match name:
		"bed":
			# Hotel: a bed with headboard and pillow.
			ci.draw_line(p.call(0.12, 0.25), p.call(0.12, 0.85), c, w)
			ci.draw_rect(Rect2(p.call(0.12, 0.5), Vector2(0.76, 0.2) * s), c, false, w)
			ci.draw_line(p.call(0.88, 0.7), p.call(0.88, 0.85), c, w)
			ci.draw_rect(Rect2(p.call(0.2, 0.36), Vector2(0.2, 0.12) * s), c)
		"calendar":
			ci.draw_rect(Rect2(p.call(0.1, 0.2), Vector2(0.8, 0.7) * s), c, false, w)
			ci.draw_line(p.call(0.1, 0.4), p.call(0.9, 0.4), c, w)
			ci.draw_line(p.call(0.3, 0.1), p.call(0.3, 0.28), c, w)
			ci.draw_line(p.call(0.7, 0.1), p.call(0.7, 0.28), c, w)
			for i in 3:
				ci.draw_rect(Rect2(p.call(0.22 + i * 0.22, 0.55), Vector2(0.12, 0.1) * s), c)
		"coins":
			for i in 3:
				var cy := 0.72 - i * 0.18
				ci.draw_arc(p.call(0.5, cy), s * 0.32, 0, TAU, 24, c, w)
			ci.draw_circle(p.call(0.5, 0.36), s * 0.1, c)
		"chart":
			ci.draw_line(p.call(0.12, 0.88), p.call(0.9, 0.88), c, w)
			for i in 3:
				var h := 0.25 + i * 0.2
				ci.draw_rect(Rect2(p.call(0.2 + i * 0.24, 0.85 - h), Vector2(0.14 * s, h * s)), c)
		"people":
			ci.draw_arc(p.call(0.38, 0.33), s * 0.14, 0, TAU, 18, c, w)
			ci.draw_arc(p.call(0.38, 0.95), s * 0.3, PI * 1.1, PI * 1.9, 18, c, w)
			ci.draw_arc(p.call(0.7, 0.38), s * 0.11, 0, TAU, 18, c, w)
			ci.draw_arc(p.call(0.72, 0.95), s * 0.22, PI * 1.15, PI * 1.85, 18, c, w)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var radius := 0.45 if i % 2 == 0 else 0.2
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(p.call(0.5 + cos(a) * radius, 0.53 + sin(a) * radius))
			ci.draw_colored_polygon(pts, c)
		"gear":
			ci.draw_arc(p.call(0.5, 0.5), s * 0.26, 0, TAU, 24, c, w * 1.4)
			ci.draw_arc(p.call(0.5, 0.5), s * 0.1, 0, TAU, 16, c, w)
			for i in 8:
				var a := i * TAU / 8.0
				ci.draw_line(p.call(0.5 + cos(a) * 0.3, 0.5 + sin(a) * 0.3), p.call(0.5 + cos(a) * 0.44, 0.5 + sin(a) * 0.44), c, w * 1.8)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.28, 0.18), p.call(0.82, 0.5), p.call(0.28, 0.82)]), c)
		"pause":
			ci.draw_rect(Rect2(p.call(0.26, 0.2), Vector2(0.16, 0.6) * s), c)
			ci.draw_rect(Rect2(p.call(0.58, 0.2), Vector2(0.16, 0.6) * s), c)
		"folder":
			ci.draw_polyline(PackedVector2Array([p.call(0.1, 0.82), p.call(0.1, 0.22), p.call(0.4, 0.22), p.call(0.48, 0.32), p.call(0.9, 0.32), p.call(0.9, 0.82), p.call(0.1, 0.82)]), c, w)
			ci.draw_line(p.call(0.1, 0.44), p.call(0.9, 0.44), c, w)
		"book":
			ci.draw_polyline(PackedVector2Array([p.call(0.5, 0.82), p.call(0.08, 0.72), p.call(0.08, 0.2), p.call(0.5, 0.3), p.call(0.92, 0.2), p.call(0.92, 0.72), p.call(0.5, 0.82), p.call(0.5, 0.3)]), c, w)
		"credits":
			ci.draw_arc(p.call(0.5, 0.3), s * 0.14, 0, TAU, 18, c, w)
			ci.draw_arc(p.call(0.5, 0.95), s * 0.34, PI * 1.1, PI * 1.9, 18, c, w)
			ci.draw_arc(p.call(0.2, 0.42), s * 0.09, 0, TAU, 14, c, w)
			ci.draw_arc(p.call(0.8, 0.42), s * 0.09, 0, TAU, 14, c, w)
		"power":
			ci.draw_arc(p.call(0.5, 0.55), s * 0.32, -PI * 0.32, PI * 1.32, 24, c, w)
			ci.draw_line(p.call(0.5, 0.12), p.call(0.5, 0.5), c, w)
		"layers":
			for i in 3:
				var oy := 0.22 + i * 0.2
				ci.draw_polyline(PackedVector2Array([p.call(0.5, oy), p.call(0.92, oy + 0.16), p.call(0.5, oy + 0.32), p.call(0.08, oy + 0.16), p.call(0.5, oy)]), c, w)
		"elevator":
			ci.draw_rect(Rect2(p.call(0.15, 0.1), Vector2(0.7, 0.8) * s), c, false, w)
			ci.draw_line(p.call(0.5, 0.1), p.call(0.5, 0.9), c, w)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.32), p.call(0.4, 0.2), p.call(0.4, 0.32)]), c)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.6, 0.2), p.call(0.7, 0.32), p.call(0.6, 0.32)]), c)
		"stairs":
			ci.draw_polyline(PackedVector2Array([p.call(0.1, 0.85), p.call(0.1, 0.68), p.call(0.32, 0.68), p.call(0.32, 0.5), p.call(0.54, 0.5), p.call(0.54, 0.32), p.call(0.76, 0.32), p.call(0.76, 0.15), p.call(0.92, 0.15)]), c, w)
		"house":
			ci.draw_polyline(PackedVector2Array([p.call(0.1, 0.5), p.call(0.5, 0.14), p.call(0.9, 0.5)]), c, w)
			ci.draw_polyline(PackedVector2Array([p.call(0.2, 0.42), p.call(0.2, 0.86), p.call(0.8, 0.86), p.call(0.8, 0.42)]), c, w)
			ci.draw_rect(Rect2(p.call(0.42, 0.6), Vector2(0.16, 0.26) * s), c, false, w)
		"food":
			ci.draw_line(p.call(0.3, 0.12), p.call(0.3, 0.88), c, w)
			for i in 3:
				ci.draw_line(p.call(0.2 + i * 0.1, 0.12), p.call(0.2 + i * 0.1, 0.35), c, w)
			ci.draw_arc(p.call(0.3, 0.35), s * 0.1, 0, PI, 10, c, w)
			ci.draw_polyline(PackedVector2Array([p.call(0.7, 0.88), p.call(0.7, 0.12), p.call(0.82, 0.3), p.call(0.82, 0.55), p.call(0.7, 0.55)]), c, w)
		"bag":
			ci.draw_rect(Rect2(p.call(0.15, 0.35), Vector2(0.7, 0.55) * s), c, false, w)
			ci.draw_arc(p.call(0.5, 0.35), s * 0.18, PI, TAU, 14, c, w)
		"office":
			ci.draw_rect(Rect2(p.call(0.2, 0.1), Vector2(0.6, 0.8) * s), c, false, w)
			for row in 3:
				for col in 2:
					ci.draw_rect(Rect2(p.call(0.32 + col * 0.24, 0.22 + row * 0.18), Vector2(0.12, 0.1) * s), c)
		"public":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.92, 0.32), p.call(0.08, 0.32)]), c)
			for i in 4:
				ci.draw_line(p.call(0.2 + i * 0.2, 0.38), p.call(0.2 + i * 0.2, 0.78), c, w)
			ci.draw_line(p.call(0.08, 0.86), p.call(0.92, 0.86), c, w * 1.4)
		"service":
			ci.draw_line(p.call(0.2, 0.8), p.call(0.62, 0.38), c, w * 1.6)
			ci.draw_arc(p.call(0.7, 0.3), s * 0.17, -PI * 0.25, PI * 1.25, 16, c, w * 1.4)
		"hammer":
			ci.draw_line(p.call(0.25, 0.85), p.call(0.6, 0.4), c, w * 1.6)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.4, 0.3), p.call(0.62, 0.08), p.call(0.92, 0.38), p.call(0.7, 0.6)]), c)
		"mouse":
			ci.draw_arc(p.call(0.5, 0.42), s * 0.26, PI, TAU, 16, c, w)
			ci.draw_arc(p.call(0.5, 0.62), s * 0.26, 0, PI, 16, c, w)
			ci.draw_line(p.call(0.24, 0.42), p.call(0.24, 0.62), c, w)
			ci.draw_line(p.call(0.76, 0.42), p.call(0.76, 0.62), c, w)
			ci.draw_line(p.call(0.5, 0.16), p.call(0.5, 0.42), c, w)
			ci.draw_line(p.call(0.24, 0.42), p.call(0.76, 0.42), c, w)
		"check":
			ci.draw_arc(p.call(0.5, 0.5), s * 0.42, 0, TAU, 28, c, w)
			ci.draw_polyline(PackedVector2Array([p.call(0.3, 0.5), p.call(0.45, 0.65), p.call(0.72, 0.36)]), c, w * 1.3)
		"question":
			ci.draw_arc(p.call(0.5, 0.5), s * 0.42, 0, TAU, 28, c, w)
			ci.draw_arc(p.call(0.5, 0.4), s * 0.13, PI, TAU + PI * 0.4, 14, c, w)
			ci.draw_line(p.call(0.5, 0.56), p.call(0.5, 0.64), c, w)
			ci.draw_circle(p.call(0.5, 0.75), s * 0.04, c)
		"target":
			ci.draw_arc(p.call(0.5, 0.5), s * 0.4, 0, TAU, 28, c, w)
			ci.draw_arc(p.call(0.5, 0.5), s * 0.22, 0, TAU, 20, c, w)
			ci.draw_circle(p.call(0.5, 0.5), s * 0.07, c)
		"eye":
			ci.draw_arc(p.call(0.5, 0.95), s * 0.6, PI * 1.25, PI * 1.75, 18, c, w)
			ci.draw_arc(p.call(0.5, 0.05), s * 0.6, PI * 0.25, PI * 0.75, 18, c, w)
			ci.draw_circle(p.call(0.5, 0.5), s * 0.12, c)
		"skyline":
			var bars := [[0.18, 0.55], [0.3, 0.35], [0.42, 0.15], [0.54, 0.05], [0.66, 0.25], [0.78, 0.45]]
			for bar in bars:
				ci.draw_rect(Rect2(p.call(bar[0], bar[1]), Vector2(0.08 * s, (0.8 - bar[1]) * s)), c)
			ci.draw_arc(p.call(0.5, 0.9), s * 0.48, PI * 1.08, PI * 1.92, 24, c, w)
		"grid":
			for i in 2:
				for j in 2:
					ci.draw_rect(Rect2(p.call(0.14 + i * 0.4, 0.14 + j * 0.4), Vector2(0.3, 0.3) * s), c)
		_:
			ci.draw_arc(p.call(0.5, 0.5), s * 0.4, 0, TAU, 24, c, w)
