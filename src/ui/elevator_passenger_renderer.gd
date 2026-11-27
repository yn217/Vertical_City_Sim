extends RefCounted
## Presentation-only layout for actors riding inside an elevator car.

static func marker_layout(shaft: Dictionary, persons: Dictionary, car_rect: Rect2, zoom: float) -> Array[Dictionary]:
	var riders: Array[Dictionary] = []
	var seen: Dictionary = {}
	for field in ["passengers", "boarding", "alighting"]:
		for raw_id in shaft.get(field, []):
			var person_id := int(raw_id)
			if seen.has(person_id) or not persons.has(person_id):
				continue
			var person: Dictionary = persons[person_id]
			# `passengers` is the authoritative in-car roster. `boarding` only
			# contains people physically at the entrance until on_board runs;
			# `alighting` remains in the car until on_alight runs.
			if field == "boarding" and str(person.get("state", "")) != "Boarding":
				continue
			if field == "alighting" and str(person.get("state", "")) != "Riding":
				continue
			if field == "passengers" and str(person.get("state", "")) == "Outside":
				continue
			seen[person_id] = true
			riders.append({"id": person_id, "visitor": str(person.get("kind", "")) == "visitor"})
	if riders.is_empty() or car_rect.size.x <= 0.0 or car_rect.size.y <= 0.0:
		return []
	if zoom <= 0.35:
		return _grouped_layout(riders, car_rect)
	return _individual_layout(riders, car_rect)


static func _individual_layout(riders: Array[Dictionary], car_rect: Rect2) -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	var columns := mini(3, riders.size())
	var rows := ceili(float(riders.size()) / float(columns))
	var spacing_x := car_rect.size.x / float(columns)
	# Keep riders in the car's upper window band. Landing panels can overlap
	# the car's lower half while it travels between floors.
	var spacing_y := car_rect.size.y * 0.48 / float(rows)
	var radius := minf(2.6, minf(spacing_x, spacing_y) * 0.28)
	for index in range(riders.size()):
		var rider: Dictionary = riders[index]
		var column := index % columns
		var row := floori(float(index) / float(columns))
		var position := car_rect.position + Vector2((float(column) + 0.5) * spacing_x, (float(row) + 0.5) * spacing_y)
		markers.append({
			"position": position,
			"radius": radius,
			"color": _person_color(bool(rider.visitor)),
			"count": 1,
			"personId": int(rider.id),
		})
	return markers


static func _grouped_layout(riders: Array[Dictionary], car_rect: Rect2) -> Array[Dictionary]:
	var counts := {"visitor": 0, "other": 0}
	for rider in riders:
		var group := "visitor" if bool(rider.visitor) else "other"
		counts[group] = int(counts[group]) + 1
	var active_groups: Array[String] = []
	for group in ["visitor", "other"]:
		if int(counts[group]) > 0:
			active_groups.append(group)
	var markers: Array[Dictionary] = []
	var radius := minf(4.0, minf(car_rect.size.x * 0.22, car_rect.size.y * 0.3))
	for index in range(active_groups.size()):
		var group := active_groups[index]
		var x_offset := 0.0
		if active_groups.size() > 1:
			x_offset = (float(index) - 0.5) * minf(car_rect.size.x * 0.25, 8.0)
		markers.append({
		"position": Vector2(car_rect.get_center().x + x_offset, car_rect.position.y + car_rect.size.y * 0.24),
			"radius": radius,
			"color": _person_color(group == "visitor"),
			"count": int(counts[group]),
			"group": group,
		})
	return markers


static func _person_color(visitor: bool) -> Color:
	return Color("#bb5369") if visitor else Color("#365d96")
