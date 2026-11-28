extends Control
## Small overview map (bottom-right of the world): built storeys coloured by facility category, the
## elevator shafts, and the rectangle the camera currently shows. Click or drag to move the camera.
## Read-only view of Game.sim; camera changes go through main._camera_offset only.

const UiTheme := preload("res://src/ui/ui_theme.gd")

var main: Control
var _frame := Rect2()  # world rect mapped into this control
var _scale := 1.0


func _ready() -> void:
	custom_minimum_size = Vector2(150, 170)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = Locale.translate_text("ミニマップ: クリックでその位置へ移動")


func _world_bounds() -> Rect2:
	var extent: Dictionary = main._built_extent()
	var sim = Game.sim
	var center_x: float = main._world_view.size.x / 2.0
	var top_floor := mini(int(sim.max_floor), int(extent.top) + 2)
	var top_y: float = main._floor_base_line(top_floor) - main._world_floor_step()
	var bottom_y: float = main._floor_base_line(int(extent.bottom)) + 20.0
	var first := maxi(0, int(extent.first) - 4)
	var last := mini(int(sim.width) - 1, int(extent.last) + 4)
	return Rect2(Vector2(center_x + float(first - 32) * 24.0, top_y), Vector2(float(last - first + 1) * 24.0, bottom_y - top_y))


func _draw() -> void:
	var sim = Game.sim
	if sim == null or main == null:
		return
	var box := Rect2(Vector2.ZERO, size)
	draw_style_box(UiTheme.box(UiTheme.PANEL_GLASS, Color(UiTheme.BORDER, 0.9), 8, 1, 0), box)
	var inner := box.grow(-8.0)
	var world := _world_bounds()
	_scale = minf(inner.size.x / world.size.x, inner.size.y / world.size.y)
	var used := world.size * _scale
	var origin := inner.position + (inner.size - used) * 0.5
	_frame = Rect2(origin, used)
	var to_map := func(p: Vector2) -> Vector2: return origin + (p - world.position) * _scale
	var center_x: float = main._world_view.size.x / 2.0
	var storey: float = main._world_floor_step()
	var ground: Vector2 = to_map.call(Vector2(world.position.x, main._floor_base_line(1)))
	draw_rect(Rect2(Vector2(origin.x, ground.y), Vector2(used.x, origin.y + used.y - ground.y)), Color("#3d3428"))
	# One rect per contiguous built run (not per cell): the minimap redraws with the world every frame.
	for floor_number in sim.floors:
		var row: Array = sim.floors[floor_number]
		var line: float = main._floor_base_line(int(floor_number))
		var cell := 0
		while cell < row.size():
			if int(row[cell]) == 0:
				cell += 1
				continue
			var start := cell
			while cell < row.size() and int(row[cell]) != 0:
				cell += 1
			var p: Vector2 = to_map.call(Vector2(center_x + float(start - 32) * 24.0, line - storey))
			draw_rect(Rect2(p, Vector2(maxf(1.0, float(cell - start) * 24.0 * _scale), maxf(1.0, storey * _scale - 0.5))), Color("#5b6778"))
	for facility in sim.facilities.values():
		var definition: Dictionary = sim.definitions[str(facility.definitionId)]
		var color: Color = UiTheme.CATEGORY_COLORS.get(str(definition.get("category", "")), Color("#8BA3B8"))
		var line: float = main._floor_base_line(int(facility.floor))
		var h := float(definition.heightFloors) * storey
		var p: Vector2 = to_map.call(Vector2(center_x + (float(facility.x) - 32.0) * 24.0, line - h))
		draw_rect(Rect2(p, Vector2(maxf(1.0, float(definition.widthCells) * 24.0 * _scale - 0.5), maxf(1.0, h * _scale - 0.5))), color)
	for shaft in sim.shafts.values():
		var top: Vector2 = to_map.call(Vector2(center_x + (float(shaft.x) - 32.0) * 24.0, main._floor_base_line(int(shaft.top)) - storey))
		var bottom: Vector2 = to_map.call(Vector2(0, main._floor_base_line(int(shaft.bottom))))
		draw_rect(Rect2(top, Vector2(maxf(1.5, 48.0 * _scale), bottom.y - top.y)), Color("#7fd3f2"))
	# Camera view rectangle.
	var view_world := Rect2(-main._camera_offset / main._camera_zoom, main._world_view.size / main._camera_zoom)
	var a: Vector2 = to_map.call(view_world.position)
	var b: Vector2 = to_map.call(view_world.end)
	var view_rect := Rect2(a, b - a).intersection(inner.grow(2.0))
	draw_rect(view_rect, Color(1, 1, 1, 0.08))
	draw_rect(view_rect, Color("#F2C96B"), false, 1.5)


func _gui_input(event: InputEvent) -> void:
	var press: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var drag: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if not (press or drag) or _scale <= 0.0:
		return
	var world := _world_bounds()
	var target: Vector2 = world.position + (event.position - _frame.position) / _scale
	main._camera_offset = main._world_view.size / 2.0 - target * main._camera_zoom
	main._world_view.queue_redraw()
	queue_redraw()
	accept_event()
