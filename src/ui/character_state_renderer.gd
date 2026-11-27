extends RefCounted
## Presentation-only animation selection based on an actor's current simulation state.

static func uses_walk_cycle(state: String) -> bool:
	return state in ["Walking", "Stairs"]


static func candidate_animation_for_state(state: String) -> String:
	if uses_walk_cycle(state):
		return "walk"
	if state == "Waiting":
		return "idle"
	return ""
