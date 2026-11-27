extends RefCounted
## Deterministic min-heap of scheduled simulation events.
## Entry: [time_ms, priority, entity_id, seq, kind, generation]
## Ordered by time -> priority -> stable entity id -> issue sequence.

var items: Array = []


func push(entry: Array) -> void:
	items.append(entry)
	var index := items.size() - 1
	while index > 0:
		var parent := (index - 1) >> 1
		if _less(items[index], items[parent]):
			var tmp: Array = items[index]
			items[index] = items[parent]
			items[parent] = tmp
			index = parent
		else:
			break


func peek() -> Array:
	return items[0] if not items.is_empty() else []


func pop() -> Array:
	if items.is_empty():
		return []
	var top: Array = items[0]
	var last: Array = items.pop_back()
	if not items.is_empty():
		items[0] = last
		var index := 0
		var count := items.size()
		while true:
			var left := index * 2 + 1
			var right := left + 1
			var smallest := index
			if left < count and _less(items[left], items[smallest]):
				smallest = left
			if right < count and _less(items[right], items[smallest]):
				smallest = right
			if smallest == index:
				break
			var tmp: Array = items[index]
			items[index] = items[smallest]
			items[smallest] = tmp
			index = smallest
	return top


func size() -> int:
	return items.size()


func sorted_items() -> Array:
	var copy := items.duplicate(true)
	copy.sort_custom(_less)
	return copy


static func _less(a: Array, b: Array) -> bool:
	for i in 4:
		if int(a[i]) != int(b[i]):
			return int(a[i]) < int(b[i])
	return false
