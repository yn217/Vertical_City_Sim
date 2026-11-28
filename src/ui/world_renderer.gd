extends RefCounted
## Default (non colour-assist, non VC-12 preview) world rendering, called from main._draw_world() with the
## camera transform already applied. Presentation only: reads Game.sim and main's camera/selection state,
## never mutates the simulation. Interiors and people are drawn in the 64 px "design" space and scaled to
## the runtime storey height (main._world_floor_step()), so the art follows the adopted 30 px floor scale.

const WorldPainter := preload("res://src/ui/world_painter.gd")
const Icons := preload("res://src/ui/icons.gd")
const UiTheme := preload("res://src/ui/ui_theme.gd")
const NamedPeople := preload("res://src/ui/named_people.gd")

## Rooms whose occupants sit (desks, tables, sofas) when drawn over an interior image.
const SEATED_ROOMS := ["office", "office_b", "office_a", "office_s", "cafe", "restaurant", "apartment", "security", "ramen", "izakaya", "sweets_shop", "hotel_room", "hotel_twin", "hotel_suite", "hotel_lobby"]

const CATEGORY_ICON := {
	"office": "office", "food": "food", "retail": "bag", "residential": "house", "hotel": "bed",
	"public": "public", "service": "service", "utility": "power",
}

var _main: Control
var _canvas: Control
var _zoom := 1.0
var _offset := Vector2.ZERO
var _k := 1.0
var _view := Rect2()
var _detail := true
var _name_tags: Array = []


func render(main: Control, center_x: float, area: Vector2, daylight: float, night: float) -> void:
	_main = main
	_canvas = main._static_canvas
	_zoom = main._camera_zoom
	_offset = main._camera_offset
	var sim = Game.sim
	var storey: float = main._world_floor_step()
	var slab: float = main._world_floor_thickness()
	WorldPainter.set_scale(storey, slab)
	_k = WorldPainter.K
	var line_of := func(floor_number: int) -> float: return main._floor_base_line(floor_number)
	_view = Rect2(-_offset / _zoom, _canvas.size / _zoom).grow(24.0)
	# Fine detail (corridor glass, street furniture, rooftop plant) only from the normal zoom upwards; the
	# whole-tower view stays within its draw-call budget.
	_detail = storey * _zoom >= 26.0
	var covered := {}
	for facility in sim.facilities.values():
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		for dx in int(definition.widthCells):
			covered["%d:%d" % [int(facility.floor), int(facility.x) + dx]] = true
	_paint_underground(sim, center_x, night)
	_paint_neighbours(sim, center_x, night)
	WorldPainter.paint_shell(_canvas, sim, center_x, line_of, night, covered, _view, _detail)
	_paint_entrance(sim, center_x, night)
	if _detail:
		_paint_streetscape(sim, center_x, night)
		_paint_rooftop(sim, center_x, night)
	if main._selected_floor_cell >= 0 and sim.floors.has(main._selected_floor_index):
		var sx := center_x + float(main._selected_floor_cell - 32) * 24.0
		var sline: float = main._floor_base_line(main._selected_floor_index)
		_canvas.draw_rect(Rect2(Vector2(sx - 2.0, sline - slab - 2.0), Vector2(28.0, slab + 4.0)), Color("#d19b4a"), false, 3.0)
	var facility_ids: Array = sim.facilities.keys()
	facility_ids.sort()
	var rects := {}
	for facility_id in facility_ids:
		var facility: Dictionary = sim.facilities[facility_id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var line: float = main._floor_base_line(int(facility.floor))
		var x := center_x + (float(facility.x) - 32.0) * 24.0
		var w := float(definition.widthCells) * 24.0
		var h := float(definition.heightFloors) * storey - slab
		var rect := Rect2(Vector2(x, line - h), Vector2(w, h))
		rects[int(facility_id)] = rect
		if not rect.intersects(_view):
			continue
		if rect.size.y * _zoom < FAR_STOREY_PX and str(facility.get("state", "")) != "Constructing":
			# Whole-tower view: the interior picture (mipmapped, so it stays clean when small) with a light
			# category tint keeps the mockup's "every room is lived in" look; tiny storeys use the flat LOD.
			if rect.size.y * _zoom >= FAR_PICTURE_PX and _paint_stopgap(facility, definition, rect, night):
				var tint: Color = CATEGORY_MATERIAL.get(str(definition.get("category", "")), Color("#b8c2cc"))
				_canvas.draw_rect(rect, Color(tint, 0.18 * (1.0 - night * 0.6)))
			else:
				_paint_far_lod(facility, definition, rect, night)
		elif _paint_stopgap(facility, definition, rect, night):
			pass
		elif rect.size.y * _zoom < 16.0:
			WorldPainter.paint_facility_lod(_canvas, facility, definition, rect, night)
		elif not _paint_room(facility, definition, rect, night, daylight):
			_local(rect.position)
			WorldPainter.paint_facility(_canvas, facility, definition, Rect2(Vector2.ZERO, rect.size / _k), night, daylight)
			_world()
		_canvas.draw_rect(rect.grow(0.5), Color(0.08, 0.12, 0.19, 0.55), false, maxf(1.0, 1.0 * _k))
	_paint_structure(sim, center_x, rects, night)
	_paint_storefront_signs(sim, rects, night)
	_paint_analysis(sim, rects)
	for stair in sim.stairs.values():
		var stair_x := center_x + (float(stair.x) - 32.0) * 24.0 + 12.0
		WorldPainter.paint_stairs(_canvas, stair_x, main._floor_base_line(int(stair.lower)), main._floor_base_line(int(stair.upper)), str(stair.get("lifecycle", "Operating")) == "Operating", night)
	_rects = rects
	_paint_selection(sim, center_x, rects)
	for facility_id in facility_ids:
		if (rects[int(facility_id)] as Rect2).intersects(_view):
			_paint_name_plate(sim, int(facility_id), rects[int(facility_id)])
	_paint_floor_chips(sim, night)
	_paint_analysis_legend()
	_paint_zone_labels(sim, center_x)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Facility rects (world space) from the last static pass, reused by the dynamic pass.
var _rects := {}


## Dynamic layer (main._world_overlay, redrawn every frame): elevator cars and riders, people, light spill,
## weather, effects, build preview, guide callout and EV overlay. The static layer (render) is only redrawn
## when its signature changes (camera, time bucket, facility changes, selection, tool, weather).
func render_dynamic(main: Control, center_x: float, area: Vector2, night: float) -> void:
	_main = main
	_canvas = main._world_overlay
	_zoom = main._camera_zoom
	_offset = main._camera_offset
	var sim = Game.sim
	var storey: float = main._world_floor_step()
	var slab: float = main._world_floor_thickness()
	WorldPainter.set_scale(storey, slab)
	_k = WorldPainter.K
	_view = Rect2(-_offset / _zoom, _canvas.size / _zoom).grow(24.0)
	_detail = storey * _zoom >= 26.0
	_world()
	var line_of := func(floor_number: int) -> float: return main._floor_base_line(floor_number)
	var render_ms := float(sim.time_ms) + Game.interpolation_ms()
	for shaft in sim.shafts.values():
		var shaft_x := center_x + (float(shaft.x) - 32.0) * 24.0
		var car_index: float = sim.transport.car_position(shaft, render_ms)
		var car_line: float = area.y - main._world_ground_height() - car_index * storey
		WorldPainter.paint_shaft(_canvas, shaft, shaft_x, line_of, car_line, night, shaft.get("passengers", []).size(), _waiting_by_floor(sim, int(shaft.id)))
	_paint_subway_train(sim, night)
	if _detail and night > 0.2:
		_paint_light_spill(sim, _rects, night)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## People layer (main._people_overlay): between the elevator layer and the effects layer. Redrawn every frame
## at close zoom, every third frame in the whole-tower view, and not at all while paused (see main).
func render_people(main: Control, center_x: float, night: float) -> void:
	_bind_dynamic(main, main._people_overlay)
	_paint_people(Game.sim, center_x, _rects, night)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Effects layer (main._fx_overlay, every frame): weather, completion glow, build preview, guide callout,
## EV overlay and confetti.
func render_fx(main: Control, center_x: float) -> void:
	_bind_dynamic(main, main._fx_overlay)
	var sim = Game.sim
	_paint_weather(sim)
	_paint_completion_effects(sim, _rects)
	_paint_world_event_effects(sim, _rects, center_x)
	_world()  # weather pass may leave a screen-space transform; previews draw in world space
	main._draw_build_preview(center_x)
	main._draw_guide_callout()
	main._draw_ev_overlay()
	_paint_rank_confetti(sim)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Switch to a local frame at world point `origin` scaled to the 64 px design space.
func _local(origin: Vector2) -> void:
	_canvas.draw_set_transform(_offset + origin * _zoom, 0.0, Vector2.ONE * (_zoom * _k))


func _world() -> void:
	_canvas.draw_set_transform(_offset, 0.0, Vector2.ONE * _zoom)


func _paint_entrance(sim, center_x: float, night: float) -> void:
	var floor_number := int(sim.entrance.get("floor", 1))
	if not sim.floors.has(floor_number):
		return
	var line: float = _main._floor_base_line(floor_number)
	var x := center_x + (float(sim.entrance.get("x", 32)) - 32.0) * 24.0
	var gold := Color("#d9b26a").lerp(Color("#f0c878"), night)
	# Canopy and glow just above the ground-floor entrance (decoration at the simulated entrance cell).
	var canopy_y := line - WorldPainter.STOREY + 4.0 * _k
	_canvas.draw_rect(Rect2(Vector2(x - 10.0, canopy_y - 3.0 * _k), Vector2(44.0, 3.0 * _k)), Color("#1a2536"))
	_canvas.draw_rect(Rect2(Vector2(x - 10.0, canopy_y), Vector2(44.0, maxf(1.0, 1.2 * _k))), gold)
	_canvas.draw_rect(Rect2(Vector2(x - 10.0, canopy_y), Vector2(44.0, WorldPainter.STOREY * 0.5)), Color(1.0, 0.85, 0.5, 0.06 + 0.08 * night))


## Street trees and lamps on the sidewalk beside the tower (decoration only; never on built cells).
func _paint_streetscape(sim, center_x: float, night: float) -> void:
	var ground: float = _main._floor_base_line(1)
	var row: Array = sim.floors.get(1, [])
	var first: int = sim.width
	var last := -1
	for cell in row.size():
		if int(row[cell]) != 0:
			first = mini(first, cell)
			last = maxi(last, cell)
	if last < 0:
		return
	var storm := _storm_active(sim)
	var leaf := Color("#4f8f5a").lerp(Color("#1e3a2c"), night * 0.8)
	var trunk := Color("#6b4a32").lerp(Color("#2a2018"), night * 0.7)
	for side in [-1, 1]:
		for i in 6:
			var cell: int = (first - 2 - i * 3) if side < 0 else (last + 2 + i * 3)
			var x := center_x + (float(cell) - 32.0 + 0.5) * 24.0
			if x < _view.position.x - 40.0 or x > _view.end.x + 40.0:
				continue
			# Low hedge and flower bed on every cell of the sidewalk strip (between trees and lamps).
			if _zoom >= 1.2:
				_paint_planting(x, ground, cell, night, storm)
			if i % 2 == 0:
				var s := 1.0 + float(WorldPainter._hash(cell) % 3) * 0.12
				_canvas.draw_rect(Rect2(Vector2(x - 1.5, ground - 14.0 * s), Vector2(3.0, 14.0 * s)), trunk)
				# Typhoon: crowns sway in the wind (visual only).
				var sway := sin(Time.get_ticks_msec() / 180.0 + float(cell)) * 3.5 * s if storm else 0.0
				_canvas.draw_circle(Vector2(x + sway, ground - 20.0 * s), 9.0 * s, leaf)
				_canvas.draw_circle(Vector2(x - 6.0 * s + sway * 0.8, ground - 16.0 * s), 6.0 * s, leaf.darkened(0.1))
				_canvas.draw_circle(Vector2(x + 6.0 * s + sway * 1.1, ground - 17.0 * s), 6.5 * s, leaf.lightened(0.08))
			else:
				_canvas.draw_line(Vector2(x, ground), Vector2(x, ground - 26.0), Color("#3a4656"), 1.5)
				_canvas.draw_line(Vector2(x, ground - 26.0), Vector2(x + 6.0, ground - 26.0), Color("#3a4656"), 1.5)
				var glow := Color(1.0, 0.86, 0.55, 0.25 + 0.6 * night)
				_canvas.draw_circle(Vector2(x + 6.0, ground - 25.0), 2.0, Color(1.0, 0.9, 0.65, 0.5 + 0.5 * night))
				if night > 0.2:
					_canvas.draw_circle(Vector2(x + 6.0, ground - 24.0), 9.0, Color(glow, 0.12 * night))
	_paint_plaza(first, last, ground, center_x, night)


## Plaza furniture on the sidewalk either side of the tower (decoration only, never on built cells): an
## abstract ring sculpture on a plinth, benches, a bus stop, bike racks and flower tubs between the trees.
func _paint_plaza(first: int, last: int, ground: float, center_x: float, night: float) -> void:
	var metal := Color("#c9d1d9").lerp(Color("#4c5562"), night * 0.75)
	var dark := Color("#3a4656").lerp(Color("#1b222c"), night * 0.6)
	var wood := Color("#b58a5e").lerp(Color("#3a2c22"), night * 0.75)
	var stone := Color("#d8d2c6").lerp(Color("#4a4a50"), night * 0.8)
	for side in [-1, 1]:
		for i in 6:
			var cell_f: float = (float(first) - 3.5 - float(i) * 3.0) if side < 0 else (float(last) + 3.5 + float(i) * 3.0)
			var x := center_x + (cell_f - 32.0 + 0.5) * 24.0
			if x < _view.position.x - 40.0 or x > _view.end.x + 40.0:
				continue
			var kind := (i + (0 if side < 0 else 2)) % 5
			if i == 0 and side < 0:
				# Ring sculpture on a stone plinth, lit from below at night.
				_canvas.draw_rect(Rect2(Vector2(x - 6.0, ground - 5.0), Vector2(12.0, 5.0)), stone)
				_canvas.draw_rect(Rect2(Vector2(x - 6.0, ground - 5.0), Vector2(12.0, 0.8)), stone.lightened(0.15))
				_canvas.draw_arc(Vector2(x, ground - 14.0), 7.0, 0.0, TAU, 28, metal, 2.2)
				_canvas.draw_arc(Vector2(x, ground - 14.0), 4.2, PI * 0.2, PI * 1.6, 20, Color("#d9b26a").lerp(Color("#f0c878"), night), 1.6)
				if night > 0.2:
					_canvas.draw_circle(Vector2(x, ground - 12.0), 12.0, Color(1.0, 0.85, 0.55, 0.10 * night))
				continue
			match kind:
				0:  # bench
					_canvas.draw_rect(Rect2(Vector2(x - 7.0, ground - 4.0), Vector2(14.0, 1.4)), wood)
					_canvas.draw_rect(Rect2(Vector2(x - 7.0, ground - 7.5), Vector2(14.0, 1.2)), wood.darkened(0.1))
					_canvas.draw_rect(Rect2(Vector2(x - 6.0, ground - 7.5), Vector2(0.9, 7.5)), dark)
					_canvas.draw_rect(Rect2(Vector2(x + 5.1, ground - 7.5), Vector2(0.9, 7.5)), dark)
				1:  # bus stop
					_canvas.draw_rect(Rect2(Vector2(x - 0.6, ground - 22.0), Vector2(1.2, 22.0)), dark)
					_canvas.draw_circle(Vector2(x, ground - 22.0), 3.2, Color("#2f7fd1").lerp(Color("#1c3d66"), night * 0.5))
					_canvas.draw_circle(Vector2(x, ground - 22.0), 2.0, Color(1, 1, 1, 0.9 - 0.3 * night))
					_canvas.draw_rect(Rect2(Vector2(x + 3.0, ground - 14.0), Vector2(10.0, 14.0)), Color(0.75, 0.88, 0.95, 0.35))
					_canvas.draw_rect(Rect2(Vector2(x + 3.0, ground - 14.5), Vector2(11.0, 1.2)), dark)
				2:  # flower tub
					_canvas.draw_rect(Rect2(Vector2(x - 5.0, ground - 5.0), Vector2(10.0, 5.0)), stone.darkened(0.1))
					var leaf := Color("#5c9a55").lerp(Color("#1e3a2c"), night * 0.8)
					_canvas.draw_circle(Vector2(x - 2.0, ground - 6.5), 3.0, leaf)
					_canvas.draw_circle(Vector2(x + 2.2, ground - 6.8), 3.2, leaf.lightened(0.06))
					var flowers := [Color("#f28ab2"), Color("#ffd24a"), Color("#ffffff")]
					for j in 4:
						_canvas.draw_circle(Vector2(x - 3.0 + float(j) * 2.0, ground - 8.0 + float(j % 2)), 0.9, (flowers[j % 3] as Color).lerp(Color("#3a3a4a"), night * 0.6))
				3:  # bike rack with a bike
					for j in 3:
						_canvas.draw_arc(Vector2(x - 5.0 + float(j) * 5.0, ground - 2.5), 2.5, PI, TAU, 8, metal, 1.0)
					_canvas.draw_arc(Vector2(x - 3.5, ground - 2.8), 2.6, 0.0, TAU, 12, dark, 0.8)
					_canvas.draw_arc(Vector2(x + 3.5, ground - 2.8), 2.6, 0.0, TAU, 12, dark, 0.8)
					_canvas.draw_line(Vector2(x - 3.5, ground - 2.8), Vector2(x, ground - 6.0), Color("#d9534f").lerp(Color("#4a2020"), night * 0.6), 1.0)
					_canvas.draw_line(Vector2(x, ground - 6.0), Vector2(x + 3.5, ground - 2.8), Color("#d9534f").lerp(Color("#4a2020"), night * 0.6), 1.0)
				_:  # bollards
					for j in 3:
						var bx := x - 5.0 + float(j) * 5.0
						_canvas.draw_rect(Rect2(Vector2(bx - 0.9, ground - 4.5), Vector2(1.8, 4.5)), metal.darkened(0.1))
						if night > 0.3:
							_canvas.draw_circle(Vector2(bx, ground - 4.2), 0.8, Color(1.0, 0.9, 0.7, night))


## Ground cross-section (decoration): a thin road surface on the ground line and layered soil below it, so
## basement storeys read as dug into the ground like the mockup's B1-B3, plus a concrete retaining wall
## around each built basement run. Drawn over main's flat site bands, under the building shell.
func _paint_underground(sim, center_x: float, night: float) -> void:
	_world()
	var ground: float = _main._floor_base_line(1)
	var depth := float(maxi(0, -sim.floor_index(sim.min_floor))) * WorldPainter.STOREY + 240.0
	var left := _view.position.x
	var width := _view.size.x
	# Ground cross-section: topsoil, clay, gravel and bedrock strata with gently waving boundaries, and a
	# service layer (water / gas / cable conduits) just under the road. Decoration only.
	var strata := [Color("#8c7658"), Color("#a88b62"), Color("#8e887c"), Color("#6c6762")]
	var tops := [0.0, 0.22, 0.5, 0.78]
	_canvas.draw_rect(Rect2(Vector2(left, ground), Vector2(width, depth + 40.0)), (strata[0] as Color).lerp(Color("#211d1a"), night * 0.8))
	for layer in range(1, strata.size()):
		var color: Color = (strata[layer] as Color).lerp(Color("#15120f"), night * 0.8)
		var base_y: float = ground + depth * float(tops[layer])
		var pts := PackedVector2Array()
		var step := 32.0
		var x0 := floorf(left / step) * step
		var xw := x0
		while xw <= _view.end.x + step:
			pts.append(Vector2(xw, base_y + sin(xw * 0.013 + float(layer) * 1.7) * 6.0 + sin(xw * 0.031) * 3.0))
			xw += step
		pts.append(Vector2(xw, ground + depth + 40.0))
		pts.append(Vector2(x0, ground + depth + 40.0))
		_canvas.draw_colored_polygon(pts, color)
	# Utility conduits run along the street, i.e. into the screen: show them as pipe cross-sections (water,
	# gas, cable) in small clusters, so they do not read as road lanes.
	var service_y := ground + 20.0
	var pipe_colors := [Color("#4f86c6"), Color("#d9a441"), Color("#7d8a96")]
	var px := floorf(left / 150.0) * 150.0
	while px < _view.end.x:
		for i in pipe_colors.size():
			var c := Vector2(px + 40.0 + float(i) * 7.0, service_y + float(i % 2) * 5.0)
			_canvas.draw_circle(c, 3.0, Color("#3a3128").lerp(Color("#0d0b09"), night * 0.7))
			_canvas.draw_circle(c, 2.3, (pipe_colors[i] as Color).lerp(Color("#15120f"), night * 0.7))
			_canvas.draw_circle(c + Vector2(-0.7, -0.7), 0.8, Color(1, 1, 1, 0.35 * (1.0 - night)))
		px += 150.0
	var soil_low: Color = (strata[2] as Color).lerp(Color("#15120f"), night * 0.8)
	if _detail:
		var pebble := soil_low.darkened(0.25)
		var x := floorf(left / 23.0) * 23.0
		while x < _view.end.x:
			var h := WorldPainter._hash(int(x))
			var y := ground + 10.0 + float(h % 97)
			_canvas.draw_circle(Vector2(x + float((h >> 7) % 17), y), 1.0 + float((h >> 3) % 3) * 0.6, pebble)
			x += 23.0
	# Sidewalk paving, kerb and a two-lane road in front of the tower (cross-section, decoration only).
	# Thin surface layers (paving, kerb, asphalt, base course) so basement storeys read as underground,
	# not as rooms standing beside a road.
	var paving := Color("#b9b3a7").lerp(Color("#3b3d43"), night * 0.85)
	_canvas.draw_rect(Rect2(Vector2(left, ground), Vector2(width, 3.0)), paving)
	var joint := floorf(left / 12.0) * 12.0
	while joint < _view.end.x:
		_canvas.draw_rect(Rect2(Vector2(joint, ground), Vector2(0.6, 3.0)), Color(0, 0, 0, 0.12))
		joint += 12.0
	_canvas.draw_rect(Rect2(Vector2(left, ground + 3.0), Vector2(width, 1.2)), Color("#d6d9dc").lerp(Color("#4a4f58"), night))
	_canvas.draw_rect(Rect2(Vector2(left, ground + 4.2), Vector2(width, 4.5)), Color("#3c424c").lerp(Color("#191c22"), night))
	_canvas.draw_rect(Rect2(Vector2(left, ground + 8.7), Vector2(width, 1.5)), Color("#6c6f74").lerp(Color("#24262a"), night))
	_paint_subway_tunnel(sim, night)
	# Retaining walls around built basement storeys.
	var wall := Color("#6d7178").lerp(Color("#2a2d33"), night)
	for floor_number in sim.floors:
		if int(floor_number) >= 0:
			continue
		var row: Array = sim.floors[floor_number]
		var line: float = _main._floor_base_line(int(floor_number))
		var cell := 0
		while cell < row.size():
			if int(row[cell]) == 0:
				cell += 1
				continue
			var start := cell
			while cell < row.size() and int(row[cell]) != 0:
				cell += 1
			var x0 := center_x + (float(start) - 32.0) * 24.0
			var x1 := center_x + (float(cell) - 32.0) * 24.0
			var pad := 6.0 * _k
			_canvas.draw_rect(Rect2(Vector2(x0 - pad - 4.0 * _k, line - WorldPainter.STOREY), Vector2(x1 - x0 + 2.0 * pad + 8.0 * _k, WorldPainter.STOREY + pad)), wall)


## City subway line under the street (scenery, not a facility): a long tunnel below the lowest storey the lot
## allows, so it never overlaps any basement the player can build; trains run through it (dynamic layer).
func _subway_tunnel_rect(sim) -> Rect2:
	# Just below the lowest built storey (re-anchors deeper when the player digs deeper).
	var lowest := 1
	for floor_number in sim.floors:
		lowest = mini(lowest, int(floor_number))
	var bottom: float = _main._floor_base_line(lowest)
	return Rect2(Vector2(_view.position.x - 40.0, bottom + 14.0), Vector2(_view.size.x + 80.0, 26.0))


func _paint_subway_tunnel(sim, night: float) -> void:
	var tunnel := _subway_tunnel_rect(sim)
	var lining := Color("#8a8f96").lerp(Color("#2a2d33"), night * 0.8)
	_canvas.draw_rect(tunnel.grow(4.0), lining.darkened(0.25))
	_canvas.draw_rect(tunnel, Color("#2c3038").lerp(Color("#121419"), night * 0.6))
	_canvas.draw_rect(Rect2(tunnel.position, Vector2(tunnel.size.x, 2.0)), lining)
	_canvas.draw_rect(Rect2(Vector2(tunnel.position.x, tunnel.end.y - 4.0), Vector2(tunnel.size.x, 4.0)), lining.darkened(0.1))
	# Rails and tunnel lights.
	_canvas.draw_rect(Rect2(Vector2(tunnel.position.x, tunnel.end.y - 5.5), Vector2(tunnel.size.x, 1.0)), Color("#b9bec6").lerp(Color("#5a5f68"), night * 0.5))
	var lx := floorf(tunnel.position.x / 60.0) * 60.0
	while lx < tunnel.end.x:
		_canvas.draw_rect(Rect2(Vector2(lx, tunnel.position.y + 3.0), Vector2(6.0, 1.5)), Color(1.0, 0.92, 0.7, 0.85))
		_canvas.draw_circle(Vector2(lx + 3.0, tunnel.position.y + 6.0), 5.0, Color(1.0, 0.9, 0.65, 0.07))
		lx += 60.0


func _paint_subway_train(sim, night: float) -> void:
	var tunnel := _subway_tunnel_rect(sim)
	if not tunnel.intersects(_view):
		return
	_world()
	var period := 16.0
	var clock := Time.get_ticks_msec() / 1000.0
	var cycle := int(floor(clock / period))
	var t := fmod(clock, period) / period
	var direction := 1.0 if cycle % 2 == 0 else -1.0
	var train_w := 4.0 * 62.0
	var span := tunnel.size.x + train_w * 2.0
	var head := tunnel.position.x - train_w + span * t if direction > 0.0 else tunnel.end.x + train_w - span * t
	var body := Color("#e9edf2").lerp(Color("#8a93a0"), night * 0.4)
	var stripe := Color("#2fa36b")
	var window := Color(1.0, 0.95, 0.8, 0.95) if night > 0.2 else Color("#9fc3dd")
	for car in 4:
		var x0: float = head - direction * float(car) * 62.0 - (60.0 if direction > 0.0 else 0.0)
		var car_rect := Rect2(Vector2(x0, tunnel.position.y + 6.0), Vector2(60.0, 14.0))
		_canvas.draw_rect(car_rect, body)
		_canvas.draw_rect(Rect2(Vector2(x0, car_rect.end.y - 4.0), Vector2(60.0, 2.0)), stripe)
		_canvas.draw_rect(car_rect, body.darkened(0.35), false, 1.0)
		for w in 5:
			_canvas.draw_rect(Rect2(Vector2(x0 + 5.0 + float(w) * 11.0, car_rect.position.y + 3.0), Vector2(7.0, 5.0)), window)
	if night > 0.2:
		var front := head if direction > 0.0 else head - train_w
		_canvas.draw_circle(Vector2(front, tunnel.position.y + 14.0), 10.0, Color(1.0, 0.95, 0.75, 0.18))


## Hazy neighbouring buildings either side of the tower (decoration only, not part of the site or the sim),
## so the street reads as a city block like the mockup instead of a lone tower on an empty plain.
func _paint_neighbours(sim, center_x: float, night: float) -> void:
	_world()
	var ground: float = _main._floor_base_line(1)
	var first: int = sim.width
	var last := -1
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		for cell in row.size():
			if int(row[cell]) != 0:
				first = mini(first, cell)
				last = maxi(last, cell)
	if last < 0:
		return
	var storey := WorldPainter.STOREY
	# Camera centre in world x: neighbours lag behind it (parallax) so the street has depth when panning.
	var cam_x := (_canvas.size.x * 0.5 - _offset.x) / _zoom
	var sky := Color("#9fc4e4").lerp(Color("#1a2440"), night)
	# Back row (hazier, slower) then the near row. Desaturated towards the sky so the player's tower stays the focus.
	for layer in [1, 0]:
		var parallax: float = 0.55 if layer == 1 else 0.82
		var shift := (cam_x - center_x) * (1.0 - parallax)
		var haze: float = 0.45 if layer == 1 else 0.18
		for side in [-1, 1]:
			var cursor: int = ((first - 2) if side < 0 else (last + 3)) + int(side) * int(layer) * 2
			for i in 6:
				var h: int = WorldPainter._hash(cursor * 7 + i * 131 + 17 + int(layer) * 977)
				var cells := 3 + h % 4
				var floors: int = 3 + (h >> 4) % 9 + int(layer) * (4 + (h >> 7) % 6)
				var left_cell: int = (cursor - cells + 1) if side < 0 else cursor
				cursor += (-(cells + 1 + (h >> 9) % 2)) if side < 0 else (cells + 1 + (h >> 9) % 2)
				var x := center_x + (float(left_cell) - 32.0) * 24.0 + shift
				var w := float(cells) * 24.0
				var top := ground - float(floors) * storey
				var rect := Rect2(Vector2(x, top), Vector2(w, ground - top))
				if not rect.intersects(_view):
					continue
				_paint_neighbour(rect, floors, (h >> 11) % 3, h, night, haze, sky)


## One neighbouring building: glass curtain wall, punched-window concrete or warm masonry, with mullions,
## a parapet, rooftop plant and lit windows at night (decoration only).
func _paint_neighbour(rect: Rect2, floors: int, style: int, h: int, night: float, haze: float, sky: Color) -> void:
	if _paint_neighbour_sprite(rect, floors, h, night, haze, sky):
		return
	var storey := WorldPainter.STOREY
	var bodies := [Color("#7f95ab"), Color("#b7b4ad"), Color("#b99c84")]
	var body: Color = (bodies[style] as Color).lerp(Color("#1c2436"), night * 0.85).lerp(sky, haze)
	var glass := Color("#c9dcec").lerp(Color("#1d2940"), night).lerp(sky, haze * 0.7)
	var frame := body.darkened(0.25)
	_canvas.draw_rect(rect, body)
	# Side shading for volume.
	_canvas.draw_rect(Rect2(Vector2(rect.end.x - rect.size.x * 0.18, rect.position.y), Vector2(rect.size.x * 0.18, rect.size.y)), Color(0, 0, 0, 0.12))
	var cells := int(rect.size.x / 24.0)
	for f in floors:
		var y := rect.position.y + float(f) * storey
		if storey * _zoom < 26.0:
			# Overview: one window band per floor.
			_canvas.draw_rect(Rect2(Vector2(rect.position.x + 3.0, y + storey * 0.22), Vector2(rect.size.x - 6.0, storey * 0.5)), Color(glass, 0.9) if night <= 0.25 else Color(1.0, 0.82, 0.52, 0.35 * night))
			continue
		match style:
			0:
				# Curtain wall: continuous glass with spandrel bands and mullions every half cell.
				_canvas.draw_rect(Rect2(Vector2(rect.position.x + 2.0, y + storey * 0.18), Vector2(rect.size.x - 4.0, storey * 0.66)), glass)
				var mx := rect.position.x + 12.0
				while mx < rect.end.x - 2.0:
					_canvas.draw_rect(Rect2(Vector2(mx, y + storey * 0.18), Vector2(1.0, storey * 0.66)), frame)
					mx += 12.0
			_:
				for c in cells:
					var wx := rect.position.x + 5.0 + float(c) * 24.0
					_canvas.draw_rect(Rect2(Vector2(wx - 1.0, y + storey * 0.22 - 1.0), Vector2(16.0, storey * 0.5 + 2.0)), frame)
					_canvas.draw_rect(Rect2(Vector2(wx, y + storey * 0.22), Vector2(14.0, storey * 0.5)), glass)
		if night > 0.25:
			for c in maxi(1, cells):
				var roll := WorldPainter._hash(h + f * 31 + c * 7) % 10
				if roll >= 5:
					continue
				var lit := Color(1.0, 0.82, 0.52) if roll < 3 else Color(0.8, 0.9, 1.0)
				var wx := rect.position.x + 5.0 + float(c) * 24.0
				_canvas.draw_rect(Rect2(Vector2(wx, y + storey * 0.24), Vector2(14.0, storey * 0.46)), Color(lit, (0.8 - haze) * night))
		elif (f + h) % 4 == 0:
			_canvas.draw_rect(Rect2(Vector2(rect.position.x + 2.0, y + storey * 0.2), Vector2(rect.size.x - 4.0, storey * 0.08)), Color(1, 1, 1, 0.18 * (1.0 - haze)))
	# Parapet, rooftop plant and an aviation light on the tall ones.
	_canvas.draw_rect(Rect2(Vector2(rect.position.x - 1.0, rect.position.y - 3.0), Vector2(rect.size.x + 2.0, 3.0)), frame)
	if (h >> 13) % 2 == 0:
		_canvas.draw_rect(Rect2(Vector2(rect.position.x + rect.size.x * 0.2, rect.position.y - 8.0), Vector2(rect.size.x * 0.3, 5.0)), frame.lightened(0.05))
	if floors >= 9:
		_canvas.draw_rect(Rect2(Vector2(rect.position.x + rect.size.x * 0.6, rect.position.y - 12.0), Vector2(2.0, 9.0)), frame)
		if night > 0.3:
			_canvas.draw_circle(Vector2(rect.position.x + rect.size.x * 0.6 + 1.0, rect.position.y - 13.0), 1.6, Color(1.0, 0.25, 0.2, 0.9 * night))
			_canvas.draw_circle(Vector2(rect.position.x + rect.size.x * 0.6 + 1.0, rect.position.y - 13.0), 5.0, Color(1.0, 0.25, 0.2, 0.18 * night))


## Rooftop plant on the highest built storey: AC units, a water tank and an aviation light.
func _paint_rooftop(sim, center_x: float, night: float) -> void:
	var top_floor := -999
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		if row.any(func(v) -> bool: return int(v) != 0):
			top_floor = maxi(top_floor, int(floor_number))
	if top_floor < 1:
		return
	var row: Array = sim.floors[top_floor]
	var first := -1
	var last := -1
	for cell in row.size():
		if int(row[cell]) != 0:
			if first < 0:
				first = cell
			last = cell
	var roof: float = _main._floor_base_line(top_floor) - WorldPainter.STOREY - 8.0 * _k
	var unit := Color("#9aa6b2").lerp(Color("#3a4656"), night * 0.6)
	var cell := first + 1
	while cell + 1 <= last:
		var x := center_x + (float(cell) - 32.0) * 24.0
		_canvas.draw_rect(Rect2(Vector2(x, roof - 9.0 * _k), Vector2(16.0, 9.0 * _k)), unit)
		_canvas.draw_circle(Vector2(x + 8.0, roof - 4.5 * _k), 3.2 * _k, unit.darkened(0.3))
		cell += 5
	var tank_x := center_x + (float(last) - 32.0 - 1.0) * 24.0
	_canvas.draw_rect(Rect2(Vector2(tank_x, roof - 16.0 * _k), Vector2(18.0, 16.0 * _k)), Color("#b9c3cc").lerp(Color("#46525e"), night * 0.6))
	var mast_x := center_x + (float(first) - 32.0 + 0.5) * 24.0
	_canvas.draw_line(Vector2(mast_x, roof), Vector2(mast_x, roof - 34.0 * _k), Color("#56636f"), 1.5)
	var blink := 0.4 + 0.6 * float(int(Time.get_ticks_msec() / 700) % 2)
	_canvas.draw_circle(Vector2(mast_x, roof - 34.0 * _k), 2.2 * _k, Color(1.0, 0.25, 0.2, blink))
	# Roof terraces of lower wings (built cell with nothing above, below the top storey): planters and trees.
	var leaf := Color("#5b9a5f").lerp(Color("#1f3a2a"), night * 0.8)
	var planter := Color("#8c7a64").lerp(Color("#2c261f"), night * 0.7)
	for floor_number in sim.floors:
		var f := int(floor_number)
		if f < 1 or f >= top_floor:
			continue
		var lower: Array = sim.floors[floor_number]
		var upper: Array = sim.floors.get(f + 1, [])
		var terrace_roof: float = _main._floor_base_line(f) - WorldPainter.STOREY - 8.0 * _k
		for c in lower.size():
			if int(lower[c]) == 0 or (not upper.is_empty() and int(upper[c]) != 0) or c % 2 != 0:
				continue
			var tx := center_x + (float(c) - 32.0) * 24.0 + 12.0
			if tx < _view.position.x - 20.0 or tx > _view.end.x + 20.0:
				continue
			_canvas.draw_rect(Rect2(Vector2(tx - 9.0, terrace_roof - 5.0 * _k), Vector2(18.0, 5.0 * _k)), planter)
			if c % 4 == 0:
				var s := 1.0 + float(WorldPainter._hash(c + f * 64) % 3) * 0.15
				_canvas.draw_rect(Rect2(Vector2(tx - 1.2, terrace_roof - 16.0 * _k * s), Vector2(2.4, 11.0 * _k * s)), Color("#6b4a32").lerp(Color("#2a2018"), night * 0.7))
				_canvas.draw_circle(Vector2(tx, terrace_roof - 19.0 * _k * s), 7.5 * _k * s, leaf)
				_canvas.draw_circle(Vector2(tx - 5.0 * _k, terrace_roof - 15.0 * _k * s), 5.0 * _k * s, leaf.darkened(0.12))
			else:
				_canvas.draw_circle(Vector2(tx - 4.0, terrace_roof - 6.0 * _k), 4.0 * _k, leaf.lightened(0.05))
				_canvas.draw_circle(Vector2(tx + 4.0, terrace_roof - 6.5 * _k), 4.5 * _k, leaf)


const QUEUE_SHOWN := 8
var _queue_overflow := {}


func _paint_people(sim, center_x: float, rects: Dictionary, night: float) -> void:
	_track_street_walkers(sim)
	if WorldPainter.STOREY * _zoom < 14.0:
		return
	var simple := _zoom * _k < 0.8
	_paint_street_walkers(sim, center_x, night, simple)
	var interp := Game.interpolation_ms() / 1000.0
	var clock := Time.get_ticks_msec() / 1000.0
	var counts := {}
	_name_tags.clear()
	# Per-facility facts computed once per pass (not once per person): definition id, picture room, seat map,
	# seated-room flag, category.
	var room_info := {}
	for facility_id in rects:
		if not sim.facilities.has(facility_id):
			continue
		var rect_f: Rect2 = rects[facility_id]
		if not rect_f.intersects(_view):
			continue
		var def_id := str(sim.facilities[facility_id].definitionId)
		var picture := _stopgap(def_id) != null
		room_info[facility_id] = [def_id, picture, [] if picture else WorldPainter.seats(def_id, Rect2(Vector2.ZERO, rect_f.size / _k)), SEATED_ROOMS.has(def_id), str(sim.definitions[def_id].get("category", ""))]
	var ids: Array = sim.persons.keys()
	ids.sort()
	for person_id in ids:
		var person: Dictionary = sim.persons[person_id]
		var state := str(person.state)
		if state in ["Outside", "Riding", "Boarding"]:
			continue
		var facing := 1.0 if (int(person_id) % 2) == 0 else -1.0
		var facility_id := int(person.get("targetFacility", 0))
		if state == "AtWork" and int(person.get("workId", 0)) != 0:
			facility_id = int(person.workId)
		elif state == "Home" and int(person.get("homeId", 0)) != 0:
			facility_id = int(person.homeId)
		if state in ["AtWork", "Home", "Using", "Arrived"]:
			var info: Array = room_info.get(facility_id, [])
			if info.is_empty():
				continue
			var rect: Rect2 = rects[facility_id]
			var slot: int = counts.get(facility_id, 0)
			counts[facility_id] = slot + 1
			var definition_id: String = info[0]
			var local_rect := Rect2(Vector2.ZERO, rect.size / _k)
			var seat_list: Array = info[2]
			var can_sit := state == "AtWork" or state == "Using" or state == "Home"
			var local_x := 0.0
			var pose := "stand"
			var image_room: bool = info[1]
			if can_sit and slot < seat_list.size():
				local_x = float(seat_list[slot].x)
				facing = float(seat_list[slot].facing)
				pose = "sit"
			elif can_sit and image_room and bool(info[3]) and (WorldPainter._hash(int(person_id) + 7) % 4) != 0:
				# Interior images have no seat map yet: seat most occupants on a drawn chair, spread evenly.
				var spots_sit := maxi(1, int((local_rect.size.x - 16.0) / 11.0))
				if slot >= spots_sit * 2:
					continue
				# Golden-ratio slots spread occupants over the whole room instead of filling from the left.
				var usable := local_rect.size.x - 20.0
				local_x = 10.0 + snappedf(fmod(float(slot) * 0.618034 + 0.31, 1.0) * usable, 11.0)
				pose = "sit"
			else:
				var extra := slot - (seat_list.size() if can_sit else 0)
				var spots := mini(4 if seat_list.size() > 0 else 12, maxi(1, int((local_rect.size.x - 16.0) / 13.0)))
				if extra >= spots:
					continue
				local_x = 10.0 + fmod(float(WorldPainter._hash(int(person_id)) % 31) * 3.0 + float(extra) * 13.0, local_rect.size.x - 20.0)
			# Props show what the person is doing there (from live state + the room they are in).
			var category: String = info[4]
			var prop := ""
			if pose == "sit" and definition_id.begins_with("office"):
				prop = "desk"
			elif pose == "sit" and category == "food":
				prop = "meal"
			elif state == "Using" and category == "retail":
				prop = "bag"
			elif str(person.kind) == "guest":
				prop = "suitcase"
			_person(int(person_id), str(person.kind), Vector2(rect.position.x + local_x * _k, rect.end.y - 4.0 * _k), pose, facing, 0.0, night, simple, prop)
			continue
		var px := float(person.x)
		var pose := "stand"
		var phase := 0.0
		if state == "Walking":
			var legs: Array = person.get("legs", [])
			var leg_index := int(person.get("legIndex", 0))
			if leg_index < legs.size() and legs[leg_index] is Dictionary and legs[leg_index].has("x"):
				var dx := float(legs[leg_index].x) - px
				if absf(dx) > 0.001:
					facing = signf(dx)
					px += signf(dx) * minf(absf(dx), sim.transport.WALK_CELLS_PER_SEC * interp)
			pose = "walk"
			phase = clock * 9.0 + float(int(person_id) % 7)
		var screen_x := center_x + (px - 32.0) * 24.0 + 12.0
		var foot_y: float = _main._floor_base_line(int(person.floor)) - WorldPainter.SLAB
		if pose != "walk":
			var spot_key := "%d:%d" % [int(person.floor), roundi(px * 2.0)]
			var stacked: int = counts.get(spot_key, 0)
			counts[spot_key] = stacked + 1
			if state == "Waiting":
				# EV hall queue: one orderly line pointing away from the shaft (towards the lot centre). Only the
				# first QUEUE_SHOWN people are drawn; the rest are counted on a badge (no invented people).
				var toward := signf(32.0 - px) if absf(32.0 - px) > 0.5 else -1.0
				var cell_left := center_x + (px - 32.0) * 24.0
				var start := cell_left - 6.0 if toward < 0.0 else cell_left + 48.0 + 6.0
				var spacing := 10.0 * maxf(_k, 0.45)
				if stacked >= QUEUE_SHOWN:
					_queue_overflow[spot_key] = [Vector2(start + toward * float(QUEUE_SHOWN) * spacing, foot_y), stacked + 1 - QUEUE_SHOWN]
					continue
				screen_x = start + toward * float(stacked) * spacing
				facing = -toward
			else:
				# Other people on the same spot form a short line instead of overlapping.
				screen_x += float((stacked + 1) / 2) * 9.0 * _k * (1.0 if stacked % 2 == 0 else -1.0)
		if not _view.has_point(Vector2(screen_x, foot_y - 4.0)):
			continue
		_person(int(person_id), str(person.kind), Vector2(screen_x, foot_y), pose, facing, phase, night, simple, "suitcase" if str(person.kind) == "guest" else "")
	for spot in _queue_overflow.values():
		var at: Vector2 = spot[0]
		var label := "+%d" % int(spot[1])
		var size := clampi(int(10.0 * _k * _zoom), 9, 14)
		var screen: Vector2 = _offset + at * _zoom
		_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var box := Rect2(screen + Vector2(-14.0, -float(size) - 14.0), Vector2(28.0, float(size) + 6.0))
		_canvas.draw_rect(box, Color(0.75, 0.2, 0.15, 0.9))
		_canvas.draw_string(ThemeDB.fallback_font, box.position + Vector2(0, float(size) + 1.0), label, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, size, Color.WHITE)
		_world()
	_queue_overflow.clear()
	_world()
	_flush_name_tags()


## Named characters: a gold marker over the head, and a name tag when zoomed in far enough to read it.
func _mark_named(person_id: int, head_top: Vector2) -> void:
	_world()
	var r := maxf(1.6, 2.2 * _k)
	var tip := head_top + Vector2(0, -2.0 * _k)
	_canvas.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -r * 2.0), tip + Vector2(r, -r), tip, tip + Vector2(-r, -r)]), Color("#f2c96b"))
	if WorldPainter.STOREY * _zoom >= PLATE_MIN_STOREY_PX:
		_name_tags.append([person_id, tip + Vector2(0, -r * 2.0)])


func _flush_name_tags() -> void:
	if _name_tags.is_empty():
		return
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	for tag in _name_tags:
		var text := NamedPeople.name_of(int(tag[0]))
		var at: Vector2 = _offset + (tag[1] as Vector2) * _zoom
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
		var box := Rect2(at + Vector2(-w * 0.5, -17.0), Vector2(w, 15.0))
		_canvas.draw_rect(box, Color(0.06, 0.1, 0.17, 0.82))
		_canvas.draw_rect(Rect2(box.position, Vector2(w, 1.5)), Color("#f2c96b"))
		_canvas.draw_string(font, box.position + Vector2(4.0, 12.0), text, HORIZONTAL_ALIGNMENT_LEFT, w, 11, Color("#f3f6fa"))
	_world()


# Street passers-by (presentation of confirmed world changes): when a simulated person enters the building
# (leaves the Outside state) or leaves it (returns to Outside / is removed), that same person is drawn walking
# along the sidewalk to / from the entrance for a moment. Only real arrivals and departures are shown, so the
# street matches the population numbers; nothing feeds back into the simulation.
const STREET_WALK_SEC := 2.6
const STREET_WALK_MAX := 36
var _street_sim: Object = null
var _street_prev := {}
var _street_at_door := {}
var _street_walkers: Array = []


func _track_street_walkers(sim) -> void:
	if sim != _street_sim:
		_street_sim = sim
		_street_prev.clear()
		_street_at_door.clear()
		_street_walkers.clear()
		for id in sim.persons:
			_street_prev[id] = str(sim.persons[id].state)
		return
	var now := Time.get_ticks_msec()
	for id in sim.persons:
		var state := str(sim.persons[id].state)
		var prev: String = _street_prev.get(id, "")
		var person: Dictionary = sim.persons[id]
		if (prev == "" or prev == "Outside") and state != "Outside":
			# Arrivals by car (parking) or subway gate do not walk in along the street.
			if str(person.get("arrivalVia", "entrance")) == "entrance":
				_add_street_walker(int(id), str(person.kind), now, true)
		elif prev != "" and prev != "Outside" and state == "Outside":
			if int(person.floor) == int(sim.entrance.get("floor", 1)) and absf(float(person.x) - float(sim.entrance.get("x", 32))) < 0.5:
				_add_street_walker(int(id), str(person.kind), now, false)
		_street_prev[id] = state
		_street_at_door[id] = int(person.floor) == int(sim.entrance.get("floor", 1)) and absf(float(person.x) - float(sim.entrance.get("x", 32))) < 3.0
	for id in _street_prev.keys():
		if not sim.persons.has(id):
			# Removed visitors walk away only if they were last seen near the 1F entrance (not at a parking/gate).
			if str(_street_prev[id]) != "Outside" and bool(_street_at_door.get(id, true)):
				_add_street_walker(int(id), "visitor", now, false)
			_street_prev.erase(id)
			_street_at_door.erase(id)


func _add_street_walker(person_id: int, kind: String, now: int, arriving: bool) -> void:
	if _street_walkers.size() >= STREET_WALK_MAX:
		return
	var side := -1.0 if WorldPainter._hash(person_id * 31 + 7) % 2 == 0 else 1.0
	_street_walkers.append([person_id, kind, now, side, arriving])


func _paint_street_walkers(sim, center_x: float, night: float, simple: bool) -> void:
	if _street_walkers.is_empty():
		return
	var now := Time.get_ticks_msec()
	var entrance_floor := int(sim.entrance.get("floor", 1))
	var foot_y: float = _main._floor_base_line(entrance_floor) - 1.0
	# Walk to the building's edge on that side, then along the sidewalk; start just outside the facade.
	var row: Array = sim.floors.get(entrance_floor, [])
	var first := 0
	var last := row.size() - 1
	while first < row.size() and int(row[first]) == 0:
		first += 1
	while last > 0 and int(row[last]) == 0:
		last -= 1
	var kept: Array = []
	for walker in _street_walkers:
		var t := float(now - int(walker[2])) / 1000.0 / STREET_WALK_SEC
		if t >= 1.0:
			continue
		kept.append(walker)
		var side: float = walker[3]
		var edge_x := center_x + ((float(first) - 32.0) * 24.0 - 6.0 if side < 0.0 else (float(last + 1) - 32.0) * 24.0 + 6.0)
		var far_x := edge_x + side * 150.0
		var u := t if bool(walker[4]) else 1.0 - t
		# Arriving: far -> edge; leaving: edge -> far. Hidden while "inside" the facade span.
		var x := lerpf(far_x, edge_x, u)
		var facing := -side if bool(walker[4]) else side
		var lane := float(WorldPainter._hash(int(walker[0])) % 3) * 1.5
		_person(int(walker[0]), str(walker[1]), Vector2(x, foot_y + lane), "walk", facing, float(now) / 1000.0 * 9.0 + float(int(walker[0]) % 7), night, simple, "suitcase" if str(walker[1]) == "guest" else "")
	_street_walkers = kept
	_world()


func _person(person_id: int, kind: String, foot: Vector2, pose: String, facing: float, phase: float, night: float, simple: bool, prop: String = "") -> void:
	if _zoom * _k < PEOPLE_DETAIL_SCALE:
		_figure_lod(person_id, kind, foot, pose, night)
		return
	_world()  # the previous detailed figure leaves its local transform set
	if _zoom * _k >= PEOPLE_SPRITE_SCALE:
		var sprite_id := _sprite_for(person_id, kind, pose, prop)
		# 4-step walk cycle: stand -> walk -> stand -> walk2 (img2img frames on the same canvas and foot
		# point; walk2 falls back to walk when missing).
		if pose == "walk":
			var step := int(phase / PI) % 4
			if step == 3 and _person_sprite(sprite_id + "_walk2") != null:
				sprite_id += "_walk2"
			elif step % 2 == 1 and _person_sprite(sprite_id + "_walk") != null:
				sprite_id += "_walk"
		var sprite := _person_sprite(sprite_id)
		if sprite != null:
			_draw_person_sprite(sprite, foot, pose, facing, phase, night, person_id)
			if NamedPeople.is_named(person_id):
				_mark_named(person_id, foot + Vector2(0, -(27.0 if pose != "sit" else 21.0) * _k))
			return
	# Contact shadow so figures stand on the floor instead of floating over the picture.
	var shadow_w := 5.5 * _k
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0
		pts.append(foot + Vector2(cos(a) * shadow_w, sin(a) * shadow_w * 0.22))
	_canvas.draw_colored_polygon(pts, Color(0, 0, 0, 0.28 - 0.1 * night))
	match prop:
		"desk":
			_desk_prop(foot, facing, night)
		"meal":
			_meal_prop(foot, facing, night)
	_figure(person_id, kind, foot, pose, facing, phase, night)
	_carried_prop(prop, foot, facing, night)
	if NamedPeople.is_named(person_id):
		_mark_named(person_id, foot + Vector2(0, -(27.0 if pose != "sit" else 20.0) * _k))


## One figure style at every zoom (about five heads tall, matching the illustrated interiors): shoes, two legs
## or a skirt, a torso with jacket/shirt details, swinging arms, a head with one of five hair styles, and a face
## when zoomed in. Look comes from a stable hash of the person id (named people use their signature colours).
## Presentation only.
func _figure(person_id: int, kind: String, foot: Vector2, pose: String, facing: float, phase: float, night: float) -> void:
	var h := WorldPainter._hash(person_id)
	var dim := 0.35 * night
	var shade := Color("#2a3346")
	var k := _k
	var detail := _zoom * _k >= 0.9
	var named := NamedPeople.is_named(person_id)
	var look: Array = NamedPeople.look_of(person_id) if named else []
	var style := (h >> 12) % 10
	var top: Color
	var shirt := Color(0, 0, 0, 0)
	if kind == "worker":
		if style < 5:
			top = WorldPainter.SUIT[(h >> 6) % WorldPainter.SUIT.size()]
			shirt = Color("#eef2f5")
		elif style < 8:
			top = [Color("#f2f4f6"), Color("#cfe0f2"), Color("#e8e1d4")][(h >> 6) % 3]
		else:
			top = [Color("#b9a68a"), Color("#8a96a6"), Color("#6f6a7e")][(h >> 6) % 3]
			shirt = Color("#f3f1ec")
	else:
		top = WorldPainter.CASUAL[(h >> 6) % WorldPainter.CASUAL.size()]
	if named:
		top = look[0]
	top = top.lerp(shade, dim)
	var skin: Color = WorldPainter.SKIN[h % WorldPainter.SKIN.size()].lerp(shade, dim)
	var hair: Color = (look[2] if named else WorldPainter.HAIR[(h >> 3) % WorldPainter.HAIR.size()]).lerp(shade, dim)
	var pants: Color = (look[1] if named else WorldPainter.PANTS[(h >> 9) % WorldPainter.PANTS.size()]).lerp(shade, dim)
	var shoe := Color("#2a2622").lerp(shade, dim)
	var tall := 0.92 + float((h >> 15) % 5) * 0.04
	var skirt := (kind != "worker" and ((h >> 18) % 3) == 0) or (kind == "worker" and ((h >> 18) % 5) == 0)
	var hair_style := (h >> 20) % 5
	var sitting := pose == "sit"
	var leg_len := 10.5 * k * tall
	var torso_len := 8.5 * k * tall
	var hip := foot + Vector2(0, -leg_len)
	if sitting:
		# Chair: seat, backrest behind the person, and a stem.
		var chair := Color("#3b3f48").lerp(shade, dim)
		hip = foot + Vector2(-1.5 * facing * k, -6.5 * k)
		_canvas.draw_rect(Rect2(hip + Vector2(-4.0 * k, 0.4 * k), Vector2(8.0 * k, 1.6 * k)), chair)
		_canvas.draw_rect(Rect2(hip + Vector2((-4.4 if facing > 0.0 else 3.0) * k, -8.0 * k), Vector2(1.4 * k, 8.4 * k)), chair)
		_canvas.draw_rect(Rect2(Vector2(hip.x - 0.6 * k, hip.y + 2.0 * k), Vector2(1.2 * k, foot.y - hip.y - 2.0 * k)), chair.darkened(0.2))
		# Thighs forward, shins down.
		var knee := hip + Vector2(5.0 * facing * k, 0.4 * k)
		_canvas.draw_line(hip, knee, pants, 2.6 * k)
		_canvas.draw_line(knee, Vector2(knee.x, foot.y - 0.6 * k), pants, 2.2 * k)
		_canvas.draw_rect(Rect2(Vector2(knee.x - 0.6 * k + 0.8 * facing * k, foot.y - 1.0 * k), Vector2(2.4 * k, 1.0 * k)), shoe)
	elif skirt:
		var swing := sin(phase) * 1.0 * k if pose == "walk" else 0.0
		_canvas.draw_colored_polygon(PackedVector2Array([hip + Vector2(-2.6 * k, 0), hip + Vector2(2.6 * k, 0), hip + Vector2(3.4 * k, 5.0 * k), hip + Vector2(-3.4 * k, 5.0 * k)]), pants)
		for side in [-1.0, 1.0]:
			var leg_x: float = side * 1.2 * k + swing * side
			_canvas.draw_line(Vector2(foot.x + leg_x, hip.y + 5.0 * k), Vector2(foot.x + leg_x, foot.y - 0.8 * k), skin, 1.3 * k)
			_canvas.draw_rect(Rect2(Vector2(foot.x + leg_x - 0.8 * k, foot.y - 1.0 * k), Vector2(1.9 * k, 1.0 * k)), shoe)
	else:
		var stride := sin(phase) * 2.2 * k if pose == "walk" else 0.0
		for side in [-1.0, 1.0]:
			var foot_x: float = foot.x + side * 1.3 * k + stride * side
			_canvas.draw_line(hip + Vector2(side * 1.2 * k, 0), Vector2(foot_x, foot.y - 0.8 * k), pants if side < 0.0 else pants.darkened(0.12), 2.2 * k)
			_canvas.draw_rect(Rect2(Vector2(foot_x - 1.0 + 0.6 * facing * k, foot.y - 1.1 * k), Vector2(2.4 * k, 1.1 * k)), shoe)
	# Torso (slightly tapered) with shirt / tie or a cardigan opening.
	var shoulder := hip + Vector2(0, -torso_len)
	var torso := PackedVector2Array([shoulder + Vector2(-3.2 * k, 0), shoulder + Vector2(3.2 * k, 0), hip + Vector2(2.7 * k, 0.6 * k), hip + Vector2(-2.7 * k, 0.6 * k)])
	_canvas.draw_colored_polygon(torso, top)
	if shirt.a > 0.0:
		_canvas.draw_colored_polygon(PackedVector2Array([shoulder + Vector2(-1.3 * k, 0), shoulder + Vector2(1.3 * k, 0), shoulder + Vector2(0, 3.6 * k)]), shirt.lerp(shade, dim))
		_canvas.draw_line(shoulder + Vector2(0, 0.6 * k), shoulder + Vector2(0, 3.8 * k), Color("#34405a").lerp(shade, dim), 0.8 * k)
	elif kind == "worker":
		_canvas.draw_line(shoulder + Vector2(0, 0.4 * k), shoulder + Vector2(0, 4.6 * k), Color("#34405a").lerp(shade, dim), 0.8 * k)
	# Backpack for some visitors (tourists), drawn behind the shoulder on the side facing away.
	if kind == "visitor" and (h >> 7) % 5 == 0 and not sitting:
		_canvas.draw_rect(Rect2(shoulder + Vector2((-5.0 if facing > 0.0 else 2.6) * k, 0.8 * k), Vector2(2.4 * k, 5.0 * k)), Color("#3f6f9e").lerp(shade, dim))
	# Arms: swing while walking, reach forward when seated.
	var arm_swing := -sin(phase) * 2.0 * k if pose == "walk" else 0.0
	var hand := shoulder + Vector2(1.6 * facing * k + arm_swing, 7.4 * k)
	if sitting:
		hand = shoulder + Vector2(5.2 * facing * k, 4.6 * k)
	_canvas.draw_line(shoulder + Vector2(1.8 * facing * k, 0.6 * k), hand, top.darkened(0.12), 1.8 * k)
	_canvas.draw_circle(hand, 0.9 * k, skin)
	# Head and hair.
	var head := shoulder + Vector2(0.3 * facing * k, -3.1 * k)
	var r := 2.7 * k
	if hair_style == 4:
		_canvas.draw_rect(Rect2(head + Vector2(-2.9 * k, -1.2 * k), Vector2(5.8 * k, 5.6 * k)), hair)
	elif hair_style == 2:
		_canvas.draw_line(head + Vector2(-2.2 * facing * k, -0.6 * k), head + Vector2(-3.6 * facing * k, 3.4 * k), hair, 1.8 * k)
	_canvas.draw_circle(head, r, skin)
	_canvas.draw_colored_polygon(PackedVector2Array([
		head + Vector2(-r, 0.4 * k), head + Vector2(-r * 0.92, -r * 0.7), head + Vector2(0, -r * 1.15),
		head + Vector2(r * 0.92, -r * 0.7), head + Vector2(r, 0.4 * k), head + Vector2(-1.2 * facing * k, -r * 0.45),
	]), hair)
	if hair_style == 1:
		for side in [-1.0, 1.0]:
			_canvas.draw_rect(Rect2(head + Vector2(side * r - (1.0 * k if side > 0.0 else 0.0), -0.4 * k), Vector2(1.0 * k, 3.2 * k)), hair)
	elif hair_style == 3:
		_canvas.draw_circle(head + Vector2(-0.6 * facing * k, -r * 1.2), 1.3 * k, hair)
	if detail:
		var eye := head + Vector2(1.2 * facing * k, 0.2 * k)
		_canvas.draw_circle(eye, 0.42 * k, Color("#1e1e1e"))
		_canvas.draw_circle(eye + Vector2(-1.5 * facing * k, 0), 0.38 * k, Color("#1e1e1e"))


## Gold frame around the selected facility's whole storey, like the mockup's highlighted floor.
func _paint_selection(sim, center_x: float, rects: Dictionary) -> void:
	_world()
	var selected_id: int = _main._selected_facility_id
	if not rects.has(selected_id) or not sim.facilities.has(selected_id):
		return
	var floor_number := int(sim.facilities[selected_id].floor)
	var row: Array = sim.floors.get(floor_number, [])
	var first := -1
	var last := -1
	for cell in row.size():
		if int(row[cell]) != 0:
			if first < 0:
				first = cell
			last = cell
	var line: float = _main._floor_base_line(floor_number)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 350.0)
	if first >= 0:
		var band := Rect2(Vector2(center_x + float(first - 32) * 24.0 - 3.0, line - WorldPainter.STOREY - 1.0), Vector2(float(last - first + 1) * 24.0 + 6.0, WorldPainter.STOREY + 2.0))
		_canvas.draw_rect(band.grow(2.0), Color(1.0, 0.82, 0.4, 0.18 + 0.12 * pulse), false, 4.0)
		_canvas.draw_rect(band, Color("#f2c96b"), false, 2.0)
	var rect: Rect2 = rects[selected_id]
	_canvas.draw_rect(rect.grow(1.5), Color("#ffe3a0"), false, 2.0)


## Facility names only from the close-up zoom: at overview/normal zoom they cover the interiors.
const PLATE_MIN_STOREY_PX := 66.0


func _paint_name_plate(sim, facility_id: int, rect: Rect2) -> void:
	var definition: Dictionary = sim.definitions[str(sim.facilities[facility_id].definitionId)]
	var name_text := Locale.translate_text(str(definition.get("name", "施設")))
	# Screen-space text so the label stays readable at the 30 px storey.
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var screen_pos := _offset + rect.position * _zoom
	var screen_w := rect.size.x * _zoom
	var font := ThemeDB.fallback_font
	var size := clampi(int(11.0 * _zoom * _k * 1.6), 9, 13)
	var storey_px := rect.size.y * _zoom
	# Overview: names would cover the interiors, so only a small category marker is drawn (the selected
	# facility keeps its name). Full plates appear from the normal zoom upwards.
	if storey_px < PLATE_MIN_STOREY_PX and facility_id != int(_main._selected_facility_id):
		_world()
		return
	var plate_w := minf(screen_w - 4.0, font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 10.0)
	var plate := Rect2(screen_pos + Vector2(2.0, 2.0), Vector2(plate_w, float(size) + 5.0))
	_canvas.draw_rect(plate, Color(0.06, 0.1, 0.17, 0.72))
	_canvas.draw_rect(Rect2(plate.position, Vector2(3.0, plate.size.y)), _category_color(definition))
	_canvas.draw_string(font, plate.position + Vector2(6.0, float(size) + 1.0), name_text, HORIZONTAL_ALIGNMENT_LEFT, plate_w - 6.0, size, Color("#f3f6fa"))
	_world()


## Storey chips pinned to the left edge: floor number plus an icon and the main facility on that floor.
## Floor ruler sits right of main's tool rail (44 px buttons at x 8).
const RULER_X := 60.0


func _paint_floor_chips(sim, night: float) -> void:
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var target := int(_main._floor_selector.value) if _main._active_tool != "select" and is_instance_valid(_main._floor_selector) else 0
	var selected_floor := 0
	if sim.facilities.has(_main._selected_facility_id):
		selected_floor = int(sim.facilities[_main._selected_facility_id].floor)
	var main_facility := {}
	for facility in sim.facilities.values():
		var floor_number := int(facility.floor)
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var width := int(definition.widthCells)
		if not main_facility.has(floor_number) or width > int(main_facility[floor_number].width):
			main_facility[floor_number] = {"width": width, "name": str(definition.get("name", "")), "category": str(definition.get("category", ""))}
	var storey_px := WorldPainter.STOREY * _zoom
	# Use wide chips (icon + facility name) only when they clear the tower's left edge.
	var leftmost: int = sim.width
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		for cell in row.size():
			if int(row[cell]) != 0:
				leftmost = mini(leftmost, cell)
				break
	var tower_left := _offset.x + (_canvas.size.x / 2.0 + float(leftmost - 32) * 24.0 - 10.0) * _zoom
	var tall := storey_px >= 40.0 and tower_left > RULER_X + 120.0
	var font := ThemeDB.fallback_font
	# Short storeys: label every 2nd/5th/10th storey counted from 1F (plus the build target and the selected floor).
	var stride := 1
	for candidate in [1, 2, 5, 10]:
		stride = candidate
		if storey_px * float(candidate) >= 28.0:
			break
	for floor_number in range(sim.min_floor, sim.max_floor + 1):
		if floor_number == 0:
			continue
		if stride > 1 and posmod(sim.floor_index(floor_number) - sim.floor_index(1), stride) != 0 and floor_number not in [target, selected_floor]:
			continue
		# Only built storeys get a chip (the build target too, so the player sees where a click lands).
		if not sim.floors.has(floor_number) and floor_number != target:
			continue
		var y: float = (_main._floor_base_line(floor_number) - WorldPainter.STOREY * 0.5) * _zoom + _offset.y
		if y < 12.0 or y > _canvas.size.y - 4.0:
			continue
		var label := "%dF" % floor_number if floor_number > 0 else "B%d" % -floor_number
		var info: Dictionary = main_facility.get(floor_number, {})
		var chip_h := clampf(storey_px - 6.0, 22.0, 52.0)
		var chip_w := 112.0 if tall and not info.is_empty() else 46.0
		var chip := Rect2(Vector2(RULER_X, y - chip_h / 2.0), Vector2(chip_w, chip_h))
		var active := floor_number == target
		var selected := floor_number == selected_floor
		var fill := UiTheme.ACCENT if active else Color(1, 1, 1, 0.93)
		var accent: Color = UiTheme.CATEGORY_COLORS.get(str(info.get("category", "")), UiTheme.BORDER)
		_canvas.draw_style_box(UiTheme.pill(fill, 10, 0.0), chip)
		_canvas.draw_rect(Rect2(chip.position + Vector2(0, 4), Vector2(4, chip.size.y - 8)), accent)
		if selected:
			_canvas.draw_style_box(UiTheme.box(Color(0, 0, 0, 0), UiTheme.HIGHLIGHT.darkened(0.1), 10, 2, 0), chip.grow(1.0))
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(chip.end.x + 2.0, y - 6.0), Vector2(chip.end.x + 9.0, y), Vector2(chip.end.x + 2.0, y + 6.0)]), Color("#f2c96b"))
		if chip_w > 46.0:
			var ink := Color.WHITE if active else UiTheme.TEXT
			_canvas.draw_string(font, Vector2(chip.position.x + 10.0, y - 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
			var icon_name: String = CATEGORY_ICON.get(str(info.category), "grid")
			Icons.paint(_canvas, icon_name, Rect2(Vector2(chip.position.x + 10.0, y + 3.0), Vector2(14, 14)), accent.darkened(0.2), 1.5)
			_canvas.draw_string(font, Vector2(chip.position.x + 28.0, y + 15.0), Locale.translate_text(str(info.name)), HORIZONTAL_ALIGNMENT_LEFT, chip_w - 32.0, 14, ink if active else UiTheme.MUTED)
		else:
			_canvas.draw_string(font, Vector2(chip.position.x + 2.0, y + 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, chip_w, 16, Color.WHITE if active else UiTheme.TEXT)
	_world()


# ---------------------------------------------------------------- backdrop

var _skylines := {}
const SKYLINE_BASE := 0.63  # waterline / city base height ratio in skyline_*.png (y ~ 445 of 704)


## Screen-space skyline panorama behind the tower, cross-faded between day/dusk/night by in-game time.
## Returns false when the generated backdrop assets are missing so main falls back to its flat sky.
func draw_backdrop(main: Control, area: Vector2, horizon_y: float) -> bool:
	if _skylines.is_empty():
		for variant in ["day", "dusk", "night"]:
			var path := "res://assets/ui/world/skyline_%s.png" % variant
			if ResourceLoader.exists(path):
				_skylines[variant] = load(path)
	if _skylines.size() < 3:
		return false
	var canvas: Control = main._static_canvas
	var hour := float(posmod(int(Game.sim.time_ms), Game.sim.DAY_MS)) / 3_600_000.0
	var weights := _sky_weights(hour)
	# The panoramas' waterline/city base sits at SKYLINE_BASE of the image height; put it on the ground line so
	# the distant city stands behind the lower floors and the sky fills the rest. The image always covers the top.
	var ground := clampf(horizon_y, area.y * 0.35, area.y + 200.0)
	var height := maxf(ground / SKYLINE_BASE, area.x * 704.0 / 1920.0)
	var width := height * 1920.0 / 704.0
	var drift := clampf(-main._camera_offset.x * 0.08 + (width - area.x) * 0.5, 0.0, maxf(0.0, width - area.x))
	var rect := Rect2(Vector2(-drift, ground - height * SKYLINE_BASE), Vector2(width, height))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	canvas.draw_rect(Rect2(Vector2.ZERO, area), Color("#141c33"))
	var first := true
	for variant in ["day", "dusk", "night"]:
		var weight: float = weights[variant]
		if weight <= 0.001:
			continue
		canvas.draw_texture_rect(_skylines[variant], rect, false, Color(1, 1, 1, 1.0 if first else weight))
		first = false
	# Soften the panorama so the tower stays the focus.
	canvas.draw_rect(Rect2(Vector2.ZERO, area), Color(0.05, 0.08, 0.16, 0.18))
	match _weather(Game.sim):
		"typhoon":
			# Heavy grey overcast over the whole backdrop (only while the event is active).
			canvas.draw_rect(Rect2(Vector2.ZERO, area), Color(0.32, 0.36, 0.42, 0.55))
		"rain":
			canvas.draw_rect(Rect2(Vector2.ZERO, area), Color(0.45, 0.5, 0.56, 0.35))
		"snow":
			canvas.draw_rect(Rect2(Vector2.ZERO, area), Color(0.82, 0.86, 0.92, 0.35))
	return true


static func _sky_weights(hour: float) -> Dictionary:
	# day 8-16, dusk ramps 16-18.5 and 5-7.5, night otherwise; layers are drawn in order day -> dusk -> night.
	var dusk := 0.0
	var night := 0.0
	if hour < 5.0 or hour >= 20.0:
		night = 1.0
	elif hour < 6.5:
		night = 1.0 - (hour - 5.0) / 1.5
		dusk = 1.0
	elif hour < 8.0:
		dusk = 1.0 - (hour - 6.5) / 1.5
	elif hour >= 16.0 and hour < 18.0:
		dusk = (hour - 16.0) / 2.0
	elif hour >= 18.0:
		dusk = 1.0
		night = (hour - 18.0) / 2.0
	return {"day": 1.0, "dusk": dusk, "night": night}


# ---------------------------------------------------------------- interior bake cache

const BAKE_SCALE := 2.0
var _interiors := {}
var _baking := {}


## Baked texture of a furnished room, or null while it is being rendered (callers fall back to LOD).
func _interior(id: String, local_size: Vector2) -> Texture2D:
	var key := "%s|%d|%d" % [id, roundi(local_size.x), roundi(local_size.y)]
	if _interiors.has(key):
		return _interiors[key]
	if not _baking.has(key):
		_baking[key] = true
		_bake.call_deferred(key, id, local_size)
	return null


func _bake(key: String, id: String, local_size: Vector2) -> void:
	if not is_instance_valid(_main):
		_baking.erase(key)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(ceili(local_size.x * BAKE_SCALE), ceili(local_size.y * BAKE_SCALE))
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := Control.new()
	painter.size = Vector2(viewport.size)
	painter.draw.connect(func() -> void:
		painter.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * BAKE_SCALE)
		WorldPainter.paint_room_static(painter, id, Rect2(Vector2.ZERO, local_size)))
	viewport.add_child(painter)
	_main.add_child(viewport)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(viewport):
		var image := viewport.get_texture().get_image()
		_interiors[key] = ImageTexture.create_from_image(image)
		viewport.queue_free()
	_baking.erase(key)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


## Detailed room: live sky band behind, baked interior, then day/night and state overlays.
func _paint_room(facility: Dictionary, definition: Dictionary, rect: Rect2, night: float, daylight: float) -> bool:
	var state := str(facility.get("state", "Operating"))
	if not state in ["Operating", "BlockedAccess", "Closing", "Closed"]:
		return false
	var id := str(definition.get("id", facility.get("definitionId", "")))
	var local_size := rect.size / _k
	var texture := _interior(id, local_size)
	if texture == null:
		WorldPainter.paint_facility_lod(_canvas, facility, definition, rect, night)
		return true
	var band := WorldPainter.band_rect(id, Rect2(Vector2.ZERO, local_size))
	if band.has_area():
		var sky := Color("#9fc9e6").lerp(Color("#22345a"), 1.0 - daylight)
		_canvas.draw_rect(Rect2(rect.position + band.position * _k, band.size * _k), sky)
		if daylight < 0.6 and _zoom * _k >= 1.1:
			var dot_x := band.position.x + 3.0
			while dot_x < band.end.x - 2.0:
				var hy := band.position.y + 6.0 + float(WorldPainter._hash(int(dot_x)) % 8)
				_canvas.draw_rect(Rect2(rect.position + Vector2(dot_x, hy) * _k, Vector2(1.5, 1.5) * _k), Color(1.0, 0.85, 0.5, 0.8))
				dot_x += 9.0 + float(WorldPainter._hash(int(dot_x) + 3) % 8)
	var lit := state in ["Operating", "BlockedAccess"]
	var shade := 1.0 - night * (0.1 if lit else 0.55)
	_canvas.draw_texture_rect(texture, rect, false, Color(shade, shade, shade * (0.97 if lit else 1.05)))
	if night > 0.15 and lit:
		_canvas.draw_rect(rect, Color(1.0, 0.78, 0.42, 0.08 * night))
	if state == "BlockedAccess":
		_canvas.draw_rect(rect, Color(0.95, 0.62, 0.2, 0.22))
	elif not lit:
		_canvas.draw_rect(rect, Color(0.12, 0.14, 0.18, 0.5 + night * 0.2))
	return true


# ---------------------------------------------------------------- stopgap interior images

## ComfyUI-generated interiors (assets/world/stopgap_interiors; owner-approved for in-game use 2026-11-27, but NOT
## VC-12/ART-01 accepted art). Used when present; procedural/baked interiors remain the fallback.
var _stopgaps := {}


func _stopgap(id: String) -> Texture2D:
	if not _stopgaps.has(id):
		var path := "res://assets/world/stopgap_interiors/%s.png" % id
		_stopgaps[id] = load(path) if ResourceLoader.exists(path) else null
	return _stopgaps[id]


## Presentation only: lights are on while the facility is open now, someone is inside, or it has no hours
## (plant rooms). Reads sim state; never changes it.
## Night only: warm light falling on the pavement in front of lit ground-floor rooms (presentation only).
func _paint_light_spill(sim, rects: Dictionary, night: float) -> void:
	var ground: float = _main._floor_base_line(1)
	for facility_id in sim.facilities:
		var facility: Dictionary = sim.facilities[facility_id]
		if not rects.has(int(facility_id)):
			continue
		if int(facility.floor) != 1 or not str(facility.get("state", "")) in ["Operating", "BlockedAccess"]:
			continue
		if not _lights_on(facility, sim.definitions[str(facility.definitionId)]):
			continue
		var rect: Rect2 = rects[int(facility_id)]
		if not rect.intersects(_view):
			continue
		for band in 4:
			var depth := 1.5 + float(band) * 1.5
			_canvas.draw_rect(Rect2(Vector2(rect.position.x - float(band) * 3.0, ground), Vector2(rect.size.x + float(band) * 6.0, depth)), Color(1.0, 0.8, 0.48, 0.16 * night / float(band + 1)))


func _lights_on(facility: Dictionary, definition: Dictionary) -> bool:
	if int(facility.get("present", 0)) > 0 or int(facility.get("inUse", 0)) > 0:
		return true
	var hours: Array = definition.get("openingIntervals", [])
	if hours.is_empty():
		return true
	var sim = Game.sim
	return sim.economy.is_open(definition, sim.minute_of_day())


## Category colour (same palette as the build bar) so facility types stay distinguishable when zoomed out:
## a tint that grows as the storey gets smaller on screen, plus a ceiling band and a floor strip.
func _category_color(definition: Dictionary) -> Color:
	var category := str(definition.get("category", ""))
	return UiTheme.CATEGORY_COLORS.get(category, UiTheme.CATEGORY_COLORS.get("management") if category == "service" else Color("#8BA3B8"))


func _paint_category_identity(definition: Dictionary, rect: Rect2, state: String) -> void:
	# Category colour now lives only in the analysis view (V); the normal view, zoomed out included, shows
	# the building itself.
	return
	# Normal view keeps the interior's own colours: only a thin category line under the ceiling. A light
	# wash appears only when storeys are tiny on screen (overview), where interiors can no longer be read.
	var color := _category_color(definition)
	var storey_px := rect.size.y * _zoom
	var far := clampf((28.0 - storey_px) / 16.0, 0.0, 1.0)
	var strength := 0.6 if state == "Vacant" else 1.0
	if far > 0.0:
		_canvas.draw_rect(rect, Color(color, 0.28 * far * strength))
	if far > 0.0:
		var band := maxf(1.5 / _zoom, rect.size.y * 0.08 * far)
		_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, band)), Color(color, 0.8 * strength * far))


## One colour temperature per category (offices cool and clean, food/retail warm, homes/hotel warm-neutral,
## plant rooms dark and industrial) so pictures from different generations sit under one lighting plan.
## Category identity comes from material grading and light colour, never from a flat overlay:
## offices blue/white/silver, homes green/cream/wood, hotel gold/beige, food orange/red, retail pink/purple,
## public green/teal, plant rooms grey/blue-grey.
const CATEGORY_GRADE := {
	"office": Color(0.86, 0.95, 1.14), "food": Color(1.14, 0.94, 0.78), "retail": Color(1.08, 0.92, 1.06),
	"residential": Color(0.92, 1.07, 0.86), "hotel": Color(1.14, 0.98, 0.76), "utility": Color(0.74, 0.8, 0.88),
	"service": Color(0.92, 0.96, 1.02), "public": Color(0.9, 1.04, 1.0), "management": Color(0.92, 0.96, 1.02),
}
## Interior light colour per category (downlights, night glow, far-zoom windows).
const CATEGORY_LIGHT := {
	"office": Color(0.8, 0.92, 1.0), "food": Color(1.0, 0.68, 0.38), "retail": Color(1.0, 0.74, 0.94),
	"residential": Color(1.0, 0.9, 0.68), "hotel": Color(1.0, 0.8, 0.46), "utility": Color(0.66, 0.82, 1.0),
	"service": Color(0.9, 0.95, 1.0), "public": Color(0.74, 1.0, 0.88), "management": Color(0.9, 0.95, 1.0),
}
## Far-zoom material colour per category (daylight).
const CATEGORY_MATERIAL := {
	"office": Color("#cfe2f4"), "food": Color("#e9a066"), "retail": Color("#e8acd2"), "residential": Color("#c8dcae"),
	"hotel": Color("#e6c98c"), "utility": Color("#8a96a5"), "service": Color("#c2ccd8"), "public": Color("#a2d8c6"),
	"management": Color("#c2ccd8"),
}
const FAR_STOREY_PX := 14.0
const FAR_PICTURE_PX := 7.0


func _paint_stopgap(facility: Dictionary, definition: Dictionary, rect: Rect2, night: float) -> bool:
	var state := str(facility.get("state", "Operating"))
	if state == "Constructing":
		return false
	var texture := _stopgap(str(definition.get("id", facility.get("definitionId", ""))))
	if texture == null:
		return false
	if _canvas.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The 160 px canvas includes the 16 px floor, i.e. the full storey including the slab.
	var image_rect := Rect2(rect.position, Vector2(rect.size.x, rect.size.y + WorldPainter.SLAB))
	var lit := state in ["Operating", "BlockedAccess"] and _lights_on(facility, definition)
	var shade := 1.0 - night * (0.04 if lit else 0.62)
	if state == "Vacant":
		shade = 0.62 - night * 0.3
	# Stable per-facility variation (presentation only): mirrored layout and warm/neutral/cool lighting picked
	# from the facility id, so long rows of the same tenant do not repeat one picture. Size and floor line are
	# unchanged; the mirror is a reflection, not a stretch.
	var variant := WorldPainter._hash(int(facility.get("id", 0)) * 7919 + 17)
	var grade: Color = CATEGORY_GRADE.get(str(definition.get("category", "")), Color(1, 1, 1))
	var jitter := 0.97 + float(variant % 7) * 0.01
	var tone := Color(grade.r * jitter, grade.g * jitter, grade.b * jitter)
	var modulate := Color(shade * tone.r, shade * (0.98 if lit else 1.0) * tone.g, shade * (0.9 if lit else 1.08) * tone.b)
	if (variant >> 4) % 2 == 1:
		# Mirror through a flipped transform (negative rect sizes are culled by the renderer).
		_canvas.draw_set_transform(_offset + Vector2(image_rect.end.x, image_rect.position.y) * _zoom, 0.0, Vector2(-_zoom, _zoom))
		_canvas.draw_texture_rect(texture, Rect2(Vector2.ZERO, image_rect.size), false, modulate)
		_world()
	else:
		_canvas.draw_texture_rect(texture, image_rect, false, modulate)
	if not bool(definition.get("roofOnly", false)):  # rooftop decks are outdoors: no ceiling shadow / downlights
		_paint_room_light(rect, lit, night, CATEGORY_LIGHT.get(str(definition.get("category", "")), Color(1.0, 0.92, 0.78)))
	_paint_category_identity(definition, rect, state)
	if bool(definition.get("roofOnly", false)) and night > 0.05:
		# Rooftop decks are outdoors and their pictures include daylight sky: darken to the night sky.
		_canvas.draw_rect(rect, Color(0.04, 0.07, 0.18, 0.68 * night))
	if night > 0.15:
		# Lit rooms glow warm against the dark facade; rooms with the lights off fall to a cool blue-grey.
		var light: Color = CATEGORY_LIGHT.get(str(definition.get("category", "")), Color(1.0, 0.76, 0.4))
		_canvas.draw_rect(rect, Color(light, 0.14 * night) if lit else Color(0.06, 0.09, 0.18, 0.35 * night))
	match state:
		"BlockedAccess":
			_canvas.draw_rect(rect, Color(0.95, 0.62, 0.2, 0.22))
		"Closing", "Closed":
			_canvas.draw_rect(rect, Color(0.12, 0.14, 0.18, 0.45 + night * 0.2))
		"Vacant":
			if rect.size.y * _zoom >= 16.0:
				_local(rect.position)
				WorldPainter._paint_vacant(_canvas, Rect2(Vector2.ZERO, rect.size / _k), night)
				_world()
	return true


# ---------------------------------------------------------------- structure (presentation only)

## Draws the frame over the rooms so the tower reads as one building rather than stacked pictures: a concrete
## slab edge on every built storey, a structural column between neighbouring rooms and a thick outer wall
## with lit/shaded faces at the real ends of each built row. Cells and storeys are exactly the simulated ones.
func _paint_structure(sim, center_x: float, rects: Dictionary, night: float) -> void:
	var concrete := Color("#d9d3c6").lerp(Color("#4a4d55"), night * 0.8)
	var concrete_dark := Color("#8f8a80").lerp(Color("#25272c"), night * 0.8)
	var column := Color("#b8b2a6").lerp(Color("#3a3d44"), night * 0.8)
	var light_face := Color(1, 1, 1, 0.35 * (1.0 - night * 0.7))
	var slab_h := maxf(1.5 / _zoom, 3.0 * _k)
	for floor_number in sim.floors:
		var line: float = _main._floor_base_line(int(floor_number))
		if line < _view.position.y or line - WorldPainter.STOREY > _view.end.y:
			continue
		var row: Array = sim.floors[floor_number]
		var cell := 0
		while cell < row.size():
			if int(row[cell]) == 0:
				cell += 1
				continue
			var start := cell
			while cell < row.size() and int(row[cell]) != 0:
				cell += 1
			var x0 := center_x + (float(start) - 32.0) * 24.0
			var x1 := center_x + (float(cell) - 32.0) * 24.0
			if x1 < _view.position.x or x0 > _view.end.x:
				continue
			# Slab edge at the floor line (top highlight, body, shadow underneath).
			_canvas.draw_rect(Rect2(Vector2(x0, line - slab_h), Vector2(x1 - x0, slab_h)), concrete)
			_canvas.draw_rect(Rect2(Vector2(x0, line - slab_h), Vector2(x1 - x0, slab_h * 0.35)), Color(1, 1, 1, 0.4 * (1.0 - night)))
			_canvas.draw_rect(Rect2(Vector2(x0, line), Vector2(x1 - x0, slab_h * 0.6)), Color(0, 0, 0, 0.28))
			# Outer walls with depth: lit face, body, shaded face.
			var wall_w := maxf(3.0 / _zoom, 7.0 * _k)
			var top := line - WorldPainter.STOREY
			for side in [0, 1]:
				var wx: float = x0 - wall_w if side == 0 else x1
				_canvas.draw_rect(Rect2(Vector2(wx, top), Vector2(wall_w, WorldPainter.STOREY)), column)
				_canvas.draw_rect(Rect2(Vector2(wx, top), Vector2(wall_w * 0.3, WorldPainter.STOREY)), light_face if side == 0 else Color(0, 0, 0, 0.18))
				_canvas.draw_rect(Rect2(Vector2(wx + wall_w * 0.7, top), Vector2(wall_w * 0.3, WorldPainter.STOREY)), Color(0, 0, 0, 0.25) if side == 0 else light_face)
				_canvas.draw_rect(Rect2(Vector2(wx, line - slab_h), Vector2(wall_w, slab_h)), concrete_dark)
	_paint_envelope(sim, center_x, night, concrete, concrete_dark)
	# Columns between side-by-side rooms (shared wall), drawn once per boundary.
	var col_w := maxf(1.5 / _zoom, 3.0 * _k)
	for facility_id in rects:
		var rect: Rect2 = rects[facility_id]
		if not rect.intersects(_view):
			continue
		var facility: Dictionary = sim.facilities[facility_id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		if int(definition.heightFloors) < 1:
			continue
		_canvas.draw_rect(Rect2(Vector2(rect.position.x - col_w * 0.5, rect.position.y), Vector2(col_w, rect.size.y)), column)
		_canvas.draw_rect(Rect2(Vector2(rect.position.x - col_w * 0.5, rect.position.y), Vector2(col_w * 0.35, rect.size.y)), light_face)
		_canvas.draw_rect(Rect2(Vector2(rect.end.x - col_w * 0.5, rect.position.y), Vector2(col_w, rect.size.y)), column)
		_canvas.draw_rect(Rect2(Vector2(rect.end.x + col_w * 0.15, rect.position.y), Vector2(col_w * 0.35, rect.size.y)), Color(0, 0, 0, 0.2))


## floor -> {"up": n, "down": n} people queued at this shaft's landings (read from sim.queues).
func _waiting_by_floor(sim, shaft_id: int) -> Dictionary:
	var out := {}
	var prefix := "%d:" % shaft_id
	for key in sim.queues:
		if not str(key).begins_with(prefix):
			continue
		var count: int = sim.queues[key].size()
		if count == 0:
			continue
		var parts := str(key).split(":")
		var entry: Dictionary = out.get(int(parts[1]), {"up": 0, "down": 0})
		entry["up" if int(parts[2]) > 0 else "down"] = int(entry["up" if int(parts[2]) > 0 else "down"]) + count
		out[int(parts[1])] = entry
	return out


## Desk with a lit monitor in front of a seated office worker (presentation only, drawn behind the figure).
func _desk_prop(foot: Vector2, facing: float, night: float) -> void:
	var dark := Color("#2a3346")
	var wood := Color("#8a6a4a").lerp(dark, 0.35 * night)
	var front_x := foot.x + facing * 6.5 * _k
	var top_y := foot.y - 9.0 * _k
	_canvas.draw_rect(Rect2(Vector2(front_x - 4.5 * _k, top_y), Vector2(9.0 * _k, 1.6 * _k)), wood)
	_canvas.draw_rect(Rect2(Vector2(front_x + (3.0 if facing > 0.0 else -4.0) * _k, top_y), Vector2(1.0 * _k, 9.0 * _k)), wood.darkened(0.3))
	var screen := Rect2(Vector2(front_x - 2.6 * _k, top_y - 5.2 * _k), Vector2(5.2 * _k, 3.8 * _k))
	_canvas.draw_rect(screen.grow(0.5 * _k), Color("#1c2230"))
	_canvas.draw_rect(screen, Color("#9fd8f5").lerp(Color("#bfe9ff"), night))
	_canvas.draw_rect(Rect2(Vector2(front_x - 0.4 * _k, top_y - 1.4 * _k), Vector2(0.8 * _k, 1.4 * _k)), Color("#1c2230"))
	if night > 0.3:
		_canvas.draw_rect(screen.grow(2.0 * _k), Color(0.6, 0.85, 1.0, 0.08 * night))


## Shared lighting over every room picture: a soft shadow under the ceiling slab, recessed downlights and a
## darker floor contact band. Same light direction and strength for every facility.
func _paint_room_light(rect: Rect2, lit: bool, night: float, light: Color = Color(1.0, 0.92, 0.78)) -> void:
	var h := rect.size.y
	if h * _zoom < 26.0:
		# Overview: one soft ceiling band instead of the full gradient (draw-call budget).
		_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, h * 0.18)), Color(0.02, 0.03, 0.06, 0.2))
		return
	var steps := 4
	for i in steps:
		var t := float(i) / float(steps)
		_canvas.draw_rect(Rect2(rect.position + Vector2(0, h * 0.22 * t), Vector2(rect.size.x, h * 0.22 / float(steps) + 0.5)), Color(0.02, 0.03, 0.06, 0.32 * (1.0 - t)))
	_canvas.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - h * 0.08), Vector2(rect.size.x, h * 0.08)), Color(0.02, 0.03, 0.06, 0.18))
	if not lit or rect.size.y * _zoom < 26.0:
		return
	var spacing := 24.0
	var x := rect.position.x + spacing * 0.5
	var glow := Color(light.lightened(0.3), 0.55 + 0.35 * night)
	while x < rect.end.x - 4.0:
		_canvas.draw_rect(Rect2(Vector2(x - 3.0 * _k, rect.position.y + 0.5 * _k), Vector2(6.0 * _k, 1.0 * _k)), glow)
		_canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 3.0 * _k, rect.position.y + 1.5 * _k), Vector2(x + 3.0 * _k, rect.position.y + 1.5 * _k),
			Vector2(x + 9.0 * _k, rect.position.y + h * 0.5), Vector2(x - 9.0 * _k, rect.position.y + h * 0.5),
		]), Color(light, 0.035 + 0.05 * night))
		x += spacing


## Building envelope (presentation only): roof slab with coping and a guard rail over every storey that has
## nothing built above it, a foundation band under the lowest storey, and contact shadows on the pavement
## either side of the ground floor.
func _paint_envelope(sim, center_x: float, night: float, concrete: Color, concrete_dark: Color) -> void:
	var storey := WorldPainter.STOREY
	var rail := Color("#c9ced4").lerp(Color("#3d434c"), night * 0.8)
	var lowest: int = sim.max_floor
	for floor_number in sim.floors:
		lowest = mini(lowest, int(floor_number))
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		var up := int(floor_number) + (2 if int(floor_number) == -1 else 1)
		var above: Array = sim.floors.get(up, [])
		var line: float = _main._floor_base_line(int(floor_number))
		var cell := 0
		while cell < row.size():
			# Runs of this storey with no storey above get a roof (not over open rooftop decks).
			if int(row[cell]) == 0 or (not above.is_empty() and int(above[cell]) != 0) or _roof_deck_at(sim, int(floor_number), cell):
				cell += 1
				continue
			var start := cell
			while cell < row.size() and int(row[cell]) != 0 and (above.is_empty() or int(above[cell]) == 0) and not _roof_deck_at(sim, int(floor_number), cell):
				cell += 1
			var x0 := center_x + (float(start) - 32.0) * 24.0 - 7.0 * _k
			var x1 := center_x + (float(cell) - 32.0) * 24.0 + 7.0 * _k
			var roof_y := line - storey
			if int(floor_number) >= 1 and Rect2(Vector2(x0, roof_y - 20.0), Vector2(x1 - x0, 24.0)).intersects(_view):
				_canvas.draw_rect(Rect2(Vector2(x0, roof_y - 5.0 * _k), Vector2(x1 - x0, 5.0 * _k)), concrete)
				_canvas.draw_rect(Rect2(Vector2(x0 - 1.5 * _k, roof_y - 7.0 * _k), Vector2(x1 - x0 + 3.0 * _k, 2.0 * _k)), concrete.lightened(0.12))
				_canvas.draw_rect(Rect2(Vector2(x0, roof_y), Vector2(x1 - x0, 1.5 * _k)), Color(0, 0, 0, 0.3))
				var rail_y := roof_y - 7.0 * _k - 9.0 * _k
				_canvas.draw_rect(Rect2(Vector2(x0, rail_y), Vector2(x1 - x0, maxf(1.0 / _zoom, 1.0 * _k))), rail)
				var post := x0
				while post <= x1:
					_canvas.draw_rect(Rect2(Vector2(post, rail_y), Vector2(maxf(1.0 / _zoom, 0.8 * _k), 9.0 * _k)), rail)
					post += 12.0
				_paint_roof_decor(x0, x1, roof_y, night, int(floor_number) == _top_floor(sim))
	# Foundation under the lowest storey.
	var low_row: Array = sim.floors.get(lowest, [])
	var first := -1
	var last := -1
	for c in low_row.size():
		if int(low_row[c]) != 0:
			if first < 0:
				first = c
			last = c
	if first >= 0:
		var base: float = _main._floor_base_line(lowest)
		var fx0 := center_x + (float(first) - 32.0) * 24.0 - 12.0 * _k
		var fx1 := center_x + (float(last + 1) - 32.0) * 24.0 + 12.0 * _k
		_canvas.draw_rect(Rect2(Vector2(fx0, base), Vector2(fx1 - fx0, 8.0 * _k)), concrete_dark)
		_canvas.draw_rect(Rect2(Vector2(fx0, base), Vector2(fx1 - fx0, 1.2 * _k)), Color(1, 1, 1, 0.18 * (1.0 - night)))
		_canvas.draw_rect(Rect2(Vector2(fx0 - 6.0 * _k, base + 8.0 * _k), Vector2(fx1 - fx0 + 12.0 * _k, 5.0 * _k)), concrete_dark.darkened(0.2))
	# Contact shadows on the pavement beside the ground floor.
	var ground_row: Array = sim.floors.get(1, [])
	var g0 := -1
	var g1 := -1
	for c in ground_row.size():
		if int(ground_row[c]) != 0:
			if g0 < 0:
				g0 = c
			g1 = c
	if g0 >= 0:
		var ground: float = _main._floor_base_line(1)
		var left_edge := center_x + (float(g0) - 32.0) * 24.0 - 7.0 * _k
		var right_edge := center_x + (float(g1 + 1) - 32.0) * 24.0 + 7.0 * _k
		for i in 5:
			var spread := float(i + 1) * 6.0
			var alpha := 0.1 * (1.0 - float(i) / 5.0) * (1.0 - night * 0.5)
			_canvas.draw_rect(Rect2(Vector2(left_edge - spread, ground), Vector2(spread, 5.0)), Color(0, 0, 0, alpha))
			_canvas.draw_rect(Rect2(Vector2(right_edge, ground), Vector2(spread, 5.0)), Color(0, 0, 0, alpha))


# ---------------------------------------------------------------- analysis view (presentation only)

## Coloured overlay per facility, only while main.analysis_mode is set. The normal view never shows it.
func _paint_analysis(sim, rects: Dictionary) -> void:
	var mode: String = str(_main.get("analysis_mode"))
	if mode.is_empty():
		return
	_world()
	_canvas.draw_rect(_view, Color(0.03, 0.05, 0.1, 0.35))
	for facility_id in rects:
		var rect: Rect2 = rects[facility_id]
		if not rect.intersects(_view):
			continue
		var facility: Dictionary = sim.facilities[facility_id]
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var color := Color(0.5, 0.5, 0.5)
		var value := -1.0
		match mode:
			"category":
				color = _category_color(definition)
			"usage":
				value = _usage_ratio(sim, facility, definition)
				color = Color("#3d7bd9").lerp(Color("#f2c94c"), clampf(value * 2.0, 0.0, 1.0)).lerp(Color("#e0533d"), clampf(value * 2.0 - 1.0, 0.0, 1.0)) if value >= 0.0 else Color(0.45, 0.47, 0.5)
			"utility":
				value = minf(float(facility.get("powerRate", 1.0)), float(facility.get("waterRate", 1.0)))
				color = Color("#e0533d").lerp(Color("#f2c94c"), clampf(value * 2.0 - 0.8, 0.0, 1.0)).lerp(Color("#4cc38a"), clampf(value * 5.0 - 4.0, 0.0, 1.0))
		_canvas.draw_rect(rect, Color(color, 0.55))
		_canvas.draw_rect(rect, Color(color.lightened(0.3), 0.9), false, maxf(1.0 / _zoom, 1.5 * _k))
		if value >= 0.0 and rect.size.y * _zoom >= 18.0 and rect.size.x * _zoom >= 34.0:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var center: Vector2 = _offset + rect.get_center() * _zoom
			_canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-30.0, 5.0), "%d%%" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 14, Color.WHITE)
			_world()


func _usage_ratio(sim, facility: Dictionary, definition: Dictionary) -> float:
	if int(definition.get("contractCapacity", 0)) > 0:
		return -1.0 if int(facility.get("contractId", 0)) == 0 else minf(1.0, float(facility.get("present", 0)) / float(definition.contractCapacity))
	var capacity: int = sim.economy.effective_capacity(facility)
	if capacity <= 0:
		return -1.0
	return minf(1.0, float(facility.get("inUse", 0)) / float(capacity))


func _paint_analysis_legend() -> void:
	var mode: String = str(_main.get("analysis_mode"))
	if mode.is_empty():
		return
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	var box := Rect2(Vector2(RULER_X, _canvas.size.y - 44.0), Vector2(360.0, 34.0))
	_canvas.draw_rect(box, Color(0.03, 0.06, 0.12, 0.9))
	_canvas.draw_rect(box, Color("#F2C96B"), false, 1.0)
	var text: String = Locale.translate_text(str(_main.ANALYSIS_LABELS.get(mode, mode))) + "   V: " + Locale.translate_text("切替")
	_canvas.draw_string(font, box.position + Vector2(10.0, 22.0), text, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 16.0, 14, Color.WHITE)
	_world()


## Small table with a plate and a cup in front of a seated diner (drawn behind the figure).
func _meal_prop(foot: Vector2, facing: float, night: float) -> void:
	var dark := Color("#2a3346")
	var wood := Color("#9a7550").lerp(dark, 0.35 * night)
	var tx := foot.x + facing * 6.0 * _k
	var top_y := foot.y - 8.0 * _k
	_canvas.draw_rect(Rect2(Vector2(tx - 4.0 * _k, top_y), Vector2(8.0 * _k, 1.4 * _k)), wood)
	_canvas.draw_rect(Rect2(Vector2(tx - 0.5 * _k, top_y), Vector2(1.0 * _k, 8.0 * _k)), wood.darkened(0.3))
	_canvas.draw_rect(Rect2(Vector2(tx - 2.6 * _k, top_y - 0.8 * _k), Vector2(3.4 * _k, 0.8 * _k)), Color("#f4f1ea").lerp(dark, 0.3 * night))
	_canvas.draw_rect(Rect2(Vector2(tx + 1.4 * _k, top_y - 2.2 * _k), Vector2(1.4 * _k, 2.2 * _k)), Color("#e9d7b0").lerp(dark, 0.3 * night))
	# Steam over the dish while it is hot (gentle loop, purely visual).
	var t := Time.get_ticks_msec() / 600.0 + foot.x * 0.1
	_canvas.draw_line(Vector2(tx - 1.0 * _k, top_y - 1.5 * _k), Vector2(tx - 1.0 * _k + sin(t) * 0.8 * _k, top_y - 4.0 * _k), Color(1, 1, 1, 0.35), maxf(1.0 / _zoom, 0.5 * _k))


## Items carried in the hand: a paper shopping bag or a rolling suitcase (drawn in front of the figure).
func _carried_prop(prop: String, foot: Vector2, facing: float, night: float) -> void:
	var dark := Color("#2a3346")
	match prop:
		"bag":
			var bx := foot.x + facing * 3.5 * _k
			var bag := Rect2(Vector2(bx - 1.8 * _k, foot.y - 8.5 * _k), Vector2(3.6 * _k, 4.2 * _k))
			_canvas.draw_rect(bag, Color("#e8d2a8").lerp(dark, 0.35 * night))
			_canvas.draw_rect(Rect2(bag.position + Vector2(0, 0.8 * _k), Vector2(bag.size.x, 0.7 * _k)), Color("#c0504d").lerp(dark, 0.35 * night))
		"suitcase":
			var sx := foot.x - facing * 4.5 * _k
			var case_rect := Rect2(Vector2(sx - 2.2 * _k, foot.y - 7.0 * _k), Vector2(4.4 * _k, 6.2 * _k))
			_canvas.draw_rect(case_rect, Color("#3f6f9e").lerp(dark, 0.35 * night))
			_canvas.draw_rect(Rect2(Vector2(case_rect.position.x, case_rect.position.y + 2.6 * _k), Vector2(case_rect.size.x, 0.6 * _k)), Color(0, 0, 0, 0.25))
			_canvas.draw_rect(Rect2(Vector2(sx - 0.3 * _k, case_rect.position.y - 3.0 * _k), Vector2(0.6 * _k, 3.0 * _k)), Color("#9aa3ad"))
			_canvas.draw_circle(Vector2(sx - 1.4 * _k, foot.y - 0.5 * _k), 0.6 * _k, Color("#1c2230"))
			_canvas.draw_circle(Vector2(sx + 1.4 * _k, foot.y - 0.5 * _k), 0.6 * _k, Color("#1c2230"))


# ---------------------------------------------------------------- event effects (presentation only)

var _fx_sim: Object = null
var _fx_states := {}
var _fx_done_at := {}
var _fx_rank := -1
var _fx_confetti_from := -100000
var _fx_built_at := {}       # facility id -> msec when it appeared (construction start: dust)
var _fx_opened_at := {}      # facility id -> msec when it became Operating (sign lights up)
var _fx_congestion := {}     # notification key -> resolvedSinceMs seen last frame
var _fx_cleared := []        # [shaft id, msec] congestion-cleared bursts


## A facility that just finished construction glows gold for a moment. State changes are observed between
## frames; the first frame after a load only records states, so nothing replays.
func _paint_completion_effects(sim, rects: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var fresh: bool = sim != _fx_sim
	if fresh:
		_fx_sim = sim
		_fx_states.clear()
		_fx_done_at.clear()
		_fx_built_at.clear()
		_fx_opened_at.clear()
		_fx_congestion.clear()
		_fx_cleared.clear()
		_fx_rank = int(sim.rank)
	for facility_id in sim.facilities:
		var state := str(sim.facilities[facility_id].get("state", ""))
		if not fresh and str(_fx_states.get(facility_id, state)) == "Constructing" and state != "Constructing":
			_fx_done_at[facility_id] = now
		if not fresh and not _fx_states.has(facility_id):
			_fx_built_at[facility_id] = now
		if not fresh and _fx_states.has(facility_id) and str(_fx_states[facility_id]) != "Operating" and state == "Operating":
			_fx_opened_at[facility_id] = now
		_fx_states[facility_id] = state
	if not fresh and int(sim.rank) > _fx_rank:
		_fx_confetti_from = now
	_fx_rank = int(sim.rank)
	_world()
	for facility_id in _fx_done_at.keys():
		var age := float(now - int(_fx_done_at[facility_id])) / 1000.0
		if age > 2.5 or not rects.has(facility_id):
			_fx_done_at.erase(facility_id)
			continue
		var rect: Rect2 = rects[facility_id]
		var fade := 1.0 - age / 2.5
		_canvas.draw_rect(rect, Color(1.0, 0.9, 0.55, 0.35 * fade))
		_canvas.draw_rect(rect.grow(2.0 * _k + age * 4.0), Color(1.0, 0.82, 0.35, 0.9 * fade), false, maxf(1.5 / _zoom, 2.0 * _k))
		for i in 6:
			var a := TAU * float(i) / 6.0 + age * 2.0
			var p := rect.get_center() + Vector2(cos(a), sin(a) * 0.4) * (rect.size.x * 0.3 + age * 12.0)
			_canvas.draw_circle(p, maxf(1.0 / _zoom, 1.4 * _k) * fade + 0.2, Color(1.0, 0.95, 0.7, fade))


## Presentation of already-decided world changes (never feeds back into the simulation):
## - construction start: dust puffs roll out from the base of the new room for 1.8 s;
## - a room starts operating: its sign lights up with a short flash and a "営業開始" plate for 3 s;
## - a congestion notice turns resolved: a green ring runs up the elevator with a "混雑解消" plate for 3 s.
func _paint_world_event_effects(sim, rects: Dictionary, center_x: float) -> void:
	var now := Time.get_ticks_msec()
	for notification in sim.notifications:
		if str(notification.get("code", "")) != "CONGESTION":
			continue
		var key := "%d|%s" % [int(notification.get("timeMs", 0)), str(notification.get("targetKey", ""))]
		var resolved := int(notification.get("resolvedSinceMs", -1))
		if _fx_congestion.has(key) and int(_fx_congestion[key]) < 0 and resolved >= 0:
			_fx_cleared.append([int(notification.get("target", {}).get("shaftId", 0)), now])
		_fx_congestion[key] = resolved
	_world()
	# Construction dust.
	for facility_id in _fx_built_at.keys():
		var age := float(now - int(_fx_built_at[facility_id])) / 1000.0
		if age > 1.8 or not sim.facilities.has(facility_id):
			_fx_built_at.erase(facility_id)
			continue
		if not rects.has(facility_id):
			continue  # room rect appears with the next static redraw
		var rect: Rect2 = rects[facility_id]
		var fade := 1.0 - age / 1.8
		var unit := rect.size.y
		_canvas.draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - unit * 0.35), Vector2(rect.size.x, unit * 0.35)), Color(0.82, 0.76, 0.66, 0.25 * fade))
		for i in 18:
			var h := WorldPainter._hash(int(facility_id) * 131 + i * 17)
			var side := -1.0 if i % 2 == 0 else 1.0
			var start := Vector2(rect.position.x + rect.size.x * float(h % 100) / 100.0, rect.end.y - unit * 0.06)
			var drift := Vector2(side * (0.15 + float((h >> 7) % 10) * 0.04) * unit * age, -(0.10 + float((h >> 3) % 8) * 0.03) * unit * age)
			var radius := unit * (0.10 + float((h >> 5) % 4) * 0.025 + age * 0.12)
			_canvas.draw_circle(start + drift, radius, Color(0.74, 0.68, 0.58, 0.55 * fade))
			_canvas.draw_circle(start + drift + Vector2(-radius * 0.3, -radius * 0.3), radius * 0.6, Color(0.95, 0.92, 0.86, 0.45 * fade))
	# Opening: lit sign over the room.
	var font := ThemeDB.fallback_font
	for facility_id in _fx_opened_at.keys():
		var age := float(now - int(_fx_opened_at[facility_id])) / 1000.0
		if age > 3.0 or not sim.facilities.has(facility_id):
			_fx_opened_at.erase(facility_id)
			continue
		if not rects.has(facility_id):
			continue  # room rect appears with the next static redraw
		var rect: Rect2 = rects[facility_id]
		var fade := clampf((3.0 - age) / 0.8, 0.0, 1.0)
		var flash := maxf(0.0, 1.0 - age / 0.35)
		_canvas.draw_rect(rect, Color(1.0, 0.95, 0.75, 0.30 * flash))
		var sign_rect := Rect2(Vector2(rect.get_center().x - 14.0 * _k, rect.position.y + 3.0 * _k), Vector2(28.0 * _k, 6.0 * _k))
		var glow := 0.55 + 0.45 * sin(age * 9.0)
		_canvas.draw_rect(sign_rect.grow(2.5 * _k), Color(1.0, 0.85, 0.4, 0.28 * fade * glow))
		_canvas.draw_rect(sign_rect, Color(1.0, 0.93, 0.62, 0.95 * fade))
		var screen_at: Vector2 = _offset + Vector2(rect.get_center().x, rect.position.y) * _zoom
		var rise := minf(age, 0.5) * 16.0
		_screen_plate(font, screen_at + Vector2(0, -6.0 - rise), "★ 営業開始", Color("#d9822b"), fade)
		_world()
	# Congestion cleared: ring running up the shaft.
	var kept := []
	for burst in _fx_cleared:
		var shaft_id := int(burst[0])
		var age := float(now - int(burst[1])) / 1000.0
		if age > 3.0 or not sim.shafts.has(shaft_id):
			continue
		kept.append(burst)
		var shaft: Dictionary = sim.shafts[shaft_id]
		var x := center_x + (float(shaft.x) - 32.0) * 24.0
		var top: float = _main._floor_base_line(int(shaft.top)) - WorldPainter.STOREY
		var bottom: float = _main._floor_base_line(int(shaft.bottom))
		var fade := clampf((3.0 - age) / 0.8, 0.0, 1.0)
		var y := lerpf(bottom, top, clampf(age / 1.4, 0.0, 1.0))
		_canvas.draw_rect(Rect2(Vector2(x - 4.0, top), Vector2(56.0, bottom - top)), Color(0.45, 0.95, 0.65, 0.16 * fade))
		_canvas.draw_rect(Rect2(Vector2(x - 6.0, y - 3.0 * _k), Vector2(60.0, 6.0 * _k)), Color(0.55, 1.0, 0.72, 0.85 * fade))
		for i in 5:
			var a := age * 5.0 + float(i) * TAU / 5.0
			_canvas.draw_circle(Vector2(x + 24.0 + cos(a) * 34.0, y + sin(a) * 6.0 * _k), maxf(1.0 / _zoom, 1.8 * _k), Color(0.85, 1.0, 0.9, fade))
		_screen_plate(font, _offset + Vector2(x + 24.0, y) * _zoom + Vector2(0, -8.0), "✓ 混雑解消", Color("#2f9e62"), fade)
		_world()
	_fx_cleared = kept


## Rooftop terrace furniture (presentation only, no people: roof users are drawn from the simulation inside
## roof facilities): wooden deck strips, parasol tables with chairs, benches and a few lamp posts, placed
## deterministically along the roof between the planters.
func _paint_roof_terrace(x0: float, x1: float, coping_y: float, night: float) -> void:
	if WorldPainter.STOREY * _zoom < 26.0 or x1 - x0 < 120.0:
		return
	var g := 1.6 * _k
	var wood := Color("#b58a5e").lerp(Color("#3a2c22"), night * 0.75)
	var metal := Color("#e4e8ec").lerp(Color("#59616c"), night * 0.7)
	var deck_y := coping_y - 0.8 * g
	var slot := 92.0 * g
	var n := int((x1 - x0 - 40.0) / slot)
	for i in n:
		var cx := x0 + 30.0 + slot * (float(i) + 0.5)
		var h := WorldPainter._hash(int(cx) * 3 + 11)
		# Deck boards under each set.
		_canvas.draw_rect(Rect2(Vector2(cx - 26.0 * g, deck_y - 0.8 * g), Vector2(52.0 * g, 1.6 * g)), wood)
		var kind := h % 3
		if kind == 0:
			var canopy := [Color("#f2f2ee"), Color("#e9875a"), Color("#4fa3c7"), Color("#7cc48a")][(h >> 4) % 4] as Color
			canopy = canopy.lerp(Color("#2b3346"), night * 0.6)
			_canvas.draw_rect(Rect2(Vector2(cx - 0.5 * g, deck_y - 20.0 * g), Vector2(1.0 * g, 20.0 * g)), metal)
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(cx - 12.0 * g, deck_y - 17.0 * g), Vector2(cx, deck_y - 23.0 * g), Vector2(cx + 12.0 * g, deck_y - 17.0 * g)]), canopy)
			_canvas.draw_rect(Rect2(Vector2(cx - 12.0 * g, deck_y - 17.6 * g), Vector2(24.0 * g, 1.2 * g)), canopy.darkened(0.15))
			_canvas.draw_rect(Rect2(Vector2(cx - 6.0 * g, deck_y - 7.0 * g), Vector2(12.0 * g, 1.2 * g)), wood.lightened(0.1))
			_canvas.draw_rect(Rect2(Vector2(cx - 0.6 * g, deck_y - 7.0 * g), Vector2(1.2 * g, 7.0 * g)), metal)
			for side in [-1.0, 1.0]:
				var chair_x: float = cx + side * 10.0 * g
				_canvas.draw_rect(Rect2(Vector2(chair_x - 2.5 * g, deck_y - 4.5 * g), Vector2(5.0 * g, 1.0 * g)), wood)
				_canvas.draw_rect(Rect2(Vector2(chair_x + side * 2.0 * g - 0.5 * g, deck_y - 9.0 * g), Vector2(1.0 * g, 9.0 * g)), wood.darkened(0.15))
				_canvas.draw_rect(Rect2(Vector2(chair_x - side * 2.0 * g - 0.4 * g, deck_y - 4.5 * g), Vector2(0.8 * g, 4.5 * g)), wood.darkened(0.15))
		elif kind == 1:
			_canvas.draw_rect(Rect2(Vector2(cx - 11.0 * g, deck_y - 4.5 * g), Vector2(22.0 * g, 1.4 * g)), wood)
			_canvas.draw_rect(Rect2(Vector2(cx - 11.0 * g, deck_y - 9.0 * g), Vector2(22.0 * g, 1.2 * g)), wood.darkened(0.1))
			for leg in [-9.0, 9.0]:
				_canvas.draw_rect(Rect2(Vector2(cx + leg * g - 0.5 * g, deck_y - 9.0 * g), Vector2(1.0 * g, 9.0 * g)), metal.darkened(0.2))
		else:
			_canvas.draw_rect(Rect2(Vector2(cx - 0.5 * g, deck_y - 18.0 * g), Vector2(1.0 * g, 18.0 * g)), metal.darkened(0.25))
			_canvas.draw_rect(Rect2(Vector2(cx - 2.0 * g, deck_y - 20.0 * g), Vector2(4.0 * g, 2.4 * g)), metal)
			if night > 0.3:
				_canvas.draw_circle(Vector2(cx, deck_y - 18.5 * g), 9.0 * g, Color(1.0, 0.85, 0.55, 0.14 * night))
				_canvas.draw_circle(Vector2(cx, deck_y - 18.8 * g), 1.4 * g, Color(1.0, 0.94, 0.75, night))


# Storefront signs (presentation only): shop / food / hotel-lobby rooms carry a sign plate at the top of the
# room, a neon-style glow at night when the room is lit, like the mockup's CAFE / RESTAURANT / BOOKS signs.
const STOREFRONT_SIGNS := {
	"cafe": ["CAFE", "#ffb35c"], "izakaya": ["IZAKAYA", "#ff7a5c"], "ramen": ["RAMEN", "#ff6b6b"],
	"restaurant": ["RESTAURANT", "#ffcf6b"], "sweets_shop": ["SWEETS", "#ff8fd0"],
	"apparel": ["FASHION", "#e88cff"], "bakery": ["BAKERY", "#ffc46b"], "bookstore": ["BOOKS", "#8fd3ff"],
	"convenience": ["MART 24", "#7dffb0"], "drugstore": ["DRUG", "#6bd6ff"], "florist": ["FLOWERS", "#ff9ec4"],
	"retail": ["SHOP", "#ffa1d8"], "hotel_lobby": ["HOTEL", "#ffe08a"],
}


func _paint_storefront_signs(sim, rects: Dictionary, night: float) -> void:
	var font := ThemeDB.fallback_font
	for facility_id in rects:
		var facility: Dictionary = sim.facilities.get(facility_id, {})
		if facility.is_empty():
			continue
		var sign: Array = STOREFRONT_SIGNS.get(str(facility.definitionId), [])
		if sign.is_empty():
			continue
		var rect: Rect2 = rects[facility_id]
		if not rect.intersects(_view) or rect.size.y * _zoom < 18.0:
			continue
		var state := str(facility.get("state", ""))
		if state not in ["Operating", "BlockedAccess", "Closed"]:
			continue
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var lit := state == "Operating" and _lights_on(facility, definition)
		var neon := Color(str(sign[1]))
		var screen := Rect2(_offset + rect.position * _zoom, rect.size * _zoom)
		var size := clampi(int(screen.size.y * 0.16), 8, 22)
		var text := str(sign[0])
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var plate_w := minf(screen.size.x * 0.8, text_w + float(size) * 1.2)
		if plate_w < text_w * 0.75:
			continue
		var plate := Rect2(Vector2(screen.get_center().x - plate_w * 0.5, screen.position.y + screen.size.y * 0.06), Vector2(plate_w, float(size) * 1.35))
		_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var glow := night if lit else 0.0
		if glow > 0.05:
			_canvas.draw_rect(plate.grow(float(size) * 0.45), Color(neon, 0.10 * glow))
			_canvas.draw_rect(plate.grow(float(size) * 0.2), Color(neon, 0.16 * glow))
		_canvas.draw_rect(plate, Color("#1d2433").lerp(Color("#0c0f18"), night))
		_canvas.draw_rect(plate, Color(neon, 0.55 + 0.45 * glow) if lit else Color(neon.darkened(0.45), 0.8), false, maxf(1.0, float(size) * 0.09))
		var text_color := neon.lightened(0.35 * glow) if lit else neon.darkened(0.35)
		if not lit and night < 0.3:
			text_color = neon.lightened(0.1)
		var origin := Vector2(plate.position.x, plate.position.y + plate.size.y * 0.5 + float(size) * 0.36)
		if glow > 0.05:
			_canvas.draw_string(font, origin + Vector2(0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, plate_w, size, Color(neon, 0.35 * glow))
		_canvas.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, plate_w, size, text_color)
	_world()


## True while any timed effect is still animating (main keeps redrawing the effects layer, even when paused).
func has_active_effects() -> bool:
	var now := Time.get_ticks_msec()
	return not _fx_built_at.is_empty() or not _fx_opened_at.is_empty() or not _fx_cleared.is_empty() or not _fx_done_at.is_empty() or now - _fx_confetti_from < 4000


## Small rounded label in screen pixels (stays crisp at any zoom).
func _screen_plate(font: Font, bottom_center: Vector2, text: String, accent: Color, alpha: float) -> void:
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var size := 15
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 20.0
	var box := Rect2(bottom_center + Vector2(-w * 0.5, -24.0), Vector2(w, 24.0))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.95 * alpha)
	style.border_color = Color(accent, alpha)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0, 0, 0, 0.25 * alpha)
	style.shadow_size = 4
	style.draw(_canvas.get_canvas_item(), box)
	_canvas.draw_string(font, box.position + Vector2(10.0, 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, w - 10.0, size, Color(accent.darkened(0.25), alpha))


## Rank-up: four seconds of confetti over the whole view (screen space).
func _paint_rank_confetti(_sim) -> void:
	var age := float(Time.get_ticks_msec() - _fx_confetti_from) / 1000.0
	if age < 0.0 or age > 4.0:
		return
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var colors := [Color("#F2C96B"), Color("#e84393"), Color("#42b9e8"), Color("#7BDD9D"), Color("#ffffff")]
	var size := _canvas.size
	var fade := clampf((4.0 - age) / 1.0, 0.0, 1.0)
	for i in 90:
		var h := WorldPainter._hash(i * 97 + 13)
		var x := fmod(float(h % 1000) / 1000.0 * size.x + sin(age * 3.0 + float(i)) * 18.0, size.x)
		var y := float((h >> 4) % 1000) / 1000.0 * size.y * 0.7 - size.y * 0.35 + age * (140.0 + float((h >> 10) % 120))
		if y < -10.0 or y > size.y:
			continue
		var w := 7.0 + float((h >> 8) % 5)
		_canvas.draw_set_transform(Vector2(x, y), age * 4.0 + float(i), Vector2.ONE)
		_canvas.draw_rect(Rect2(Vector2(-w * 0.5, -3.0), Vector2(w, 6.0)), Color(colors[i % colors.size()], fade))
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_world()


## Far-zoom LOD: when a storey is only a few pixels tall the interior pictures turn into noisy stripes, so each
## room becomes its category material with window mullions; at night lit rooms glow in their category light,
## dark rooms fall to deep blue. Lights follow the same rule as close-up (open hours / people / no hours).
func _paint_far_lod(facility: Dictionary, definition: Dictionary, rect: Rect2, night: float) -> void:
	var category := str(definition.get("category", ""))
	var state := str(facility.get("state", ""))
	var material: Color = CATEGORY_MATERIAL.get(category, Color("#b8c2cc"))
	var light: Color = CATEGORY_LIGHT.get(category, Color(1.0, 0.9, 0.7))
	var lit := state in ["Operating", "BlockedAccess"] and _lights_on(facility, definition)
	var day_color := material if state != "Vacant" else material.lerp(Color("#9aa1a8"), 0.6)
	var night_color := light.darkened(0.08) if lit else Color("#1b2438")
	var body := day_color.lerp(night_color, night)
	_canvas.draw_rect(rect, body)
	_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.22)), Color(0, 0, 0, 0.28))
	var mx := rect.position.x + 8.0
	while mx < rect.end.x - 1.0:
		_canvas.draw_rect(Rect2(Vector2(mx, rect.position.y), Vector2(maxf(1.0 / _zoom, 1.2), rect.size.y)), Color(0, 0, 0, 0.22))
		mx += 8.0
	if night > 0.3 and lit:
		_canvas.draw_rect(rect.grow(1.0), Color(light, 0.12 * night))
	if state in ["Closed", "Closing"]:
		_canvas.draw_rect(rect, Color(0.1, 0.12, 0.16, 0.55))


# ---------------------------------------------------------------- floor-zone labels (mockup style)

const ZONE_NAMES := {
	"office": ["オフィスフロア", "office"], "residential": ["住宅フロア", "house"], "hotel": ["ホテルフロア", "bed"],
	"food": ["飲食フロア", "food"], "retail": ["商業フロア", "bag"], "public": ["ロビー・公共", "public"],
	"utility": ["設備フロア", "gear"], "service": ["サービス", "service"],
}


## Overview only: groups consecutive storeys whose main use (widest category) is the same and labels them
## beside the tower ("オフィスフロア 8F–17F"), like the mockup. Derived from live facilities; presentation only.
func _paint_zone_labels(sim, center_x: float) -> void:
	var storey_px := WorldPainter.STOREY * _zoom
	if storey_px >= PLATE_MIN_STOREY_PX or storey_px < 8.0 or not str(_main.get("analysis_mode")).is_empty():
		return
	var widths := {}
	var leftmost: int = sim.width
	for facility in sim.facilities.values():
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var category := str(definition.get("category", ""))
		leftmost = mini(leftmost, int(facility.x))
		if str(definition.get("id", facility.definitionId)) in ["restroom", "cleaning", "security"]:
			continue
		var per: Dictionary = widths.get(int(facility.floor), {})
		var weight := 3 if str(definition.get("id", "")) in ["lobby", "hotel_lobby"] else 1
		per[category] = int(per.get(category, 0)) + int(definition.widthCells) * weight
		widths[int(facility.floor)] = per
	var main_use := {}
	for floor_number in widths:
		var best := ""
		var best_w := -1
		for category in widths[floor_number]:
			if int(widths[floor_number][category]) > best_w:
				best_w = int(widths[floor_number][category])
				best = category
		main_use[floor_number] = best
	var floors: Array = main_use.keys()
	floors.sort()
	var groups: Array = []
	for floor_number in floors:
		var category: String = main_use[floor_number]
		if not groups.is_empty() and groups[-1][0] == category and int(groups[-1][2]) + (2 if int(groups[-1][2]) == -1 else 1) == int(floor_number):
			groups[-1][2] = floor_number
		else:
			groups.append([category, floor_number, floor_number])
	groups.sort_custom(func(a: Array, b: Array) -> bool: return (sim.floor_index(int(a[2])) - sim.floor_index(int(a[1]))) > (sim.floor_index(int(b[2])) - sim.floor_index(int(b[1]))))
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tower_left := _offset.x + (center_x + (float(leftmost) - 32.0) * 24.0 - 10.0) * _zoom
	var chip_w := 150.0
	var chip_x := tower_left - chip_w - 26.0
	if chip_x < RULER_X + 56.0:
		_world()
		return
	var font := ThemeDB.fallback_font
	var taken: Array = []  # screen y ranges already used by a label (labels never overlap)
	for group in groups:
		var info: Array = ZONE_NAMES.get(str(group[0]), [str(group[0]), "grid"])
		var top_y: float = (_main._floor_base_line(int(group[2])) - WorldPainter.STOREY) * _zoom + _offset.y
		var bottom_y: float = _main._floor_base_line(int(group[1])) * _zoom + _offset.y
		var mid := (top_y + bottom_y) * 0.5
		var h := clampf(bottom_y - top_y - 4.0, 22.0, 40.0)
		var chip := Rect2(Vector2(chip_x, mid - h * 0.5), Vector2(chip_w, h))
		var clash := false
		for used in taken:
			if chip.position.y < float(used[1]) + 3.0 and chip.end.y > float(used[0]) - 3.0:
				clash = true
				break
		if clash or chip.position.y < 4.0 or chip.end.y > _canvas.size.y - 4.0:
			continue
		taken.append([chip.position.y, chip.end.y])
		var accent: Color = UiTheme.CATEGORY_COLORS.get(str(group[0]), Color("#8BA3B8"))
		_canvas.draw_style_box(UiTheme.pill(Color(1, 1, 1, 0.93), 12, 0.0), chip)
		_canvas.draw_rect(Rect2(chip.position + Vector2(0, 5), Vector2(4, chip.size.y - 10)), accent)
		_canvas.draw_line(Vector2(chip.end.x, mid), Vector2(tower_left - 2.0, mid), Color(accent, 0.7), 1.5)
		_canvas.draw_circle(Vector2(tower_left - 2.0, mid), 3.0, accent)
		Icons.paint(_canvas, str(info[1]), Rect2(Vector2(chip.position.x + 10.0, mid - 8.0), Vector2(16, 16)), accent.darkened(0.2), 1.6)
		var range_text := _floor_label(int(group[1])) if group[1] == group[2] else "%s–%s" % [_floor_label(int(group[1])), _floor_label(int(group[2]))]
		if h >= 34.0:
			_canvas.draw_string(font, Vector2(chip.position.x + 30.0, mid - 2.0), Locale.translate_text(str(info[0])), HORIZONTAL_ALIGNMENT_LEFT, chip_w - 34.0, 14, UiTheme.TEXT)
			_canvas.draw_string(font, Vector2(chip.position.x + 30.0, mid + 14.0), range_text, HORIZONTAL_ALIGNMENT_LEFT, chip_w - 34.0, 13, UiTheme.MUTED)
		else:
			_canvas.draw_string(font, Vector2(chip.position.x + 30.0, mid + 5.0), Locale.translate_text(str(info[0])) + "  " + range_text, HORIZONTAL_ALIGNMENT_LEFT, chip_w - 34.0, 13, UiTheme.TEXT)
	_world()


static func _floor_label(floor_number: int) -> String:
	return "%dF" % floor_number if floor_number > 0 else "B%d" % -floor_number


# ---------------------------------------------------------------- weather (presentation of world events only)

## Active weather from world events: "typhoon", "snow", "rain" or "" (strongest first). Never drawn without one.
func _weather(sim) -> String:
	if sim == null:
		return ""
	var found := ""
	for event in sim.event_history:
		if str(event.get("state", "")) != "active":
			continue
		var id := str(event.get("definitionId", ""))
		if id == "typhoon":
			return "typhoon"
		if id == "snow" or (id == "rain" and found.is_empty()):
			found = id
	return found


func _storm_active(sim) -> bool:
	return _weather(sim) == "typhoon"


## Weather overlay (screen space, deterministic pattern scrolled by wall-clock time). Purely visual; any
## gameplay effect lives in the simulation event. Typhoon: heavy slanted rain; rain: lighter, straighter;
## snow: slow drifting flakes.
func _paint_weather(sim) -> void:
	var kind := _weather(sim)
	if kind.is_empty():
		return
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var size := _canvas.size
	var t := Time.get_ticks_msec() / 1000.0
	if kind == "snow":
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, 0.08))
		for i in 160:
			var h := WorldPainter._hash(i * 97 + 3)
			var fall := 40.0 + float(h % 50)
			var x := fmod(float(h % 2000) / 2000.0 * size.x + sin(t * 0.8 + float(i)) * 14.0, size.x)
			var y := fmod(float((h >> 11) % 1000) / 1000.0 * size.y + t * fall, size.y + 10.0) - 5.0
			_canvas.draw_circle(Vector2(x, y), 1.4 + float((h >> 4) % 3) * 0.6, Color(1, 1, 1, 0.85))
		_world()
		return
	var heavy := kind == "typhoon"
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.25, 0.32, 0.18 if heavy else 0.08))
	var drop := Color(0.82, 0.88, 0.95, 0.45 if heavy else 0.32)
	var count := 220 if heavy else 120
	var slant := 0.45 if heavy else 0.15
	var drift := 260.0 if heavy else 60.0
	for i in count:
		var h := WorldPainter._hash(i * 131 + 7)
		var speed := (900.0 if heavy else 700.0) + float(h % 400)
		var x := fmod(float(h % 2000) / 2000.0 * (size.x + 200.0) - t * drift, size.x + 200.0)
		if x < -100.0:
			x += size.x + 200.0
		var y := fmod(float((h >> 11) % 1000) / 1000.0 * size.y + t * speed, size.y + 40.0) - 20.0
		var length := (14.0 if heavy else 11.0) + float((h >> 5) % 10)
		_canvas.draw_line(Vector2(x, y), Vector2(x - length * slant, y + length), drop, 1.2)
	_world()


## Cells covered by rooftop decks, rebuilt once per frame (keyed by frame) instead of scanning every facility
## for every cell.
var _roof_cells := {}
var _roof_cells_frame := -1


func _roof_deck_at(sim, floor_number: int, cell: int) -> bool:
	var frame := Engine.get_process_frames()
	if frame != _roof_cells_frame:
		_roof_cells.clear()
		for facility in sim.facilities.values():
			var definition: Dictionary = sim.definitions[str(facility.definitionId)]
			if bool(definition.get("roofOnly", false)):
				for dx in int(definition.widthCells):
					_roof_cells[Vector2i(int(facility.floor), int(facility.x) + dx)] = true
		_roof_cells_frame = frame
	return _roof_cells.has(Vector2i(floor_number, cell))



## Sidewalk planting: a rounded hedge with a few coloured flowers (sways in a typhoon). Decoration only.
func _paint_planting(x: float, ground: float, cell: int, night: float, storm: bool) -> void:
	var h := WorldPainter._hash(cell * 31 + 5)
	var green := Color("#5c9a55").lerp(Color("#1e3a2c"), night * 0.8)
	var sway := sin(Time.get_ticks_msec() / 200.0 + float(cell)) * 1.2 if storm else 0.0
	for j in 3:
		var bx := x - 9.0 + float(j) * 9.0 + sway
		var r := 4.2 + float((h >> (j * 3)) % 3) * 0.8
		_canvas.draw_circle(Vector2(bx, ground - r * 0.7), r, green.darkened(0.06 * float(j % 2)))
	var flowers := [Color("#f28ab2"), Color("#ffd24a"), Color("#ffffff"), Color("#e8604c")]
	for j in 5:
		var fh := WorldPainter._hash(cell * 97 + j)
		var fx := x - 11.0 + float(fh % 22) + sway
		var fy := ground - 2.5 - float((fh >> 5) % 5)
		_canvas.draw_circle(Vector2(fx, fy), 0.9, (flowers[(fh >> 9) % flowers.size()] as Color).lerp(Color("#3a3a4a"), night * 0.6))
	_canvas.draw_rect(Rect2(Vector2(x - 13.0, ground - 1.5), Vector2(26.0, 1.5)), Color("#9a8f80").lerp(Color("#2a2a2e"), night * 0.8))



## Below this on-screen scale people are drawn with a handful of primitives (draw-call budget: hundreds of
## people in the whole-tower view). Above it they get the full illustrated figure, props and faces.
const PEOPLE_DETAIL_SCALE := 0.75
const PEOPLE_TINY_SCALE := 0.45


func _figure_lod(person_id: int, kind: String, foot: Vector2, pose: String, night: float) -> void:
	var h := WorldPainter._hash(person_id)
	var shade := Color("#2a3346")
	var dim := 0.35 * night
	var top: Color
	if NamedPeople.is_named(person_id):
		top = NamedPeople.look_of(person_id)[0]
	elif kind == "worker":
		top = WorldPainter.SUIT[(h >> 6) % WorldPainter.SUIT.size()] if (h >> 12) % 10 < 5 else Color("#e8ecf0")
	else:
		top = WorldPainter.CASUAL[(h >> 6) % WorldPainter.CASUAL.size()]
	var body_h := (14.0 if pose == "sit" else 20.0) * _k
	if _zoom * _k < PEOPLE_TINY_SCALE:
		# Whole-tower view: two commands per person (body + head) keep hundreds of people affordable.
		_canvas.draw_rect(Rect2(foot + Vector2(-2.6 * _k, -body_h), Vector2(5.2 * _k, body_h)), top.lerp(shade, dim))
		_canvas.draw_rect(Rect2(foot + Vector2(-2.4 * _k, -body_h - 5.0 * _k), Vector2(4.8 * _k, 4.8 * _k)), WorldPainter.SKIN[h % WorldPainter.SKIN.size()].lerp(shade, dim))
		return
	_canvas.draw_rect(Rect2(foot + Vector2(-4.0 * _k, -0.6 * _k), Vector2(8.0 * _k, 1.2 * _k)), Color(0, 0, 0, 0.22))
	_canvas.draw_rect(Rect2(foot + Vector2(-2.6 * _k, -body_h), Vector2(5.2 * _k, body_h)), top.lerp(shade, dim))
	_canvas.draw_rect(Rect2(foot + Vector2(-2.4 * _k, -body_h * 0.45), Vector2(4.8 * _k, body_h * 0.45)), WorldPainter.PANTS[(h >> 9) % WorldPainter.PANTS.size()].lerp(shade, dim))
	_canvas.draw_circle(foot + Vector2(0, -body_h - 2.6 * _k), 2.6 * _k, WorldPainter.SKIN[h % WorldPainter.SKIN.size()].lerp(shade, dim))
	_canvas.draw_rect(Rect2(foot + Vector2(-2.6 * _k, -body_h - 5.2 * _k), Vector2(5.2 * _k, 2.0 * _k)), WorldPainter.HAIR[(h >> 3) % WorldPainter.HAIR.size()].lerp(shade, dim))



func _top_floor(sim) -> int:
	var top := -999
	for floor_number in sim.floors:
		top = maxi(top, int(floor_number))
	return top


## Roof decoration (presentation only): a light strip along the coping (accent at night), planter boxes with
## small trees along the roof, and the tower name sign centred on the highest roof.
func _paint_roof_decor(x0: float, x1: float, roof_y: float, night: float, highest: bool) -> void:
	var coping_y := roof_y - 7.0 * _k
	var strip := Color("#9fe3ff").lerp(Color("#7fd3ff"), night)
	_canvas.draw_rect(Rect2(Vector2(x0, coping_y + 0.3 * _k), Vector2(x1 - x0, maxf(1.0 / _zoom, 0.8 * _k))), Color(strip, 0.25 + 0.65 * night))
	if night > 0.3:
		_canvas.draw_rect(Rect2(Vector2(x0, coping_y - 2.0 * _k), Vector2(x1 - x0, 4.0 * _k)), Color(strip, 0.08 * night))
	if WorldPainter.STOREY * _zoom < 18.0:
		return
	var leaf := Color("#5c9a55").lerp(Color("#1e3a2c"), night * 0.8)
	var box := Color("#8a7a66").lerp(Color("#2a2622"), night * 0.8)
	# Continuous low hedge along the parapet, then a denser rhythm of planters: tall trees, round shrubs and
	# flower boxes (the mockup's rooftop terrace), deterministic per position.
	var hedge := leaf.darkened(0.12)
	_canvas.draw_rect(Rect2(Vector2(x0 + 6.0, coping_y - 3.0 * _k), Vector2(x1 - x0 - 12.0, 3.0 * _k)), box.darkened(0.1))
	var hx := x0 + 8.0
	while hx < x1 - 8.0:
		var hh := WorldPainter._hash(int(hx) * 7 + 3)
		_canvas.draw_circle(Vector2(hx, coping_y - 4.2 * _k), (3.2 + float(hh % 3) * 0.6) * _k, hedge.lightened(0.05 * float(hh % 2)))
		hx += 5.0 * _k + 3.0
	_paint_roof_terrace(x0, x1, coping_y, night)
	var g := 1.6 * _k
	var flowers := [Color("#f28ab2"), Color("#ffd24a"), Color("#ffffff"), Color("#e8604c"), Color("#b98cf0")]
	var trunk := Color("#6b4a32").lerp(Color("#2a2018"), night * 0.7)
	var x := x0 + 18.0
	var i := 0
	while x < x1 - 14.0:
		var h := WorldPainter._hash(int(x) + i * 13)
		var kind := h % 4
		_canvas.draw_rect(Rect2(Vector2(x - 6.0 * g, coping_y - 4.5 * g), Vector2(12.0 * g, 4.5 * g)), box)
		_canvas.draw_rect(Rect2(Vector2(x - 6.0 * g, coping_y - 4.5 * g), Vector2(12.0 * g, 0.8 * g)), box.lightened(0.18))
		if kind == 0:
			var tall := 14.0 + float((h >> 4) % 6)
			_canvas.draw_rect(Rect2(Vector2(x - 0.7 * g, coping_y - tall * g), Vector2(1.4 * g, (tall - 4.0) * g)), trunk)
			_canvas.draw_circle(Vector2(x, coping_y - (tall + 2.0) * g), 6.0 * g, leaf)
			_canvas.draw_circle(Vector2(x - 3.5 * g, coping_y - tall * g), 4.0 * g, leaf.darkened(0.1))
			_canvas.draw_circle(Vector2(x + 3.2 * g, coping_y - (tall + 0.5) * g), 3.8 * g, leaf.lightened(0.08))
		elif kind == 1:
			_canvas.draw_circle(Vector2(x - 2.5 * g, coping_y - 6.5 * g), 3.6 * g, leaf)
			_canvas.draw_circle(Vector2(x + 2.5 * g, coping_y - 7.0 * g), 3.9 * g, leaf.lightened(0.07))
			_canvas.draw_circle(Vector2(x, coping_y - 9.5 * g), 3.2 * g, leaf.lightened(0.12))
		elif kind == 2:
			_canvas.draw_circle(Vector2(x - 3.0 * g, coping_y - 5.5 * g), 2.6 * g, leaf)
			_canvas.draw_circle(Vector2(x + 3.0 * g, coping_y - 5.5 * g), 2.6 * g, leaf.darkened(0.06))
			for j in 6:
				var fh := WorldPainter._hash(int(x) * 31 + j)
				var p := Vector2(x + (float(fh % 11) - 5.0) * g, coping_y - (5.0 + float((fh >> 4) % 4)) * g)
				_canvas.draw_circle(p, 1.1 * g, (flowers[(fh >> 8) % flowers.size()] as Color).lerp(Color("#3a3a4a"), night * 0.6))
		else:
			for j in 5:
				var gx := x + (float(j) - 2.0) * 2.2 * g
				_canvas.draw_line(Vector2(gx, coping_y - 4.5 * g), Vector2(gx + (float(j % 3) - 1.0) * 1.5 * g, coping_y - (10.0 + float(j % 2) * 3.0) * g), leaf.lightened(0.1), maxf(1.0 / _zoom, 1.0 * g))
		if night > 0.3 and (h >> 3) % 3 == 0:
			# Garden lantern: warm uplight in the planter at night.
			var lamp := Vector2(x + 5.0 * g, coping_y - 5.0 * g)
			_canvas.draw_circle(lamp, 6.0 * g, Color(1.0, 0.8, 0.45, 0.16 * night))
			_canvas.draw_circle(lamp, 1.2 * g, Color(1.0, 0.92, 0.7, 0.9 * night))
		x += 26.0 * g + float((h >> 6) % 3) * 4.0
		i += 1
	if highest and x1 - x0 >= 160.0:
		_paint_roof_canopy(x0, x1, coping_y, night)
	if highest and x1 - x0 >= 160.0:
		# Tower name sign on the highest roof.
		var w := 120.0
		var sign := Rect2(Vector2((x0 + x1) * 0.5 - w * 0.5, coping_y - 26.0 * _k), Vector2(w, 12.0 * _k))
		_canvas.draw_rect(Rect2(Vector2(sign.position.x + 10.0, sign.end.y), Vector2(2.0, 14.0 * _k)), Color("#55606c"))
		_canvas.draw_rect(Rect2(Vector2(sign.end.x - 12.0, sign.end.y), Vector2(2.0, 14.0 * _k)), Color("#55606c"))
		_canvas.draw_rect(sign, Color("#1f2a3a").lerp(Color("#0d1420"), night))
		_canvas.draw_rect(sign, Color(strip, 0.5 + 0.4 * night), false, maxf(1.0 / _zoom, 0.8 * _k))
		if sign.size.y * _zoom >= 7.0:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var screen: Rect2 = Rect2(_offset + sign.position * _zoom, sign.size * _zoom)
			var size := clampi(int(screen.size.y * 0.7), 8, 18)
			_canvas.draw_string(ThemeDB.fallback_font, Vector2(screen.position.x, screen.position.y + screen.size.y * 0.5 + float(size) * 0.36), "VERTICAL CITY TOWER", HORIZONTAL_ALIGNMENT_CENTER, screen.size.x, size, Color("#f2f6fa").lerp(Color("#ffe7a8"), night))
			_world()



func _bind_dynamic(main: Control, canvas: Control) -> void:
	_main = main
	_canvas = canvas
	_zoom = main._camera_zoom
	_offset = main._camera_offset
	WorldPainter.set_scale(main._world_floor_step(), main._world_floor_thickness())
	_k = WorldPainter.K
	_view = Rect2(-_offset / _zoom, _canvas.size / _zoom).grow(24.0)
	_detail = WorldPainter.STOREY * _zoom >= 26.0
	_world()



# ---------------------------------------------------------------- illustrated people sprites (close zoom)

## From this on-screen scale people use the illustrated sprites (assets/world/people, same style as the
## interiors). Sprites face right and are mirrored for facing left; they carry their own chair / bag / case.
const PEOPLE_SPRITE_SCALE := 0.9
var _people_sprites := {}


func _person_sprite(id: String) -> Texture2D:
	if not _people_sprites.has(id):
		var path := "res://assets/world/people/%s.png" % id
		_people_sprites[id] = load(path) if ResourceLoader.exists(path) else null
	return _people_sprites[id]


func _sprite_for(person_id: int, kind: String, pose: String, prop: String) -> String:
	var h := WorldPainter._hash(person_id)
	var female := (h >> 18) % 2 == 0
	var alt := (h >> 21) % 2 == 0  # second outfit variant
	if pose == "sit":
		if prop == "desk" or kind == "worker":
			if female:
				return "office_woman2_sit" if alt else "office_woman_sit"
			return "office_man2_sit" if alt else "office_man_sit"
		return "diner_woman_sit" if female else "diner_man_sit"
	if kind == "guest" or prop == "suitcase":
		return "hotel_guest"
	if prop == "bag":
		return "shopper_woman"
	if kind == "worker":
		if female:
			return "office_woman2_stand" if alt else "office_woman_stand"
		return "office_man2_stand" if alt else "office_man_stand"
	match (h >> 7) % 6:
		0:
			return "tourist_backpack"
		1:
			return "elder_man"
		2, 3:
			return "casual_woman2_stand" if alt else "casual_woman_stand"
	return "casual_man2_stand" if alt else "casual_man_stand"


func _draw_person_sprite(sprite: Texture2D, foot: Vector2, pose: String, facing: float, phase: float, night: float, person_id: int = 0) -> void:
	var height := (21.0 if pose == "sit" else 27.0) * _k * (0.94 + float(WorldPainter._hash(person_id) % 5) * 0.03)
	var width := height * float(sprite.get_width()) / float(sprite.get_height())
	var bob := -absf(sin(phase)) * 0.8 * _k if pose == "walk" else 0.0
	var shadow := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0
		shadow.append(foot + Vector2(cos(a) * 5.0 * _k, sin(a) * 1.1 * _k))
	_canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.26 - 0.1 * night))
	# Small stable colour shift per person so repeated sprites do not read as clones.
	var h := WorldPainter._hash(person_id * 7 + 3)
	var variant := Color(0.9 + float(h % 11) * 0.012, 0.9 + float((h >> 4) % 11) * 0.012, 0.9 + float((h >> 8) % 11) * 0.012)
	var tint := variant.lerp(Color(0.62, 0.66, 0.8), 0.4 * night)
	var top_left := foot + Vector2(-width * 0.5, -height + bob)
	if facing < 0.0:
		_canvas.draw_set_transform(_offset + Vector2(top_left.x + width, top_left.y) * _zoom, 0.0, Vector2(-_zoom, _zoom))
		_canvas.draw_texture_rect(sprite, Rect2(Vector2.ZERO, Vector2(width, height)), false, tint)
		_world()
	else:
		_canvas.draw_texture_rect(sprite, Rect2(top_left, Vector2(width, height)), false, tint)



## Curved glass canopy over the highest roof (mockup's rounded crown): a shallow arc of glazing with steel
## ribs, a steel edge and an LED line that lights at night. Presentation only; nothing is built there.
func _paint_roof_canopy(x0: float, x1: float, base_y: float, night: float) -> void:
	var inset := 10.0 * _k
	var rise := clampf((x1 - x0) * 0.11, 30.0 * _k, 90.0)
	var left := x0 + inset
	var right := x1 - inset
	var steps := 24
	var arc := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / float(steps)
		arc.append(Vector2(lerpf(left, right, t), base_y - 6.0 * _k - sin(PI * t) * rise))
	var fill := PackedVector2Array(arc)
	fill.append(Vector2(right, base_y - 6.0 * _k))
	fill.append(Vector2(left, base_y - 6.0 * _k))
	var glass := Color("#bfe3f7").lerp(Color("#22345a"), night)
	_canvas.draw_colored_polygon(fill, Color(glass, 0.24 + 0.14 * night))
	# Sky reflection band near the top of the arc by day.
	if night < 0.5:
		var band := PackedVector2Array()
		for i in steps + 1:
			var t := float(i) / float(steps)
			band.append(Vector2(lerpf(left, right, t), base_y - 6.0 * _k - sin(PI * t) * rise * 0.82))
		_canvas.draw_polyline(band, Color(1, 1, 1, 0.35 * (1.0 - night * 2.0)), maxf(1.0 / _zoom, 1.4 * _k))
	var steel := Color("#c9d2da").lerp(Color("#4a5260"), night * 0.8)
	var rib := left + 28.0
	while rib < right - 4.0:
		var t := (rib - left) / (right - left)
		_canvas.draw_line(Vector2(rib, base_y - 6.0 * _k), Vector2(rib, base_y - 6.0 * _k - sin(PI * t) * rise), Color(steel, 0.8), maxf(1.0 / _zoom, 0.8 * _k))
		rib += 28.0
	_canvas.draw_polyline(arc, steel, maxf(1.0 / _zoom, 2.0 * _k))
	_canvas.draw_line(Vector2(left, base_y - 6.0 * _k), Vector2(right, base_y - 6.0 * _k), steel, maxf(1.0 / _zoom, 1.4 * _k))
	if night > 0.3:
		_canvas.draw_polyline(arc, Color(0.62, 0.9, 1.0, 0.85 * night), maxf(1.0 / _zoom, 1.0 * _k))
		_canvas.draw_colored_polygon(fill, Color(1.0, 0.85, 0.55, 0.08 * night))



# ---------------------------------------------------------------- painted neighbour buildings

## Painted buildings (assets/world/city) for the street around the tower; procedural blocks are the fallback.
## The sprite keeps its aspect ratio: height from the planned storeys, width from the image, bottom on the
## ground, centred on the planned plot. Hazier and darker with distance and at night; lit windows at night.
const CITY_TALL := ["tower_glass", "tower_apartment", "tower_hotel"]
const CITY_LOW := ["low_shops", "low_brick", "low_office"]
var _city_sprites := {}


func _city_sprite(id: String) -> Texture2D:
	if not _city_sprites.has(id):
		var path := "res://assets/world/city/%s.png" % id
		_city_sprites[id] = load(path) if ResourceLoader.exists(path) else null
	return _city_sprites[id]


func _paint_neighbour_sprite(rect: Rect2, floors: int, h: int, night: float, haze: float, sky: Color) -> bool:
	var pool: Array = CITY_TALL if floors >= 9 else CITY_LOW
	var sprite := _city_sprite(str(pool[(h >> 5) % pool.size()]))
	if sprite == null:
		return false
	var height := rect.size.y
	var width := height * float(sprite.get_width()) / float(sprite.get_height())
	var target := Rect2(Vector2(rect.get_center().x - width * 0.5, rect.end.y - height), Vector2(width, height))
	var tint := Color(1, 1, 1).lerp(sky, haze * 0.8).lerp(Color(0.22, 0.27, 0.42), night * 0.78)
	_canvas.draw_texture_rect(sprite, target, false, tint)
	if night > 0.25:
		# Lit windows inside the central part of the facade (stable pattern per building).
		var storey := WorldPainter.STOREY
		var inner := Rect2(target.position + Vector2(width * 0.18, height * 0.1), Vector2(width * 0.64, height * 0.85))
		var cols := maxi(1, int(inner.size.x / 14.0))
		var rows := maxi(1, int(inner.size.y / storey))
		for r in rows:
			for c in cols:
				var roll := WorldPainter._hash(h + r * 31 + c * 7) % 10
				if roll >= 4:
					continue
				var lit := Color(1.0, 0.82, 0.52) if roll < 3 else Color(0.8, 0.9, 1.0)
				var wx := inner.position.x + (float(c) + 0.2) * inner.size.x / float(cols)
				var wy := inner.position.y + float(r) * storey + storey * 0.3
				_canvas.draw_rect(Rect2(Vector2(wx, wy), Vector2(inner.size.x / float(cols) * 0.55, storey * 0.38)), Color(lit, (0.75 - haze) * night))
	return true
