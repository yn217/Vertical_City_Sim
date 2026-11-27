extends RefCounted
## Presentation-only animation selection based on an actor's current simulation state.

static func uses_walk_cycle(state: String) -> bool:
	return state in ["Walking", "Stairs"]
