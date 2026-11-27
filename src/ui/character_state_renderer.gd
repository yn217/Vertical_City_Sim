extends RefCounted
## Presentation-only animation selection based on an actor's current simulation state.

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
