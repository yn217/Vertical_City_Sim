extends RefCounted
## Stopgap procedural art for the world view (building shell, facility interiors, elevators, stairs, people).
## Pure presentation: reads simulation dictionaries, never writes them. Final facility/character art is VC-12;
## this only replaces the flat boxes and dots until approved assets land.
## World units: 1 cell = 24 px, 1 storey = 64 px of which the bottom 12 px are the floor slab.

## Storey/slab heights follow the runtime floor scale (main._world_floor_step()); K scales decoration
## designed for the 64 px storey. Set once per frame with set_scale().
static var STOREY := 64.0
static var SLAB := 12.0
static var K := 1.0
const CELL := 24.0

const SKIN := [Color("#f6d7bf"), Color("#e9bf9b"), Color("#d39f78"), Color("#a8714f")]
const HAIR := [Color("#2b2320"), Color("#4a3428"), Color("#7a5232"), Color("#c99a5b"), Color("#1d2433"), Color("#8c8f99")]
const SUIT := [Color("#2f3b52"), Color("#3a3f48"), Color("#454c5c"), Color("#28364a")]
const CASUAL := [Color("#d4675e"), Color("#e3a33d"), Color("#5f9e6e"), Color("#4f86c6"), Color("#9a6fb8"), Color("#e07fa0"), Color("#62b3b0")]
const PANTS := [Color("#2d3442"), Color("#4b5568"), Color("#6b5a48"), Color("#33465e")]


static func set_scale(storey: float, slab: float) -> void:
	STOREY = storey
	SLAB = slab
	K = (storey - slab) / 52.0


static func _night(color: Color, night: float, amount: float = 0.7) -> Color:
	return color.lerp(Color("#141d2c"), night * amount)


static func _hash(value: int) -> int:
	var h := value * 2654435761
	h = (h ^ (h >> 13)) & 0x7fffffff
	return h


# ---------------------------------------------------------------- building shell

## Interior back wall + ceiling for every built floor cell that no facility covers, plus slabs, columns,
## outer walls and the roof parapet. `covered` maps "floor:cell" for cells under a facility.
static func paint_shell(c: CanvasItem, sim, center_x: float, line_of: Callable, night: float, covered: Dictionary, view: Rect2, detail: bool) -> void:
	# Run-based: one rect per contiguous built run for wall/slab, per-cell work only for details and only
	# inside the visible world rect `view`.
	var floors: Array = sim.floors.keys()
	floors.sort()
	var slab_top := Color("#c9a25a").lerp(Color("#e0b765"), night)
	var slab_body := Color("#2a3648").lerp(Color("#141c29"), night)
	var steel := Color("#33435a").lerp(Color("#162033"), night)
	var first_cell := clampi(int(floor((view.position.x - center_x) / CELL)) + 32 - 1, 0, sim.width - 1)
	var last_cell := clampi(int(ceil((view.end.x - center_x) / CELL)) + 32 + 1, 0, sim.width - 1)
	for floor_number in floors:
		var line: float = line_of.call(int(floor_number))
		if line - STOREY - 16.0 > view.end.y or line < view.position.y:
			continue
		var row: Array = sim.floors[floor_number]
		var underground := int(floor_number) < 0
		var above: Array = sim.floors.get(int(floor_number) + (2 if int(floor_number) == -1 else 1), [])
		# Unleased storey space reads as a lit, empty tenant floor (warm walls, bare floor), dimmer at night.
		# Empty (unleased) storey space: bare concrete shell, not a flat beige panel.
		var wall := Color("#a7adb3").lerp(Color("#2f3238"), night * 0.75) if not underground else Color("#7f8287").lerp(Color("#25272b"), night)
		var cell := first_cell
		while cell <= last_cell:
			if int(row[cell]) == 0:
				cell += 1
				continue
			var run_start := cell
			while cell <= last_cell and int(row[cell]) != 0:
				cell += 1
			var run_end := cell - 1
			var x0 := center_x + float(run_start - 32) * CELL
			var x1 := center_x + float(run_end - 32 + 1) * CELL
			var width := x1 - x0
			c.draw_rect(Rect2(Vector2(x0, line - STOREY), Vector2(width, STOREY - SLAB)), wall)
			c.draw_rect(Rect2(Vector2(x0, line - SLAB), Vector2(width, SLAB)), slab_body)
			c.draw_rect(Rect2(Vector2(x0, line - SLAB), Vector2(width, maxf(1.0, 1.5 * K))), slab_top)
			# Outer walls only at the real ends of the built row.
			if run_start == 0 or int(row[run_start - 1]) == 0:
				c.draw_rect(Rect2(Vector2(x0 - 8.0 * K, line - STOREY - 4.0 * K), Vector2(9.0 * K, STOREY + 4.0 * K)), steel)
				c.draw_rect(Rect2(Vector2(x0 - 8.0 * K, line - STOREY - 4.0 * K), Vector2(1.5 * K, STOREY + 4.0 * K)), slab_top * Color(1, 1, 1, 0.7))
			if run_end == sim.width - 1 or int(row[run_end + 1]) == 0:
				c.draw_rect(Rect2(Vector2(x1 - 1.0 * K, line - STOREY - 4.0 * K), Vector2(9.0 * K, STOREY + 4.0 * K)), steel)
				c.draw_rect(Rect2(Vector2(x1 + 6.5 * K, line - STOREY - 4.0 * K), Vector2(1.5 * K, STOREY + 4.0 * K)), slab_top * Color(1, 1, 1, 0.7))
			for run_cell in range(run_start, run_end + 1):
				var x := center_x + float(run_cell - 32) * CELL
				if (run_cell % 4) == 0:
					c.draw_rect(Rect2(Vector2(x - 2.0 * K, line - STOREY), Vector2(4.0 * K, STOREY - SLAB)), steel)
				if not underground and (above.is_empty() or int(above[run_cell]) == 0):
					c.draw_rect(Rect2(Vector2(x - 1.0, line - STOREY - 8.0 * K), Vector2(CELL + 2.0, 8.0 * K)), steel)
					c.draw_rect(Rect2(Vector2(x - 1.0, line - STOREY - 8.0 * K), Vector2(CELL + 2.0, maxf(1.0, 1.5 * K))), slab_top)
					if detail:
						c.draw_line(Vector2(x, line - STOREY - 14.0 * K), Vector2(x + CELL, line - STOREY - 14.0 * K), steel.lightened(0.2), 1.0)
						c.draw_line(Vector2(x + 2.0, line - STOREY - 14.0 * K), Vector2(x + 2.0, line - STOREY - 8.0 * K), steel.lightened(0.2), 1.0)
				if detail and not covered.has("%d:%d" % [int(floor_number), run_cell]):
					# Corridor glass: reflection streak, skirting, ceiling light, mullion.
					# Continuous window band (back-wall glazing) with a sky reflection, so an empty run reads as one open floor.
					var sky := Color("#a9d3ee").lerp(Color("#16223f"), night)
					c.draw_rect(Rect2(Vector2(x, line - STOREY + 5.0 * K), Vector2(CELL, 18.0 * K)), sky)
					c.draw_rect(Rect2(Vector2(x, line - STOREY + 5.0 * K), Vector2(CELL, 5.0 * K)), sky.lightened(0.18))
					if (run_cell % 3) == 0:
						c.draw_line(Vector2(x + 4.0, line - STOREY + 21.0 * K), Vector2(x + 12.0, line - STOREY + 7.0 * K), Color(1, 1, 1, 0.35 * (1.0 - night)), 1.5)
					if night > 0.3:
						# Dark glass picks up the distant city: a few small reflected lights.
						var hh := _hash(run_cell * 53 + int(floor_number) * 197)
						for dot in 2:
							if ((hh >> (dot * 5)) % 3) == 0:
								var dx := 3.0 + float((hh >> (dot * 3 + 2)) % 16)
								var dy := 10.0 + float((hh >> (dot * 4 + 1)) % 10)
								c.draw_rect(Rect2(Vector2(x + dx, line - STOREY + dy * K), Vector2(2.0, 1.5 * K)), Color(1.0, 0.84, 0.55, 0.45 * night))
					c.draw_rect(Rect2(Vector2(x, line - STOREY + 23.0 * K), Vector2(CELL, 1.5 * K)), wall.darkened(0.2))
					c.draw_rect(Rect2(Vector2(x, line - SLAB - 6.0 * K), Vector2(CELL, 6.0 * K)), Color("#857a6a").lerp(Color("#2e2a24"), night * 0.75))
					c.draw_rect(Rect2(Vector2(x, line - SLAB - 3.0 * K), Vector2(CELL, 3.0 * K)), wall.darkened(0.25))
					c.draw_rect(Rect2(Vector2(x + 7.0, line - STOREY + 1.0 * K), Vector2(10.0, 1.5 * K)), Color(1.0, 0.85, 0.55, 0.35 + night * 0.4))
					c.draw_rect(Rect2(Vector2(x + CELL - 1.0, line - STOREY), Vector2(1.0, STOREY - SLAB)), steel)


## Low-detail facility for far zoom: wall, lit window band and floor strip only.
static func paint_facility_lod(c: CanvasItem, facility: Dictionary, definition: Dictionary, rect: Rect2, night: float) -> void:
	var id := str(definition.get("id", facility.get("definitionId", "")))
	var state := str(facility.get("state", "Operating"))
	var palette := _room_palette(id)
	var lit := state in ["Operating", "BlockedAccess"]
	var dim := night * (0.12 if lit else 0.8)
	c.draw_rect(rect, _night(palette[0], dim, 0.8))
	if lit:
		c.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45)), Color(1.0, 0.86, 0.55, 0.12 + 0.1 * night))
	c.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - rect.size.y * 0.3), Vector2(rect.size.x, rect.size.y * 0.3)), _night(palette[1], dim, 0.8) * Color(1, 1, 1, 0.7))
	if state == "Constructing":
		c.draw_rect(rect, Color(0.95, 0.75, 0.3, 0.35))
	elif state in ["Closing", "Closed"]:
		c.draw_rect(rect, Color(0.1, 0.12, 0.16, 0.55))


# ---------------------------------------------------------------- facilities

## Draws one facility interior. `rect` is the room above the slab (bottom edge = walking surface).
static func paint_facility(c: CanvasItem, facility: Dictionary, definition: Dictionary, rect: Rect2, night: float, daylight: float) -> void:
	var id := str(definition.get("id", facility.get("definitionId", "")))
	var state := str(facility.get("state", "Operating"))
	var palette := _room_palette(id)
	var wall: Color = palette[0]
	var floor_color: Color = palette[1]
	var lit := state in ["Operating", "BlockedAccess"]
	var dim := night * (0.12 if lit else 0.8)
	c.draw_rect(rect, _night(wall, dim, 0.8))
	if lit:
		# Warm light falling from the ceiling.
		for i in 4:
			c.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * (0.25 + 0.18 * float(i)))), Color(1.0, 0.86, 0.55, 0.05 + 0.04 * night))
	# Back-wall window band showing the sky (the cut-away facade is in front of the viewer).
	if not id in ["power", "water", "restroom", "security"] and rect.size.y >= 40.0:
		var sky := Color("#9fc9e6").lerp(Color("#22345a"), 1.0 - daylight)
		var band := Rect2(rect.position + Vector2(4.0, 6.0), Vector2(rect.size.x - 8.0, 16.0))
		c.draw_rect(band, sky)
		if daylight < 0.6:
			var dot_x := band.position.x + 3.0
			while dot_x < band.end.x - 2.0:
				var hy := band.position.y + 6.0 + float(_hash(int(dot_x)) % 8)
				c.draw_rect(Rect2(Vector2(dot_x, hy), Vector2(1.5, 1.5)), Color(1.0, 0.85, 0.5, 0.8))
				dot_x += 5.0 + float(_hash(int(dot_x) + 3) % 6)
		var mullion := _night(wall.darkened(0.25), dim, 0.8)
		var mx := band.position.x
		while mx < band.end.x:
			c.draw_rect(Rect2(Vector2(mx, band.position.y), Vector2(2.0, band.size.y)), mullion)
			mx += 24.0
		c.draw_rect(Rect2(band.position, Vector2(band.size.x, 2.0)), mullion)
		c.draw_rect(Rect2(Vector2(band.position.x, band.end.y - 2.0), Vector2(band.size.x, 2.0)), mullion)
	# Floor finish strip.
	c.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - 4.0), Vector2(rect.size.x, 4.0)), _night(floor_color, dim, 0.8))
	match state:
		"Constructing":
			_paint_construction(c, rect, night)
			return
		"Vacant":
			_paint_vacant(c, rect, night)
			return
		"Closing", "Closed":
			_paint_furniture(c, id, rect, dim)
			_paint_shutter(c, rect, night)
			return
	_paint_furniture(c, id, rect, dim)
	# Ceiling lights; at night operating rooms glow warm.
	var lx := rect.position.x + 12.0
	while lx < rect.end.x - 8.0:
		c.draw_rect(Rect2(Vector2(lx - 5.0, rect.position.y + 1.0), Vector2(10.0, 2.0)), Color(1.0, 0.97, 0.85, 0.9))
		lx += 24.0
	if night > 0.15 and lit:
		c.draw_rect(rect, Color(1.0, 0.78, 0.42, 0.08 * night))
	if state == "BlockedAccess":
		c.draw_rect(rect, Color(0.95, 0.62, 0.2, 0.22))
		_hazard_stripes(c, Rect2(Vector2(rect.position.x, rect.end.y - 8.0), Vector2(rect.size.x, 4.0)))


static func _room_palette(id: String) -> Array:
	match id:
		"office":
			return [Color("#efe6d6"), Color("#8f8576")]
		"cafe":
			return [Color("#efdcc0"), Color("#9c6f48")]
		"restaurant":
			return [Color("#e9d2bd"), Color("#7e5236")]
		"apartment":
			return [Color("#f1e7d6"), Color("#b08a62")]
		"convenience", "retail":
			return [Color("#f6f1e6"), Color("#c9bfae")]
		"lobby":
			return [Color("#ece8df"), Color("#cfc6b4")]
		"restroom":
			return [Color("#d5e6ee"), Color("#9fb6c2")]
		"power", "water":
			return [Color("#9aa3aa"), Color("#6c757c")]
		"security":
			return [Color("#c9d0d8"), Color("#7d8894")]
		"cleaning":
			return [Color("#dfe4dc"), Color("#98a294")]
	return [Color("#e4e8eb"), Color("#9aa4ad")]


static func _paint_furniture(c: CanvasItem, id: String, rect: Rect2, dim: float) -> void:
	var fy := rect.end.y - 4.0
	var left := rect.position.x
	var right := rect.end.x
	match id:
		"office":
			var x := left + 8.0
			var n := 0
			while x + 26.0 < right:
				_desk(c, x, fy, dim)
				n += 1
				if n % 3 == 0 and x + 60.0 < right:
					_glass_partition(c, x + 30.0, rect, dim)
				x += 34.0
			_plant(c, right - 9.0, fy, dim)
			_plant(c, left + 4.0, fy, dim)
		"cafe":
			_chalkboard(c, left + 8.0, rect.position.y + 24.0, "CAFE", dim)
			_counter(c, left + 4.0, fy, 34.0, Color("#8a5a3a"), dim)
			_espresso(c, left + 10.0, fy - 16.0, dim)
			var x := left + 48.0
			while x + 14.0 < right:
				_round_table(c, x, fy, Color("#a7744d"), dim)
				_pendant(c, x + 7.0, rect.position.y, fy - 26.0, dim)
				x += 28.0
		"restaurant":
			var x := left + 8.0
			while x + 22.0 < right - 26.0:
				_dining_table(c, x, fy, dim)
				_pendant(c, x + 11.0, rect.position.y, fy - 28.0, dim)
				x += 32.0
			_counter(c, right - 28.0, fy, 24.0, Color("#6e4a33"), dim)
		"apartment":
			_bed(c, left + 6.0, fy, dim)
			_partition(c, left + 44.0, rect, dim)
			_sofa(c, left + 52.0, fy, dim)
			_lamp(c, left + 84.0, fy, dim)
			_kitchen(c, right - 26.0, fy, dim)
			_plant(c, right - 32.0, fy, dim)
		"convenience", "retail":
			var x := left + 6.0
			var shelf_end := right - 30.0
			while x + 18.0 < shelf_end:
				_shelf(c, x, fy, dim, id == "retail")
				x += 24.0
			_register(c, right - 26.0, fy, dim)
		"lobby":
			_logo_wall(c, left + 6.0, rect.position.y + 24.0, dim)
			_glass_doors(c, right - 30.0, fy, dim)
			_reception(c, left + 10.0, fy, dim)
			_sofa(c, left + 50.0, fy, dim)
			_plant(c, right - 10.0, fy, dim)
			_plant(c, left + 44.0, fy, dim)
		"restroom":
			var x := left + 4.0
			while x + 12.0 < right:
				c.draw_rect(Rect2(Vector2(x, fy - 30.0), Vector2(12.0, 30.0)), _night(Color("#7fa9bf"), dim))
				c.draw_rect(Rect2(Vector2(x + 9.0, fy - 16.0), Vector2(2.0, 3.0)), _night(Color("#e8eef2"), dim))
				x += 15.0
		"power":
			var x := left + 6.0
			while x + 16.0 < right:
				_cabinet(c, x, fy, dim, x)
				x += 20.0
		"water":
			_tank(c, left + 6.0, fy, dim)
			_tank(c, left + 34.0, fy, dim)
			c.draw_rect(Rect2(Vector2(left + 4.0, fy - 34.0), Vector2(rect.size.x - 8.0, 3.0)), _night(Color("#4f7fa6"), dim))
		"security":
			c.draw_rect(Rect2(Vector2(left + 6.0, fy - 36.0), Vector2(rect.size.x - 12.0, 16.0)), _night(Color("#26313f"), dim))
			var mx := left + 8.0
			while mx + 10.0 < right - 6.0:
				c.draw_rect(Rect2(Vector2(mx, fy - 34.0), Vector2(10.0, 6.0)), Color("#6fc3e0").lerp(Color("#3d7f9a"), float(int(mx) % 3) / 3.0))
				c.draw_rect(Rect2(Vector2(mx, fy - 27.0), Vector2(10.0, 6.0)), Color("#8bd8a8").lerp(Color("#3d7f9a"), float(int(mx) % 2) / 2.0))
				mx += 12.0
			_counter(c, left + 10.0, fy, rect.size.x - 20.0, Color("#56606c"), dim)
		"cleaning":
			_shelf(c, left + 4.0, fy, dim, false)
			c.draw_rect(Rect2(Vector2(left + 28.0, fy - 12.0), Vector2(14.0, 10.0)), _night(Color("#e0b23a"), dim))
			c.draw_circle(Vector2(left + 31.0, fy - 1.5), 1.6, _night(Color("#333"), dim))
			c.draw_circle(Vector2(left + 39.0, fy - 1.5), 1.6, _night(Color("#333"), dim))


static func _desk(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	var wood := _night(Color("#b98a5a"), dim)
	c.draw_rect(Rect2(Vector2(x, fy - 12.0), Vector2(22.0, 2.5)), wood)
	c.draw_rect(Rect2(Vector2(x + 1.0, fy - 10.0), Vector2(2.0, 10.0)), wood.darkened(0.2))
	c.draw_rect(Rect2(Vector2(x + 14.0, fy - 10.0), Vector2(7.0, 10.0)), wood.darkened(0.1))
	c.draw_rect(Rect2(Vector2(x + 15.0, fy - 7.0), Vector2(5.0, 1.0)), wood.darkened(0.35))
	c.draw_rect(Rect2(Vector2(x + 4.0, fy - 21.0), Vector2(10.0, 7.0)), _night(Color("#2b3440"), dim))
	c.draw_rect(Rect2(Vector2(x + 5.0, fy - 20.0), Vector2(8.0, 5.0)), Color("#5aa7d6").lerp(Color("#2b3440"), dim * 0.4))
	c.draw_rect(Rect2(Vector2(x + 8.0, fy - 14.0), Vector2(2.0, 2.0)), _night(Color("#2b3440"), dim))
	# Office chair.
	var teal := _night(Color("#2f7f86"), dim)
	c.draw_rect(Rect2(Vector2(x + 24.0, fy - 16.0), Vector2(3.0, 9.0)), teal)
	c.draw_rect(Rect2(Vector2(x + 19.0, fy - 8.0), Vector2(8.0, 2.5)), teal)
	c.draw_rect(Rect2(Vector2(x + 22.0, fy - 6.0), Vector2(1.5, 5.0)), teal.darkened(0.3))
	c.draw_rect(Rect2(Vector2(x + 19.0, fy - 1.5), Vector2(8.0, 1.5)), teal.darkened(0.3))


static func _plant(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x - 3.0, fy - 6.0), Vector2(6.0, 6.0)), _night(Color("#c47a4a"), dim))
	var leaf := _night(Color("#4f9a5a"), dim)
	c.draw_circle(Vector2(x, fy - 11.0), 4.5, leaf)
	c.draw_circle(Vector2(x - 3.0, fy - 15.0), 3.0, leaf.lightened(0.1))
	c.draw_circle(Vector2(x + 3.0, fy - 16.0), 3.0, leaf.darkened(0.1))


static func _counter(c: CanvasItem, x: float, fy: float, w: float, color: Color, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, fy - 14.0), Vector2(w, 14.0)), _night(color, dim))
	c.draw_rect(Rect2(Vector2(x - 1.0, fy - 15.0), Vector2(w + 2.0, 2.5)), _night(color.lightened(0.3), dim))


static func _espresso(c: CanvasItem, x: float, y: float, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, y - 9.0), Vector2(10.0, 9.0)), _night(Color("#c0c6cc"), dim))
	c.draw_rect(Rect2(Vector2(x + 2.0, y - 7.0), Vector2(6.0, 3.0)), _night(Color("#2b3440"), dim))
	c.draw_rect(Rect2(Vector2(x + 14.0, y - 5.0), Vector2(3.0, 5.0)), _night(Color("#f2efe8"), dim))


static func _round_table(c: CanvasItem, x: float, fy: float, wood: Color, dim: float) -> void:
	var w := _night(wood, dim)
	c.draw_rect(Rect2(Vector2(x, fy - 11.0), Vector2(14.0, 2.5)), w)
	c.draw_rect(Rect2(Vector2(x + 6.0, fy - 9.0), Vector2(2.0, 8.0)), w.darkened(0.25))
	c.draw_rect(Rect2(Vector2(x + 3.0, fy - 1.5), Vector2(8.0, 1.5)), w.darkened(0.25))
	var chair := _night(Color("#5d7a5e"), dim)
	c.draw_rect(Rect2(Vector2(x - 6.0, fy - 7.0), Vector2(5.0, 2.0)), chair)
	c.draw_rect(Rect2(Vector2(x - 7.0, fy - 14.0), Vector2(2.0, 14.0)), chair)
	c.draw_rect(Rect2(Vector2(x + 15.0, fy - 7.0), Vector2(5.0, 2.0)), chair)
	c.draw_rect(Rect2(Vector2(x + 19.0, fy - 14.0), Vector2(2.0, 14.0)), chair)


static func _dining_table(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, fy - 12.0), Vector2(22.0, 3.0)), _night(Color("#f4f1ea"), dim))
	c.draw_rect(Rect2(Vector2(x + 1.0, fy - 9.0), Vector2(20.0, 4.0)), _night(Color("#e4ded2"), dim))
	c.draw_rect(Rect2(Vector2(x + 3.0, fy - 5.0), Vector2(2.0, 5.0)), _night(Color("#5b3c2a"), dim))
	c.draw_rect(Rect2(Vector2(x + 17.0, fy - 5.0), Vector2(2.0, 5.0)), _night(Color("#5b3c2a"), dim))
	c.draw_circle(Vector2(x + 7.0, fy - 13.5), 1.6, _night(Color("#ffffff"), dim))
	c.draw_circle(Vector2(x + 15.0, fy - 13.5), 1.6, _night(Color("#ffffff"), dim))


static func _pendant(c: CanvasItem, x: float, ceiling: float, bulb_y: float, dim: float) -> void:
	c.draw_line(Vector2(x, ceiling), Vector2(x, bulb_y - 3.0), _night(Color("#4a3a2c"), dim), 1.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(x - 4.0, bulb_y), Vector2(x + 4.0, bulb_y), Vector2(x + 2.0, bulb_y - 4.0), Vector2(x - 2.0, bulb_y - 4.0)]), _night(Color("#2f2a26"), dim))
	c.draw_circle(Vector2(x, bulb_y + 0.5), 1.8, Color(1.0, 0.86, 0.5, 0.95))


static func _bed(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, fy - 8.0), Vector2(32.0, 6.0)), _night(Color("#f4f1ea"), dim))
	c.draw_rect(Rect2(Vector2(x + 10.0, fy - 9.0), Vector2(22.0, 5.0)), _night(Color("#6f93c4"), dim))
	c.draw_rect(Rect2(Vector2(x, fy - 2.0), Vector2(32.0, 2.0)), _night(Color("#8a6446"), dim))
	c.draw_rect(Rect2(Vector2(x - 1.0, fy - 18.0), Vector2(3.0, 18.0)), _night(Color("#8a6446"), dim))
	c.draw_rect(Rect2(Vector2(x + 2.0, fy - 11.0), Vector2(7.0, 3.0)), _night(Color("#ffffff"), dim))


static func _sofa(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	var color := _night(Color("#c26b5a"), dim)
	c.draw_rect(Rect2(Vector2(x, fy - 15.0), Vector2(26.0, 7.0)), color.darkened(0.1))
	c.draw_rect(Rect2(Vector2(x, fy - 9.0), Vector2(26.0, 6.0)), color)
	c.draw_rect(Rect2(Vector2(x - 2.0, fy - 11.0), Vector2(3.0, 9.0)), color.darkened(0.2))
	c.draw_rect(Rect2(Vector2(x + 25.0, fy - 11.0), Vector2(3.0, 9.0)), color.darkened(0.2))
	c.draw_rect(Rect2(Vector2(x + 1.0, fy - 3.0), Vector2(2.0, 3.0)), _night(Color("#3b2c22"), dim))
	c.draw_rect(Rect2(Vector2(x + 23.0, fy - 3.0), Vector2(2.0, 3.0)), _night(Color("#3b2c22"), dim))


static func _lamp(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	c.draw_line(Vector2(x, fy), Vector2(x, fy - 22.0), _night(Color("#3e3e3e"), dim), 1.2)
	c.draw_colored_polygon(PackedVector2Array([Vector2(x - 5.0, fy - 22.0), Vector2(x + 5.0, fy - 22.0), Vector2(x + 3.0, fy - 28.0), Vector2(x - 3.0, fy - 28.0)]), Color("#f6deb0").lerp(Color("#ffd27a"), dim))


static func _kitchen(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, fy - 13.0), Vector2(22.0, 13.0)), _night(Color("#e9ecef"), dim))
	c.draw_rect(Rect2(Vector2(x, fy - 14.0), Vector2(22.0, 2.0)), _night(Color("#8b939a"), dim))
	c.draw_rect(Rect2(Vector2(x + 2.0, fy - 34.0), Vector2(18.0, 9.0)), _night(Color("#e9ecef"), dim))
	c.draw_line(Vector2(x + 11.0, fy - 12.0), Vector2(x + 11.0, fy - 1.0), _night(Color("#b8c0c7"), dim), 1.0)


static func _partition(c: CanvasItem, x: float, rect: Rect2, dim: float) -> void:
	c.draw_rect(Rect2(Vector2(x, rect.position.y + 24.0), Vector2(2.0, rect.size.y - 28.0)), _night(Color("#d7c9b2"), dim))


static func _shelf(c: CanvasItem, x: float, fy: float, dim: float, apparel: bool) -> void:
	var frame := _night(Color("#9aa3ab"), dim)
	c.draw_rect(Rect2(Vector2(x, fy - 30.0), Vector2(18.0, 30.0)), _night(Color("#dfe3e6"), dim))
	for i in 4:
		var sy := fy - 4.0 - float(i) * 7.5
		c.draw_rect(Rect2(Vector2(x, sy), Vector2(18.0, 1.5)), frame)
		var item_x := x + 1.5
		var n := 0
		while item_x < x + 16.0:
			var colors := CASUAL
			var item: Color = colors[(_hash(int(x) * 7 + i * 13 + n) % colors.size())]
			if apparel:
				c.draw_rect(Rect2(Vector2(item_x, sy - 6.0), Vector2(3.0, 6.0)), _night(item, dim))
				item_x += 4.0
			else:
				c.draw_rect(Rect2(Vector2(item_x, sy - 4.5), Vector2(2.5, 4.5)), _night(item, dim))
				item_x += 3.5
			n += 1


static func _register(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	_counter(c, x, fy, 22.0, Color("#8e98a1"), dim)
	c.draw_rect(Rect2(Vector2(x + 4.0, fy - 21.0), Vector2(8.0, 6.0)), _night(Color("#2b3440"), dim))
	c.draw_rect(Rect2(Vector2(x + 5.0, fy - 20.0), Vector2(6.0, 3.0)), Color("#7bdd9d").lerp(Color("#2b3440"), dim * 0.4))


static func _reception(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	_counter(c, x, fy, 30.0, Color("#6a5847"), dim)
	c.draw_rect(Rect2(Vector2(x + 4.0, fy - 10.0), Vector2(22.0, 2.0)), Color("#d8b56a"))


static func _cabinet(c: CanvasItem, x: float, fy: float, dim: float, seed_x: float) -> void:
	c.draw_rect(Rect2(Vector2(x, fy - 34.0), Vector2(16.0, 34.0)), _night(Color("#5b6670"), dim * 0.5))
	c.draw_rect(Rect2(Vector2(x + 1.0, fy - 33.0), Vector2(14.0, 32.0)), _night(Color("#6e7a85"), dim * 0.5), false, 1.0)
	var blink := int(Time.get_ticks_msec() / 400.0 + seed_x) % 3
	for i in 3:
		var on := (i == blink)
		c.draw_rect(Rect2(Vector2(x + 3.0 + float(i) * 4.0, fy - 30.0), Vector2(2.5, 2.5)), Color("#7bdd9d") if on else Color("#2f4a3a"))
	for i in 4:
		c.draw_rect(Rect2(Vector2(x + 3.0, fy - 24.0 + float(i) * 5.0), Vector2(10.0, 1.5)), _night(Color("#46515b"), dim * 0.5))
	c.draw_colored_polygon(PackedVector2Array([Vector2(x + 8.0, fy - 14.0), Vector2(x + 5.0, fy - 9.0), Vector2(x + 8.0, fy - 9.0), Vector2(x + 7.0, fy - 5.0), Vector2(x + 11.0, fy - 11.0), Vector2(x + 8.0, fy - 11.0)]), Color("#f5c66c"))


static func _tank(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	var body := _night(Color("#7fa6c4"), dim * 0.5)
	c.draw_rect(Rect2(Vector2(x, fy - 28.0), Vector2(22.0, 26.0)), body)
	c.draw_circle(Vector2(x + 11.0, fy - 28.0), 11.0, body)
	c.draw_rect(Rect2(Vector2(x + 2.0, fy - 2.0), Vector2(3.0, 2.0)), _night(Color("#3b4650"), dim))
	c.draw_rect(Rect2(Vector2(x + 17.0, fy - 2.0), Vector2(3.0, 2.0)), _night(Color("#3b4650"), dim))
	c.draw_rect(Rect2(Vector2(x + 4.0, fy - 20.0), Vector2(3.0, 14.0)), Color(1, 1, 1, 0.25))


static func _paint_construction(c: CanvasItem, rect: Rect2, night: float) -> void:
	c.draw_rect(rect, _night(Color("#c9c2b4"), night, 0.75))
	var pole := _night(Color("#8a8f96"), night, 0.6)
	var x := rect.position.x + 4.0
	while x < rect.end.x:
		c.draw_rect(Rect2(Vector2(x, rect.position.y + 2.0), Vector2(2.0, rect.size.y - 2.0)), pole)
		x += 20.0
	for y in [rect.position.y + 14.0, rect.position.y + 32.0]:
		c.draw_rect(Rect2(Vector2(rect.position.x + 2.0, y), Vector2(rect.size.x - 4.0, 2.0)), pole)
	var diag := rect.position.x + 4.0
	while diag + 20.0 <= rect.end.x:
		c.draw_line(Vector2(diag, rect.position.y + 32.0), Vector2(diag + 20.0, rect.position.y + 14.0), pole, 1.2)
		diag += 20.0
	c.draw_rect(Rect2(rect.position + Vector2(2.0, 2.0), rect.size - Vector2(4.0, 4.0)), Color(0.22, 0.55, 0.42, 0.18))
	_hazard_stripes(c, Rect2(Vector2(rect.position.x, rect.end.y - 6.0), Vector2(rect.size.x, 4.0)))


static func _paint_vacant(c: CanvasItem, rect: Rect2, night: float) -> void:
	var sign_rect := Rect2(Vector2(rect.get_center().x - 22.0, rect.position.y + 24.0), Vector2(44.0, 12.0))
	c.draw_rect(sign_rect, _night(Color("#fff7df"), night, 0.5))
	c.draw_rect(sign_rect, _night(Color("#d19b4a"), night, 0.4), false, 1.0)
	c.draw_string(ThemeDB.fallback_font, sign_rect.position + Vector2(0, 9.5), "FOR RENT", HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x, 8, _night(Color("#9a6a24"), night, 0.4))


static func _paint_shutter(c: CanvasItem, rect: Rect2, night: float) -> void:
	c.draw_rect(rect, Color(0.12, 0.14, 0.18, 0.55 + night * 0.2))
	var y := rect.position.y + 3.0
	while y < rect.end.y:
		c.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(1, 1, 1, 0.08), 1.0)
		y += 4.0


static func _hazard_stripes(c: CanvasItem, rect: Rect2) -> void:
	c.draw_rect(rect, Color("#f2c14e"))
	var x := rect.position.x
	while x < rect.end.x:
		var x2 := minf(x + 4.0, rect.end.x)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, rect.end.y), Vector2(x2, rect.position.y), Vector2(minf(x2 + 3.0, rect.end.x), rect.position.y), Vector2(minf(x + 3.0, rect.end.x), rect.end.y)]), Color("#2b2b2b"))
		x += 8.0


# ---------------------------------------------------------------- transport

## Shaft: dark well with rails, a landing door on each served floor and a car with sliding doors.
static func paint_shaft(c: CanvasItem, shaft: Dictionary, x: float, line_of: Callable, car_floor_line: float, night: float, riders: int, waiting: Dictionary = {}) -> void:
	var top: float = line_of.call(int(shaft.top)) - STOREY
	var bottom: float = line_of.call(int(shaft.bottom)) - SLAB
	var well := Rect2(Vector2(x, top), Vector2(48.0, bottom - top))
	var gold := Color("#d9b26a").lerp(Color("#f0c878"), night)
	# Glass-fronted hoistway (mockup style): sky-tinted glass by day, deep blue at night, with a reflection
	# streak, guide rails, hoist cables and a machine-room cap on top.
	var glass_top := Color("#7fa9cc").lerp(Color("#0f1a2e"), night)
	var glass_low := Color("#5c86ab").lerp(Color("#0b1424"), night)
	c.draw_polygon(PackedVector2Array([well.position, Vector2(well.end.x, well.position.y), well.end, Vector2(well.position.x, well.end.y)]), PackedColorArray([glass_top, glass_top, glass_low, glass_low]))
	c.draw_rect(Rect2(Vector2(x + 6.0, top), Vector2(2.0, well.size.y)), Color("#4b5d74").lerp(Color("#22304a"), night))
	c.draw_rect(Rect2(Vector2(x + 40.0, top), Vector2(2.0, well.size.y)), Color("#4b5d74").lerp(Color("#22304a"), night))
	var streak := Color(1, 1, 1, 0.16 * (1.0 - night) + 0.04)
	c.draw_colored_polygon(PackedVector2Array([Vector2(x + 12.0, top), Vector2(x + 20.0, top), Vector2(x + 34.0, bottom), Vector2(x + 26.0, bottom)]), streak)
	c.draw_rect(Rect2(Vector2(x - 3.0, top - 14.0 * K), Vector2(54.0, 9.0 * K)), Color("#3a4a60").lerp(Color("#151e2e"), night))
	c.draw_rect(Rect2(Vector2(x - 3.0, top - 14.0 * K), Vector2(54.0, 1.5 * K)), Color(gold, 0.8))
	c.draw_rect(Rect2(Vector2(x - 3.0, top - 6.0), Vector2(3.0, well.size.y + 6.0)), Color("#1a2536"))
	c.draw_rect(Rect2(Vector2(x + 48.0, top - 6.0), Vector2(3.0, well.size.y + 6.0)), Color("#1a2536"))
	c.draw_rect(Rect2(Vector2(x - 1.0, top - 6.0), Vector2(1.5, well.size.y + 6.0)), Color(gold, 0.55 + 0.35 * night))
	c.draw_rect(Rect2(Vector2(x + 48.5, top - 6.0), Vector2(1.5, well.size.y + 6.0)), Color(gold, 0.55 + 0.35 * night))
	var stops: Array = shaft.get("stops", [])
	for floor_number in range(int(shaft.bottom), int(shaft.top) + 1):
		if floor_number == 0:
			continue
		var line: float = line_of.call(floor_number)
		c.draw_rect(Rect2(Vector2(x, line - SLAB), Vector2(48.0, 3.0 * K)), _night(Color("#56636f"), night, 0.5))
		c.draw_rect(Rect2(Vector2(x, line - STOREY * 0.5), Vector2(48.0, 1.0)), Color(1, 1, 1, 0.08 + 0.04 * (1.0 - night)))
		if stops.has(floor_number):
			# Landing doors on the hoistway face (open while the car stands here with its doors open), a
			# frame, and hall-call lamps that light for the directions people are actually waiting for.
			var door_h := 34.0 * K
			var door_top := line - SLAB - door_h
			var here := int(shaft.get("floor", -999)) == floor_number and str(shaft.get("state", "")) in ["Opening", "Boarding", "DoorsOpen", "Loading", "Unloading"]
			var gap := 9.0 if here else 0.0
			var steel := _night(Color("#b9c4ce"), night, 0.55)
			c.draw_rect(Rect2(Vector2(x + 8.0, door_top - 2.0 * K), Vector2(32.0, door_h + 2.0 * K)), _night(Color("#55606c"), night, 0.5))
			c.draw_rect(Rect2(Vector2(x + 10.0, door_top), Vector2(14.0 - gap, door_h)), steel)
			c.draw_rect(Rect2(Vector2(x + 24.0 + gap, door_top), Vector2(14.0 - gap, door_h)), steel.darkened(0.06))
			c.draw_rect(Rect2(Vector2(x + 10.0, door_top), Vector2(1.0, door_h)), Color(1, 1, 1, 0.3 * (1.0 - night * 0.6)))
			if here:
				c.draw_rect(Rect2(Vector2(x + 24.0 - gap, door_top), Vector2(gap * 2.0, door_h)), Color("#ffe9bf").lerp(Color("#ffd28a"), night))
			var calls: Dictionary = waiting.get(floor_number, {})
			var up_on := int(calls.get("up", 0)) > 0
			var down_on := int(calls.get("down", 0)) > 0
			var lamp_x := x + 50.5
			var lamp_y := door_top + 4.0 * K
			c.draw_rect(Rect2(Vector2(lamp_x - 1.5, lamp_y - 4.0 * K), Vector2(5.0, 10.0 * K)), Color("#1a2230"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(lamp_x - 0.5, lamp_y - 0.5 * K), Vector2(lamp_x + 2.5, lamp_y - 0.5 * K), Vector2(lamp_x + 1.0, lamp_y - 3.0 * K)]), Color("#7fe3a0") if up_on else Color(1, 1, 1, 0.18))
			c.draw_colored_polygon(PackedVector2Array([Vector2(lamp_x - 0.5, lamp_y + 1.0 * K), Vector2(lamp_x + 2.5, lamp_y + 1.0 * K), Vector2(lamp_x + 1.0, lamp_y + 3.5 * K)]), Color("#ffb36b") if down_on else Color(1, 1, 1, 0.18))
	# Car (height follows the storey scale K).
	var car_bottom := car_floor_line - SLAB
	var ch := 44.0 * K
	var inset := 3.0 * K
	var car := Rect2(Vector2(x + 4.0, car_bottom - ch), Vector2(40.0, ch))
	var operating := str(shaft.get("lifecycle", "Operating")) == "Operating" and str(shaft.get("state", "")) != "Suspended"
	var full := riders >= int(shaft.get("capacity", 9999))
	var shell := (Color("#e07a5f") if full else gold) if operating else Color("#8a8f98")
	c.draw_rect(car.grow(3.0 * K), Color(1.0, 0.8, 0.45, 0.12 + 0.18 * night))
	c.draw_rect(car, shell)
	c.draw_rect(Rect2(car.position + Vector2(inset, inset), car.size - Vector2(inset, inset) * 2.0), Color("#ffe9bf").lerp(Color("#ffd28a"), night))
	for cable in [-4.0, 0.0, 4.0]:
		c.draw_line(Vector2(car.get_center().x + cable, top), Vector2(car.get_center().x + cable, car.position.y), Color(0.08, 0.1, 0.13, 0.55), 1.0)
	# Riders behind the glass doors.
	var shown := mini(riders, 6)
	for i in shown:
		var hx := car.position.x + 9.0 + float(i % 3) * 11.0
		var hy := car.end.y - 22.0 * K - float(i / 3) * 4.0 * K
		c.draw_circle(Vector2(hx, hy), 3.2 * K, SKIN[i % SKIN.size()])
		var outfit: Color = SUIT[i % SUIT.size()] if (i % 2) == 0 else CASUAL[(i * 3) % CASUAL.size()]
		c.draw_rect(Rect2(Vector2(hx - 3.5 * K, hy + 3.0 * K), Vector2(7.0 * K, 10.0 * K)), outfit)
		c.draw_rect(Rect2(Vector2(hx - 3.6 * K, hy - 3.4 * K), Vector2(7.2 * K, 2.2 * K)), HAIR[(i * 5) % HAIR.size()])
	var doors_open := str(shaft.get("state", "")) in ["Opening", "Boarding", "DoorsOpen", "Loading", "Unloading"]
	var door_w := 6.0 if doors_open else 17.0
	var door := Color(0.62, 0.78, 0.9, 0.45)
	c.draw_rect(Rect2(car.position + Vector2(inset, inset), Vector2(door_w, car.size.y - inset * 2.0)), door)
	c.draw_rect(Rect2(Vector2(car.end.x - inset - door_w, car.position.y + inset), Vector2(door_w, car.size.y - inset * 2.0)), door)
	c.draw_rect(car, Color("#7a5a2a"), false, 1.2 * K)
	var ind := Rect2(Vector2(car.position.x + 12.0, car.position.y - 7.0 * K), Vector2(16.0, 6.0 * K))
	c.draw_rect(ind, Color("#101826"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(ind.position.x + 3.0, ind.end.y - 0.5 * K), Vector2(ind.position.x + 7.0, ind.end.y - 0.5 * K), Vector2(ind.position.x + 5.0, ind.position.y + 0.5 * K)]), Color("#80d9ff"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(ind.position.x + 9.0, ind.position.y + 0.5 * K), Vector2(ind.position.x + 13.0, ind.position.y + 0.5 * K), Vector2(ind.position.x + 11.0, ind.end.y - 0.5 * K)]), Color("#80d9ff"))
	if riders > 6:
		c.draw_string(ThemeDB.fallback_font, car.position + Vector2(0, 12.0 * K), "+%d" % (riders - 6), HORIZONTAL_ALIGNMENT_CENTER, car.size.x, maxi(6, int(10.0 * K)), Color("#2b3440"))
	if not operating:
		# Out of service: hazard band across the car.
		_hazard_stripes(c, Rect2(Vector2(car.position.x, car.get_center().y - 4.0 * K), Vector2(car.size.x, 8.0 * K)))


static func paint_stairs(c: CanvasItem, x: float, lower_line: float, upper_line: float, operating: bool, night: float) -> void:
	var color := _night(Color("#9c6a43") if operating else Color("#c8b083"), night, 0.55)
	var rail := _night(Color("#6f7a84"), night, 0.5)
	var y1 := lower_line - SLAB
	var y2 := upper_line - SLAB
	var steps := 8
	var run := 32.0
	var x0 := x - run / 2.0
	var points := PackedVector2Array()
	points.append(Vector2(x0, y1))
	for i in steps:
		var sx := x0 + run * float(i) / float(steps)
		var sy := y1 + (y2 - y1) * float(i + 1) / float(steps)
		points.append(Vector2(sx, sy))
		points.append(Vector2(sx + run / float(steps), sy))
	points.append(Vector2(x0 + run, y1))
	c.draw_colored_polygon(points, color)
	c.draw_line(Vector2(x0, y1 - 14.0 * K), Vector2(x0 + run, y2 - 14.0 * K), rail, 1.5 * K)
	c.draw_line(Vector2(x0, y1), Vector2(x0, y1 - 14.0 * K), rail, 1.2 * K)
	c.draw_line(Vector2(x0 + run, y2), Vector2(x0 + run, y2 - 14.0 * K), rail, 1.2 * K)


# ---------------------------------------------------------------- people

## A small figure standing on `foot`. pose: "walk", "stand" or "sit". facing: -1 left, 1 right.
static func paint_person(c: CanvasItem, person_id: int, kind: String, foot: Vector2, pose: String, facing: float, phase: float, night: float, simple: bool) -> void:
	var h := _hash(person_id)
	var skin: Color = SKIN[h % SKIN.size()]
	var hair: Color = HAIR[(h >> 3) % HAIR.size()]
	var top: Color
	if kind == "worker":
		top = SUIT[(h >> 6) % SUIT.size()]
	else:
		top = CASUAL[(h >> 6) % CASUAL.size()]
	var legs_color: Color = PANTS[(h >> 9) % PANTS.size()]
	var tall := 1.0 + float((h >> 12) % 5) * 0.03
	var k := 0.35 * night
	skin = skin.lerp(Color("#2a3346"), k)
	hair = hair.lerp(Color("#2a3346"), k)
	top = top.lerp(Color("#2a3346"), k)
	legs_color = legs_color.lerp(Color("#2a3346"), k)
	if simple:
		c.draw_rect(Rect2(foot + Vector2(-3.0, -17.0 * tall), Vector2(6.0, 17.0 * tall)), top)
		c.draw_circle(foot + Vector2(0, -21.0 * tall), 3.5, skin)
		return
	# ~5 heads tall, closer to the illustrated interiors than a big-headed chibi.
	var hip := foot + Vector2(0, -12.5 * tall)
	var shoulder := foot + Vector2(0, -23.0 * tall)
	var outline := Color(0.08, 0.1, 0.14, 0.55)
	if pose == "sit":
		hip = foot + Vector2(-2.0 * facing, -8.0)
		shoulder = hip + Vector2(0, -9.0 * tall)
		var knee := hip + Vector2(6.0 * facing, 0)
		c.draw_line(hip, knee, legs_color, 3.0)
		c.draw_line(knee, knee + Vector2(0, 8.0), legs_color, 2.6)
	else:
		var swing := sin(phase) * 3.2 if pose == "walk" else 0.0
		c.draw_line(hip, foot + Vector2(swing - 1.2, 0), legs_color, 2.6)
		c.draw_line(hip, foot + Vector2(-swing + 1.2, 0), legs_color.darkened(0.15), 2.6)
		c.draw_line(foot + Vector2(swing - 1.2, 0), foot + Vector2(swing - 1.2 + 2.0 * facing, 0), Color("#2a2a2a"), 2.0)
	# Torso (slightly tapered) with an outline so figures read on any wall colour.
	var torso := PackedVector2Array([
		shoulder + Vector2(-4.0, 0), shoulder + Vector2(4.0, 0),
		hip + Vector2(3.4, 1.0), hip + Vector2(-3.4, 1.0),
	])
	c.draw_colored_polygon(torso, top)
	c.draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), outline, 1.0)
	if kind == "worker":
		c.draw_line(shoulder + Vector2(0, 0.5), shoulder + Vector2(0, 4.0), Color("#e8ecef").lerp(Color("#2a3346"), k), 1.6)
	var arm_swing := (-sin(phase) * 2.6) if pose == "walk" else 0.0
	var hand := shoulder + Vector2(arm_swing + 1.5 * facing, 8.0)
	if pose == "sit":
		hand = shoulder + Vector2(6.0 * facing, 5.0)
	c.draw_line(shoulder + Vector2(0.5 * facing, 1.0), hand, top.darkened(0.15), 2.2)
	c.draw_circle(hand, 1.1, skin)
	# Head + hair.
	var head := shoulder + Vector2(0.4 * facing, -3.6)
	c.draw_circle(head, 3.2, outline)
	c.draw_circle(head, 2.8, skin)
	c.draw_colored_polygon(PackedVector2Array([
		head + Vector2(-3.0, 0.2), head + Vector2(-2.7, -2.0), head + Vector2(0, -3.3),
		head + Vector2(2.7, -2.0), head + Vector2(3.0, 0.2), head + Vector2(-1.3 * facing, -1.2),
	]), hair)
	if (h >> 15) % 3 == 0 and kind != "worker":
		c.draw_line(head + Vector2(-3.4 * facing, -0.5), head + Vector2(-4.4 * facing, 4.5), hair, 2.0)
	c.draw_circle(head + Vector2(1.6 * facing, 0.2), 0.55, Color("#1e1e1e"))


## Seat positions matching _paint_furniture's layout: [{x, facing}] with x in world units.
static func seats(id: String, rect: Rect2) -> Array:
	var result: Array = []
	var left := rect.position.x
	var right := rect.end.x
	match id:
		"office":
			var x := left + 8.0
			while x + 26.0 < right:
				result.append({"x": x + 22.0, "facing": -1.0})
				x += 34.0
		"cafe":
			var x := left + 48.0
			while x + 14.0 < right:
				result.append({"x": x - 3.0, "facing": 1.0})
				result.append({"x": x + 17.0, "facing": -1.0})
				x += 28.0
		"restaurant":
			var x := left + 8.0
			while x + 22.0 < right - 26.0:
				result.append({"x": x - 2.0, "facing": 1.0})
				result.append({"x": x + 24.0, "facing": -1.0})
				x += 32.0
		"apartment":
			result.append({"x": left + 58.0, "facing": 1.0})
			result.append({"x": left + 70.0, "facing": -1.0})
		"lobby":
			result.append({"x": left + 56.0, "facing": 1.0})
			result.append({"x": left + 68.0, "facing": -1.0})
	return result


static func _glass_partition(c: CanvasItem, x: float, rect: Rect2, dim: float) -> void:
	var top := rect.position.y + 24.0
	c.draw_rect(Rect2(Vector2(x, top), Vector2(2.0, rect.end.y - top - 4.0)), _night(Color("#8c9aa6"), dim))
	c.draw_rect(Rect2(Vector2(x + 2.0, top), Vector2(1.0, rect.end.y - top - 4.0)), Color(0.75, 0.9, 1.0, 0.35))


static func _chalkboard(c: CanvasItem, x: float, y: float, text: String, dim: float) -> void:
	var board := Rect2(Vector2(x, y), Vector2(28.0, 13.0))
	c.draw_rect(board.grow(1.5), _night(Color("#8a5a3a"), dim))
	c.draw_rect(board, _night(Color("#2f3a33"), dim))
	c.draw_string(ThemeDB.fallback_font, board.position + Vector2(0, 10.0), text, HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 9, Color("#f4e7c4"))


static func _logo_wall(c: CanvasItem, x: float, y: float, dim: float) -> void:
	var plate := Rect2(Vector2(x, y), Vector2(40.0, 14.0))
	c.draw_rect(plate, _night(Color("#3b3026"), dim))
	for i in 4:
		var bx := plate.position.x + 4.0 + float(i) * 2.5
		var bh := 4.0 + float(i % 2) * 3.0 + float(i) * 0.6
		c.draw_rect(Rect2(Vector2(bx, plate.end.y - 3.0 - bh), Vector2(1.6, bh)), Color("#e9c77b"))
	c.draw_string(ThemeDB.fallback_font, plate.position + Vector2(15.0, 9.5), "VCS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#e9c77b"))


static func _glass_doors(c: CanvasItem, x: float, fy: float, dim: float) -> void:
	var frame := Rect2(Vector2(x, fy - 30.0), Vector2(24.0, 30.0))
	c.draw_rect(frame, Color(0.62, 0.8, 0.92, 0.35))
	c.draw_rect(frame, _night(Color("#c9a25a"), dim * 0.4), false, 1.5)
	c.draw_line(Vector2(frame.get_center().x, frame.position.y), Vector2(frame.get_center().x, frame.end.y), _night(Color("#c9a25a"), dim * 0.4), 1.2)
	c.draw_line(Vector2(frame.position.x + 3.0, frame.end.y - 4.0), Vector2(frame.position.x + 9.0, frame.position.y + 4.0), Color(1, 1, 1, 0.35), 1.0)


# ---------------------------------------------------------------- baked interiors

## Window band of a room (local design space), or an empty Rect2 when the room has none.
static func band_rect(id: String, rect: Rect2) -> Rect2:
	if id in ["power", "water", "restroom", "security"] or rect.size.y < 40.0:
		return Rect2()
	return Rect2(rect.position + Vector2(4.0, 6.0), Vector2(rect.size.x - 8.0, 16.0))


## Static part of a furnished, lit room for baking into a texture: wall (with the window band left
## transparent), warm ceiling light, mullions, floor strip, furniture and ceiling lamps. Day/night,
## sky, state overlays and people are drawn live on top.
static func paint_room_static(c: CanvasItem, id: String, rect: Rect2) -> void:
	var palette := _room_palette(id)
	var wall: Color = palette[0]
	var band := band_rect(id, rect)
	if band.has_area():
		c.draw_rect(Rect2(rect.position, Vector2(rect.size.x, band.position.y - rect.position.y)), wall)
		c.draw_rect(Rect2(Vector2(rect.position.x, band.position.y), Vector2(band.position.x - rect.position.x, band.size.y)), wall)
		c.draw_rect(Rect2(Vector2(band.end.x, band.position.y), Vector2(rect.end.x - band.end.x, band.size.y)), wall)
		c.draw_rect(Rect2(Vector2(rect.position.x, band.end.y), Vector2(rect.size.x, rect.end.y - band.end.y)), wall)
	else:
		c.draw_rect(rect, wall)
	for i in 4:
		var h := rect.size.y * (0.25 + 0.18 * float(i))
		var light := Color(1.0, 0.86, 0.55, 0.05)
		if band.has_area() and h > band.end.y - rect.position.y:
			c.draw_rect(Rect2(rect.position, Vector2(rect.size.x, band.position.y - rect.position.y)), light)
			c.draw_rect(Rect2(Vector2(rect.position.x, band.end.y), Vector2(rect.size.x, rect.position.y + h - band.end.y)), light)
		elif not band.has_area() or h <= band.position.y - rect.position.y:
			c.draw_rect(Rect2(rect.position, Vector2(rect.size.x, h)), light)
	if band.has_area():
		var mullion := wall.darkened(0.25)
		var mx := band.position.x
		while mx < band.end.x:
			c.draw_rect(Rect2(Vector2(mx, band.position.y), Vector2(2.0, band.size.y)), mullion)
			mx += 24.0
		c.draw_rect(Rect2(band.position, Vector2(band.size.x, 2.0)), mullion)
		c.draw_rect(Rect2(Vector2(band.position.x, band.end.y - 2.0), Vector2(band.size.x, 2.0)), mullion)
	c.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - 4.0), Vector2(rect.size.x, 4.0)), palette[1])
	_paint_furniture(c, id, rect, 0.0)
	var lx := rect.position.x + 12.0
	while lx < rect.end.x - 8.0:
		c.draw_rect(Rect2(Vector2(lx - 5.0, rect.position.y + 1.0), Vector2(10.0, 2.0)), Color(1.0, 0.97, 0.85, 0.9))
		lx += 24.0
