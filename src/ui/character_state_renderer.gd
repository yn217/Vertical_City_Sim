extends RefCounted
## Presentation-only animation selection based on an actor's current simulation state.

static func uses_walk_cycle(state: String) -> bool:
	return state in ["Walking", "Stairs"]


static func candidate_animation_for_state(state: String, review_action: String = "") -> String:
	if uses_walk_cycle(state):
		return "walk"
	if state == "Waiting":
		return "idle"
	if state == "Using" and review_action in ["sit", "rest"]:
		return "sit"
	return ""
