class_name SaveKeep
extends RefCounted


static func leftover(raw: Variant, live: Variant) -> Variant:
	if raw is Dictionary and live is Dictionary:
		var kept: Dictionary = {}
		for key: Variant in raw:
			if not (live as Dictionary).has(key):
				kept[key] = raw[key]
				continue
			var inner: Variant = leftover(raw[key], live[key])
			if inner != null:
				kept[key] = inner
		return null if kept.is_empty() else kept
	if raw is Array and live is Array:
		var known: Dictionary = {}
		for row: Variant in live:
			known[_identity(row)] = true
		var rest: Array = (raw as Array).filter(func(row: Variant) -> bool: return _identity(row) != "" and not known.has(_identity(row)))
		return null if rest.is_empty() else rest
	return null


static func merged(live: Variant, kept: Variant) -> Variant:
	if live is Dictionary and kept is Dictionary:
		var result: Dictionary = (live as Dictionary).duplicate(true)
		for key: Variant in kept:
			result[key] = merged(result[key], kept[key]) if result.has(key) else kept[key]
		return result
	if live is Array and kept is Array:
		var known: Dictionary = {}
		for row: Variant in live:
			known[_identity(row)] = true
		return (live as Array) + (kept as Array).filter(func(row: Variant) -> bool: return not known.has(_identity(row)))
	return live


static func _identity(row: Variant) -> String:
	if row is Dictionary:
		return str((row as Dictionary).get("id", ""))
	return row if row is String else ""
