extends RefCounted
## Presentation-only grouping for actors too small to distinguish at distant zoom.

const INDIVIDUAL_ZOOM_THRESHOLD := 0.35
const FAR_BIN_WIDTH_CELLS := 3.0


static func build_batches(persons: Dictionary, zoom: float, skip_stair_travelers: bool = false) -> Array[Dictionary]:
	var batches: Array[Dictionary] = []
	var grouped: Dictionary = {}
	for person_id in persons:
		var person: Dictionary = persons[person_id]
		if str(person.get("state", "")) in ["Outside", "Riding", "Boarding"]:
			continue
		if skip_stair_travelers and str(person.get("state", "")) == "Stairs":
			continue
		var floor_number := int(person.get("floor", 1))
		var x := float(person.get("x", 0.0))
		var visitor := str(person.get("kind", "")) == "visitor"
		if zoom > INDIVIDUAL_ZOOM_THRESHOLD:
			batches.append({"floor": floor_number, "x": x, "visitor": visitor, "count": 1})
			continue
		var x_bin := floori(x / FAR_BIN_WIDTH_CELLS)
		var group_key := "%d:%d:%s" % [floor_number, x_bin, "visitor" if visitor else "other"]
		if not grouped.has(group_key):
			grouped[group_key] = {"floor": floor_number, "xTotal": 0.0, "visitor": visitor, "count": 0}
		var group: Dictionary = grouped[group_key]
		group["xTotal"] = float(group.xTotal) + x
		group["count"] = int(group.count) + 1
	for group_value in grouped.values():
		var group: Dictionary = group_value
		var count := int(group.count)
		batches.append({
			"floor": int(group.floor),
			"x": float(group.xTotal) / float(count),
			"visitor": bool(group.visitor),
			"count": count,
		})
	return batches
