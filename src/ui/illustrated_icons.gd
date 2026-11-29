extends Control
## Full-colour mini illustrations for the build categories (console-style menus use illustrated icons for
## primary actions and line icons for secondary ones). Drawn with canvas primitives: no image assets,
## so nothing here needs art approval. Keys follow build_bar.TAB_ORDER plus "build".

var kind := "office"


func _init(kind_name: String = "office", size_px: float = 28.0) -> void:
	kind = kind_name
	custom_minimum_size = Vector2(size_px, size_px)
	size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	paint(self, kind, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)))


static func paint(ci: CanvasItem, kind: String, r: Rect2) -> void:
	var s := r.size.x
	var p := func(fx: float, fy: float) -> Vector2: return r.position + Vector2(fx, fy) * s
	var rect := func(fx: float, fy: float, fw: float, fh: float) -> Rect2: return Rect2(r.position + Vector2(fx, fy) * s, Vector2(fw, fh) * s)
	var ink := Color("#2b3d52")
	var line := maxf(1.0, s * 0.045)
	match kind:
		"office":
			ci.draw_rect(rect.call(0.22, 0.12, 0.56, 0.8), Color("#4f8fd8"))
			ci.draw_rect(rect.call(0.22, 0.12, 0.2, 0.8), Color("#6fa9ea"))
			for row in 5:
				for col in 3:
					ci.draw_rect(rect.call(0.28 + col * 0.16, 0.2 + row * 0.13, 0.1, 0.08), Color("#dff0ff"))
			ci.draw_rect(rect.call(0.22, 0.12, 0.56, 0.8), ink, false, line)
			ci.draw_line(p.call(0.12, 0.92), p.call(0.88, 0.92), ink, line)
		"food":
			for i in 3:
				ci.draw_arc(p.call(0.36 + i * 0.14, 0.24), s * 0.06, PI * 0.5, PI * 1.5, 6, Color(0.6, 0.7, 0.8, 0.8), line)
			ci.draw_line(p.call(0.62, 0.12), p.call(0.82, 0.52), Color("#8a5a2b"), line * 1.4)
			ci.draw_line(p.call(0.7, 0.1), p.call(0.88, 0.5), Color("#8a5a2b"), line * 1.4)
			var bowl := PackedVector2Array([p.call(0.12, 0.5), p.call(0.88, 0.5), p.call(0.74, 0.82), p.call(0.26, 0.82)])
			ci.draw_colored_polygon(bowl, Color("#e58a4e"))
			ci.draw_rect(rect.call(0.12, 0.46, 0.76, 0.08), Color("#f6d7a0"))
			ci.draw_rect(rect.call(0.32, 0.82, 0.36, 0.06), Color("#c4622c"))
			ci.draw_polyline(PackedVector2Array([bowl[0], bowl[1], bowl[2], bowl[3], bowl[0]]), ink, line)
		"retail":
			ci.draw_arc(p.call(0.5, 0.36), s * 0.16, PI, TAU, 10, ink, line * 1.2)
			ci.draw_rect(rect.call(0.2, 0.36, 0.6, 0.54), Color("#d86b8f"))
			ci.draw_rect(rect.call(0.2, 0.36, 0.6, 0.12), Color("#f2a6c0"))
			ci.draw_circle(p.call(0.5, 0.64), s * 0.08, Color("#fff2f6"))
			ci.draw_rect(rect.call(0.2, 0.36, 0.6, 0.54), ink, false, line)
		"residential":
			ci.draw_rect(rect.call(0.22, 0.46, 0.56, 0.44), Color("#f4e8c8"))
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.5), p.call(0.5, 0.14), p.call(0.88, 0.5)]), Color("#6bbf6e"))
			ci.draw_rect(rect.call(0.44, 0.62, 0.14, 0.28), Color("#a8743f"))
			ci.draw_rect(rect.call(0.28, 0.56, 0.12, 0.1), Color("#9fd2f0"))
			ci.draw_polyline(PackedVector2Array([p.call(0.12, 0.5), p.call(0.5, 0.14), p.call(0.88, 0.5)]), ink, line)
			ci.draw_rect(rect.call(0.22, 0.46, 0.56, 0.44), ink, false, line)
		"hotel":
			ci.draw_rect(rect.call(0.12, 0.3, 0.12, 0.56), Color("#c98a12"))
			ci.draw_rect(rect.call(0.24, 0.56, 0.66, 0.2), Color("#3fa7b5"))
			ci.draw_rect(rect.call(0.26, 0.46, 0.2, 0.12), Color("#ffffff"))
			ci.draw_rect(rect.call(0.24, 0.76, 0.06, 0.12), ink)
			ci.draw_rect(rect.call(0.84, 0.76, 0.06, 0.12), ink)
			ci.draw_rect(rect.call(0.24, 0.56, 0.66, 0.2), ink, false, line)
		"public":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.34), p.call(0.5, 0.12), p.call(0.88, 0.34)]), Color("#6bbf8e"))
			for i in 4:
				ci.draw_rect(rect.call(0.2 + i * 0.18, 0.38, 0.08, 0.42), Color("#e6f4ec"))
			ci.draw_rect(rect.call(0.14, 0.8, 0.72, 0.08), Color("#4f9c72"))
			ci.draw_polyline(PackedVector2Array([p.call(0.12, 0.34), p.call(0.5, 0.12), p.call(0.88, 0.34), p.call(0.12, 0.34)]), ink, line)
		"service":
			ci.draw_line(p.call(0.26, 0.78), p.call(0.62, 0.42), Color("#7d8fa3"), s * 0.12)
			ci.draw_circle(p.call(0.68, 0.34), s * 0.16, Color("#9aa9b8"))
			ci.draw_circle(p.call(0.74, 0.28), s * 0.07, Color("#ffffff"))
			ci.draw_circle(p.call(0.24, 0.8), s * 0.07, Color("#4fc3c9"))
		"utility":
			for i in 8:
				var a := TAU * float(i) / 8.0
				ci.draw_rect(Rect2(p.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.32 - Vector2(0.06, 0.06) * s, Vector2(0.12, 0.12) * s), Color("#8ba3b8"))
			ci.draw_circle(p.call(0.5, 0.5), s * 0.3, Color("#8ba3b8"))
			ci.draw_circle(p.call(0.5, 0.5), s * 0.13, Color("#ffffff"))
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.52, 0.38), p.call(0.42, 0.53), p.call(0.5, 0.53), p.call(0.46, 0.64), p.call(0.58, 0.47), p.call(0.5, 0.47)]), Color("#ffd24a"))
		"basic":
			var shades := [Color("#7fb3e0"), Color("#5b8db8"), Color("#3f6f9e")]
			for i in 3:
				var y := 0.24 + i * 0.22
				var slab := PackedVector2Array([p.call(0.5, y), p.call(0.88, y + 0.12), p.call(0.5, y + 0.24), p.call(0.12, y + 0.12)])
				ci.draw_colored_polygon(slab, shades[i])
				ci.draw_polyline(PackedVector2Array([slab[0], slab[1], slab[2], slab[3], slab[0]]), ink, line * 0.7)
		"build":
			ci.draw_rect(rect.call(0.42, 0.22, 0.42, 0.68), Color("#4f8fd8"))
			for row in 4:
				ci.draw_rect(rect.call(0.48, 0.3 + row * 0.14, 0.3, 0.07), Color("#dff0ff"))
			ci.draw_rect(rect.call(0.42, 0.22, 0.42, 0.68), ink, false, line)
			ci.draw_line(p.call(0.12, 0.86), p.call(0.4, 0.4), Color("#8a5a2b"), s * 0.08)
			ci.draw_rect(rect.call(0.24, 0.24, 0.3, 0.14), Color("#7d8fa3"))
			ci.draw_rect(rect.call(0.24, 0.24, 0.3, 0.14), ink, false, line)
		_:
			ci.draw_circle(p.call(0.5, 0.5), s * 0.3, Color("#8ba3b8"))
