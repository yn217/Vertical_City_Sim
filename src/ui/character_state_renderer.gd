extends RefCounted
## Presentation helpers derived from the actor's current simulation state.

static func uses_walk_cycle(state: String) -> bool:
	return state in ["Walking", "Stairs"]


static func candidate_animation_for_state(state: String, review_action: String = "") -> String:
	if uses_walk_cycle(state):
		return "walk"
	if state in ["Waiting", "Riding"]:
		return "idle"
	if state == "Using" and review_action in ["sit", "rest"]:
		return "sit"
	return ""


static func candidate_walk_flips_horizontally(state: String, current_x: float, target_x: float, from_floor: int, to_floor: int) -> bool:
	if state == "Walking":
		return target_x < current_x - 0.0001
	if state == "Stairs":
		# The reviewed stair art rises from lower-left to upper-right.
		return to_floor < from_floor
	return false


static func interpolated_walk_x(state: String, current_x: float, target_x: float, interpolation_ms: float, walk_cells_per_second: float) -> float:
	if state != "Walking" or walk_cells_per_second <= 0.0:
		return current_x
	var bounded_ms := clampf(interpolation_ms, 0.0, 1000.0)
	return move_toward(current_x, target_x, walk_cells_per_second * bounded_ms / 1000.0)
