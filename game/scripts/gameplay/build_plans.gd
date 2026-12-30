class_name BuildPlans
extends Node

signal changed

const LIMIT: int = 24
const PREFIX: String = "plan:"
const MAX_INT: int = 9223372036854775807

var _rows: Array[Dictionary] = []
var _foreign: Array = []
var _next: int = 1
var _extra: Dictionary = {}


func _init() -> void:
	name = "Plans"
	add_to_group(&"save_block")


func save_key() -> String:
	return "blueprints"


func ids() -> Array[String]:
	var list: Array[String] = []
	for row: Dictionary in _rows:
		if not parts(PREFIX + str(int(row["id"]))).is_empty():
			list.append(PREFIX + str(int(row["id"])))
	return list


func label(id: String) -> String:
	var row: Dictionary = _find(id)
	return "" if row.is_empty() else str(row.get("label", "藍圖"))


func is_full() -> bool:
	return _rows.size() >= LIMIT


func store(list: Array[Dictionary]) -> String:
	if list.is_empty():
		return ""
	var layout: Array = _layout(list)
	var same: String = _same(layout)
	if same != "":
		return same
	if is_full() or _next >= MAX_INT:
		return ""
	var id: int = _next
	_rows.append({"id": id, "label": "藍圖%d" % id, "parts": layout})
	if parts(PREFIX + str(id)).is_empty():
		_rows.pop_back()
		return ""
	_next += 1
	changed.emit()
	return PREFIX + str(id)


func _same(layout: Array) -> String:
	for id: String in ids():
		if _layout(parts(id)) == layout:
			return id
	return ""


func _layout(list: Array[Dictionary]) -> Array:
	var layout: Array = []
	for item: Dictionary in list:
		var at: Vector3 = item["offset"]
		var row: Dictionary = {"id": item["id"], "x": at.x, "y": at.y, "z": at.z, "turn": int(item["turn"])}
		var cuts: Variant = (item.get("extra", {}) as Dictionary).get("cut", [])
		if cuts is Array and not cuts.is_empty():
			row["cut"] = cuts.duplicate(true)
		layout.append(row)
	return layout


func erase(id: String) -> bool:
	var row: Dictionary = _find(id)
	if row.is_empty():
		return false
	_rows.erase(row)
	changed.emit()
	return true


func parts(id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var layout: Variant = _find(id).get("parts", [])
	if not layout is Array:
		return list
	for item: Variant in layout:
		if not item is Dictionary or not BuildCatalog.PIECES.has(str((item as Dictionary).get("id", ""))) or not BuildCatalog.available(str(item["id"])):
			return [] as Array[Dictionary]
		for field: String in ["x", "y", "z", "turn"]:
			var value: Variant = item.get(field, 0)
			if not (value is int or value is float) or not is_finite(float(value)):
				return [] as Array[Dictionary]
		var at := Vector3(float(item.get("x", 0.0)), float(item.get("y", 0.0)), float(item.get("z", 0.0)))
		if not at.is_finite():
			return [] as Array[Dictionary]
		var made: Dictionary = BuildCatalog.part(str(item["id"]), at.x, at.y, at.z, posmod(int(item.get("turn", 0)), 4))
		if item.has("cut"):
			if not BuildCatalog.is_raw(str(item["id"])) or BuildCut.shares(str(item["id"]), item["cut"]) not in range(1, BuildCut.SHARES):
				return [] as Array[Dictionary]
			made["extra"] = {"cut": (item["cut"] as Array).duplicate(true)}
		list.append(made)
	return list


func export_state() -> Dictionary:
	var state: Dictionary = _extra.duplicate(true)
	var rows: Array = []
	rows.append_array(_rows)
	rows.append_array(_foreign)
	state["rows"] = rows.duplicate(true)
	state["next"] = _next
	return state


func import_state(data: Variant) -> void:
	_rows.clear()
	_foreign.clear()
	_next = 1
	_extra = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	var saved: Variant = _extra.get("rows", [])
	_extra.erase("rows")
	if saved is Array:
		var seen: Dictionary = {}
		for row: Variant in saved:
			var id: int = _number(row.get("id")) if row is Dictionary else 0
			if id <= 0 or seen.has(id) or _rows.size() >= LIMIT:
				_foreign.append(row)
				continue
			_rows.append(row)
			if parts(PREFIX + str(id)).is_empty():
				_rows.pop_back()
				_foreign.append(row)
				continue
			seen[id] = true
			_next = maxi(_next, id + 1)
	_next = maxi(_next, _number(_extra.get("next")))
	changed.emit()


func _number(value: Variant) -> int:
	if (value is int or value is float) and is_finite(float(value)) and value > 0 and value == floorf(float(value)) and value < MAX_INT:
		return int(value)
	return 0


func _find(id: String) -> Dictionary:
	for row: Dictionary in _rows:
		if PREFIX + str(int(row["id"])) == id:
			return row
	return {}
