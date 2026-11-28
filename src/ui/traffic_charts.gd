extends Control
## Traffic analysis charts (presentation only, fed by main._refresh_traffic_window from sim stats):
## left = requests vs EV transports per time bucket, right = per-floor heatmap of the average completed wait
## (up | down) with the number of people waiting now. Missing data is drawn as "未計測", never invented.

const UiTheme := preload("res://src/ui/ui_theme.gd")

var buckets: Array = []      # [[label, requests, transported], ...] oldest first
var floors: Array = []       # [[floor, up_avg_sec(-1 = none), down_avg_sec, waiting_up, waiting_down], ...] top first


func _init() -> void:
	custom_minimum_size = Vector2(0, 260)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var left := Rect2(Vector2(0, 0), Vector2(w * 0.56 - 8.0, size.y))
	var right := Rect2(Vector2(w * 0.56 + 8.0, 0), Vector2(w * 0.44 - 8.0, size.y))
	for panel in [left, right]:
		draw_style_box(UiTheme.pill(UiTheme.PANEL, 14, 0.0), panel)
	draw_string(font, left.position + Vector2(14, 24), Locale.translate_text("時間別の移動要求とEV輸送"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.TEXT)
	draw_string(font, right.position + Vector2(14, 24), Locale.translate_text("階別の待ち時間（上り｜下り）"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.TEXT)
	_draw_buckets(left.grow_individual(-14, -40, -14, -26), font)
	_draw_heatmap(right.grow_individual(-14, -40, -14, -14), font)


func _draw_buckets(area: Rect2, font: Font) -> void:
	if buckets.is_empty():
		draw_string(font, area.get_center() - Vector2(30, 0), Locale.translate_text("未計測"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.MUTED)
		return
	var peak := 1
	for b in buckets:
		peak = maxi(peak, maxi(int(b[1]), int(b[2])))
	var slot := area.size.x / float(buckets.size())
	draw_line(Vector2(area.position.x, area.end.y), area.end, UiTheme.BORDER, 1.0)
	for i in buckets.size():
		var b: Array = buckets[i]
		var x := area.position.x + slot * float(i)
		var bw := maxf(2.0, slot * 0.36)
		var h_req := area.size.y * float(b[1]) / float(peak)
		var h_tr := area.size.y * float(b[2]) / float(peak)
		draw_rect(Rect2(Vector2(x + slot * 0.12, area.end.y - h_req), Vector2(bw, h_req)), Color(UiTheme.HIGHLIGHT, 0.95))
		draw_rect(Rect2(Vector2(x + slot * 0.12 + bw, area.end.y - h_tr), Vector2(bw, h_tr)), UiTheme.ACCENT)
		if buckets.size() <= 12 or i % int(ceil(float(buckets.size()) / 8.0)) == 0:
			draw_string(font, Vector2(x, area.end.y + 16), str(b[0]), HORIZONTAL_ALIGNMENT_LEFT, slot * 2.0, 12, UiTheme.MUTED)
	draw_string(font, area.position + Vector2(0, -2), "%d" % peak, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.MUTED)
	draw_rect(Rect2(Vector2(area.end.x - 150, area.position.y - 16), Vector2(10, 10)), UiTheme.HIGHLIGHT)
	draw_string(font, Vector2(area.end.x - 136, area.position.y - 6), Locale.translate_text("要求"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.MUTED)
	draw_rect(Rect2(Vector2(area.end.x - 86, area.position.y - 16), Vector2(10, 10)), UiTheme.ACCENT)
	draw_string(font, Vector2(area.end.x - 72, area.position.y - 6), Locale.translate_text("輸送"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.MUTED)


static func _wait_color(sec: float) -> Color:
	if sec < 0.0:
		return Color("#EEF2F5")
	var t := clampf(sec / 120.0, 0.0, 1.0)
	return Color("#7fd0a3").lerp(Color("#ffd24a"), clampf(t * 2.0, 0.0, 1.0)).lerp(Color("#e0654f"), clampf(t * 2.0 - 1.0, 0.0, 1.0))


func _draw_heatmap(area: Rect2, font: Font) -> void:
	if floors.is_empty():
		draw_string(font, area.get_center() - Vector2(30, 0), Locale.translate_text("未計測"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.MUTED)
		return
	var rows := mini(floors.size(), 14)
	var row_h := minf(22.0, area.size.y / float(rows))
	var col_w := (area.size.x - 54.0) * 0.5
	for i in rows:
		var f: Array = floors[i]
		var y := area.position.y + float(i) * row_h
		var label := "%dF" % int(f[0]) if int(f[0]) > 0 else "B%d" % -int(f[0])
		draw_string(font, Vector2(area.position.x, y + row_h * 0.75), label, HORIZONTAL_ALIGNMENT_LEFT, 48, 13, UiTheme.TEXT)
		for side in 2:
			var avg := float(f[1 + side])
			var cell := Rect2(Vector2(area.position.x + 50.0 + col_w * float(side), y + 1.0), Vector2(col_w - 3.0, row_h - 2.0))
			draw_style_box(UiTheme.box(_wait_color(avg), Color(0, 0, 0, 0), 5, 0, 0), cell)
			var text := ("%d秒" % roundi(avg)) if avg >= 0.0 else "—"
			var waiting := int(f[3 + side])
			if waiting > 0:
				text += Locale.translate_text("  待ち%d") % waiting
			draw_string(font, cell.position + Vector2(6, row_h * 0.7), text, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - 8.0, 12, UiTheme.TEXT)
	if floors.size() > rows:
		draw_string(font, Vector2(area.position.x, area.end.y), Locale.translate_text("ほか %d階（待ちの多い順に表示）") % (floors.size() - rows), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.MUTED)
