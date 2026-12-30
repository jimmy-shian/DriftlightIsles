class_name Inventory
extends RefCounted

signal changed
signal held_changed(id: String)

const STACK_LIMIT: int = 500

var _items: Dictionary = {}
var _totals: Dictionary = {}
var _held: String = ""
var _next: int = 1
var _batch_depth: int = 0
var _batch_changed: bool = false
var _batch_held: String = ""


func _init() -> void:
	_grant_instruments()


func begin_batch() -> void:
	if _batch_depth == 0:
		_batch_held = _held
	_batch_depth += 1


func end_batch() -> void:
	if _batch_depth == 0:
		return
	_batch_depth -= 1
	if _batch_depth > 0:
		return
	var dirty: bool = _batch_changed
	_batch_changed = false
	if _batch_held != _held:
		held_changed.emit(_held)
	if dirty:
		changed.emit()


func _notify_changed() -> void:
	if _batch_depth > 0:
		_batch_changed = true
	else:
		changed.emit()


func add(kind: String, meta: Dictionary = {}) -> String:
	if kind.is_empty():
		return ""
	var unique: bool = kind in ItemCatalog.INSTRUMENTS
	if unique and count(kind) > 0:
		return ""
	var id: String = kind if unique else str(meta.get("object_id", ""))
	if id.is_empty():
		while _items.has("%s#%d" % [kind, _next]):
			_next += 1
		id = "%s#%d" % [kind, _next]
		_next += 1
	if _items.has(id):
		return ""
	var kept: Dictionary = meta.duplicate(true)
	kept.erase("object_id")
	_store({"id": id, "kind": kind, "category": str(kept.get("category", ItemCatalog.category(kind))), "meta": kept})
	_notify_changed()
	return id


func take(kind: String) -> Dictionary:
	var rows: Array[Dictionary] = take_many(kind, 1)
	return {} if rows.is_empty() else rows[0]


func take_many(kind: String, amount: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if kind in ItemCatalog.INSTRUMENTS or amount <= 0 or count(kind) < amount:
		return rows
	var ids: Array = _items.keys()
	for i: int in range(ids.size() - 1, -1, -1):
		if _items[ids[i]]["kind"] == kind:
			rows.append(_remove(ids[i]))
			if rows.size() == amount:
				break
	_notify_changed()
	return rows


func take_id(object_id: String) -> Dictionary:
	if not _items.has(object_id) or _items[object_id]["kind"] in ItemCatalog.INSTRUMENTS:
		return {}
	var row: Dictionary = _remove(object_id)
	_notify_changed()
	return row


func spare(kind: String, skipped: Dictionary) -> String:
	if count(kind) == 0:
		return ""
	for id: String in _items:
		if _items[id]["kind"] == kind and not skipped.has(id):
			return id
	return ""


func put(rows: Array) -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in rows:
		var kept: Dictionary = row.duplicate(true)
		if _items.has(kept["id"]):
			var meta: Dictionary = kept["meta"]
			meta["was"] = kept["id"]
			while _items.has("%s#%d" % [kept["kind"], _next]):
				_next += 1
			kept["id"] = "%s#%d" % [kept["kind"], _next]
			_next += 1
		_store(kept)
		ids.append(kept["id"])
	if not rows.is_empty():
		_notify_changed()
	return ids


func convert(source: String) -> Dictionary:
	var recipe: Array = ItemCatalog.CONVERT.get(source, [])
	if recipe.is_empty() or supply(source) < 1:
		return {}
	begin_batch()
	if count(source) < 1:
		mend(source)
	var from: Dictionary = take(source)
	var made: Array[Dictionary] = []
	for i: int in int(recipe[1]):
		var meta: Dictionary = (from["meta"] as Dictionary).duplicate(true)
		meta.erase("category")
		meta["from"] = from["id"]
		var id: String = "%s~%d" % [from["id"], i]
		made.append({"id": id, "kind": recipe[0], "category": ItemCatalog.category(recipe[0]), "meta": meta})
	var ids: Array[String] = put(made)
	end_batch()
	return {"from": from, "to": ids}


func supply(kind: String) -> int:
	return count(kind) + count(ItemCatalog.SCRAP + kind) / BuildCut.SHARES


static func split_row(row: Dictionary) -> Dictionary:
	var pieces: Array[Dictionary] = []
	var ids: Array[String] = []
	for i: int in BuildCut.SHARES:
		var id: String = "%s/%d" % [row["id"], i]
		pieces.append({"id": id, "kind": ItemCatalog.SCRAP + str(row["kind"]), "category": ItemCatalog.category(row["kind"]), "meta": {"from": row["id"], "row": row.duplicate(true)}})
		ids.append(id)
	return {"from": row, "to": ids, "pieces": pieces}


func mend(kind: String) -> Dictionary:
	var scrap: String = ItemCatalog.SCRAP + kind
	if count(scrap) < BuildCut.SHARES:
		return {}
	var families: Dictionary = {}
	var all: Array[String] = []
	for id: String in _items:
		if _items[id]["kind"] == scrap:
			var parent: String = str(_items[id]["meta"].get("from", ""))
			if not families.has(parent):
				families[parent] = [] as Array[String]
			(families[parent] as Array).append(id)
			all.append(id)
	var whole: Dictionary = {}
	var used: Array[String] = all.slice(0, BuildCut.SHARES)
	for parent: String in families:
		var row: Variant = _items[families[parent][0]]["meta"].get("row")
		if families[parent].size() == BuildCut.SHARES and row is Dictionary and row.get("kind") == kind and row.get("id") == parent and row.get("meta") is Dictionary and not _items.has(parent):
			whole = row
			used = families[parent]
			break
	begin_batch()
	var gone: Array[Dictionary] = []
	for id: String in used:
		gone.append(_remove(id))
	var made: String = ""
	if whole.is_empty():
		made = add(kind)
	else:
		made = put([whole])[0]
	_notify_changed()
	end_batch()
	return {"scraps": gone, "whole": made}


func revert(batch: Dictionary) -> bool:
	if batch.has("scraps"):
		if not _items.has(batch["whole"]):
			return false
		_remove(batch["whole"])
		put(batch["scraps"])
		return true
	if batch.is_empty() or _items.has(batch["from"]["id"]):
		return false
	for id: String in batch["to"]:
		if not _items.has(id) or _items[id]["meta"].get("from", "") != batch["from"]["id"]:
			return false
	for id: String in batch["to"]:
		_remove(id)
	put([batch["from"]])
	return true


func stacks(category: String) -> Array[Dictionary]:
	var groups: Dictionary = {}
	for row: Dictionary in _items.values():
		if row["category"] != category:
			continue
		var kind: String = row["kind"]
		if not groups.has(kind):
			groups[kind] = [] as Array[Dictionary]
		var piles: Array[Dictionary] = groups[kind]
		if piles.is_empty() or (piles[-1]["ids"] as Array).size() >= STACK_LIMIT:
			piles.append({"kind": kind, "ids": [], "origins": {}})
		var pile: Dictionary = piles[-1]
		(pile["ids"] as Array).append(row["id"])
		var origin: String = str(row["meta"].get("origin", ""))
		if origin != "":
			pile["origins"][origin] = int(pile["origins"].get(origin, 0)) + 1
	var result: Array[Dictionary] = []
	for kind: String in groups:
		result.append_array(groups[kind])
	return result


func has(object_id: String, kind: String = "") -> bool:
	return _items.has(object_id) and (kind.is_empty() or _items[object_id]["kind"] == kind)


func count(kind: String) -> int:
	return int(_totals.get(kind, 0))


func list(category: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in _items.values():
		if row["category"] == category:
			rows.append(row.duplicate(true))
	return rows


func size() -> int:
	return _items.size()


func hold(object_id: String) -> void:
	if object_id != "" and not _items.has(object_id):
		return
	if _held == object_id:
		return
	_held = object_id
	if _batch_depth == 0:
		held_changed.emit(_held)


func held() -> Dictionary:
	return (_items.get(_held, {}) as Dictionary).duplicate(true)


func export_state() -> Dictionary:
	return {"items": _items.values().duplicate(true), "held": _held, "next": _next}


func import_state(data: Dictionary) -> void:
	_items.clear()
	_totals.clear()
	_next = int(clampf(Garden.number(data.get("next"), 1.0), 1.0, 1.0e15))
	var rows: Variant = data.get("items", [])
	if rows is Array:
		for row: Variant in rows:
			if not row is Dictionary:
				continue
			var id: String = str((row as Dictionary).get("id", ""))
			var kind: String = str((row as Dictionary).get("kind", ""))
			if id.is_empty() or kind.is_empty():
				continue
			var meta: Variant = (row as Dictionary).get("meta", {})
			var kept: Dictionary = (row as Dictionary).duplicate(true)
			kept.merge({"id": id, "kind": kind, "category": str(kept.get("category", ItemCatalog.category(kind))), "meta": meta if meta is Dictionary else {}}, true)
			if _items.has(id) and kind in ItemCatalog.INSTRUMENTS:
				continue
			if _items.has(id) or (id in ItemCatalog.INSTRUMENTS and kind != id):
				var kept_meta: Dictionary = kept["meta"]
				kept_meta["was"] = id
				while _items.has("%s#%d" % [kind, _next]):
					_next += 1
				kept["id"] = "%s#%d" % [kind, _next]
				_next += 1
			_store(kept)
	_grant_instruments()
	var wanted: String = str(data.get("held", ""))
	_held = wanted if _items.has(wanted) else ""
	held_changed.emit(_held)
	changed.emit()


func _grant_instruments() -> void:
	for kind: String in ItemCatalog.INSTRUMENTS:
		if not _items.has(kind):
			_store({"id": kind, "kind": kind, "category": "instrument", "meta": {}})


func _store(row: Dictionary) -> void:
	_items[row["id"]] = row
	_totals[row["kind"]] = count(row["kind"]) + 1


func _remove(object_id: String) -> Dictionary:
	var row: Dictionary = _items[object_id]
	_items.erase(object_id)
	_totals[row["kind"]] = count(row["kind"]) - 1
	if _held == object_id:
		hold("")
	return row
