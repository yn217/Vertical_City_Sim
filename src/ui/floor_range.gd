extends RefCounted
## Converts inclusive mouse-cell endpoints to the half-open runtime floor range.

static func from_drag(first_cell: int, last_cell: int) -> Vector2i:
	return Vector2i(mini(first_cell, last_cell), maxi(first_cell, last_cell) + 1)
