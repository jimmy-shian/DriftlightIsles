class_name CompanionRoster
extends RefCounted

signal changed

const PLACES: Array[String] = ["home", "follow", "stay", "stored", "ride"]
const NAME_LIMIT: int = 12
const WIDE_SPACES: Array[int] = [0x3000, 0x00A0]
const UNSEEN: Array[int] = [0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF]
const LOST: float = 100000.0

var _rows: Dictionary = {}
var _other: Array = []
var _extra: Dictionary = {}
var _next: int = 1


static func clean_name(text: String) -> String:
	var kept: String = ""
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		if code in WIDE_SPACES:
			kept += " "
		elif code >= 32 and code != 127 and code not in UNSEEN:
			kept += text[i]
	return kept.strip_edges().left(NAME_LIMIT).strip_edges()


func add(species: String, title: String, extra: Dictionary = {}) -> String:
	var name: String = clean_name(title)
	if name.is_empty() or not SpeciesBook.known(species):
		return ""
	var id: String = "c%d" % _next
	while taken(id):
		_next += 1
		id = "c%d" % _next
	_next += 1
	var place: String = str(extra.get("place", "stored"))
	var size: float = clampf(_number(extra.get("size"), 1.0), 0.4, 1.4)
	var row: Dictionary = {"id": id, "name": name, "species": species, "place": place if place in PLACES else "stored", "forms": [], "form": "", "size": size}
	row.merge(extra)
	_rows[id] = row
	changed.emit()
	return id


func taken(id: String) -> bool:
	if _rows.has(id):
		return true
	for row: Variant in _other:
		if row is Dictionary and str((row as Dictionary).get("id", "")) == id:
			return true
	return false


func has(id: String) -> bool:
	return _rows.has(id)


func row(id: String) -> Dictionary:
	return _rows.get(id, {})


func ids() -> Array[String]:
	var found: Array[String] = []
	found.assign(_rows.keys())
	return found


func size() -> int:
	return _rows.size()


func rename(id: String, title: String) -> bool:
	var name: String = clean_name(title)
	if name.is_empty() or not _rows.has(id):
		return false
	_rows[id]["name"] = name
	changed.emit()
	return true


func put(id: String, place: String) -> bool:
	if not _rows.has(id) or place not in PLACES:
		return false
	if _rows[id]["place"] != place:
		_rows[id]["place"] = place
		changed.emit()
	return true


func unlock(id: String, form: String) -> bool:
	if not _rows.has(id) or form not in SpeciesBook.forms(_rows[id]["species"]) or form in _rows[id]["forms"]:
		return false
	_rows[id]["forms"].append(form)
	_rows[id]["form"] = form
	changed.emit()
	return true


func wear(id: String, form: String) -> bool:
	if not _rows.has(id) or (form != "" and (form not in _rows[id]["forms"] or form not in SpeciesBook.forms(_rows[id]["species"]))):
		return false
	_rows[id]["form"] = form
	changed.emit()
	return true


func set_spot(id: String, key: String, isle: String, local: Vector3) -> void:
	if _rows.has(id) and local.is_finite():
		var saved: Dictionary = spot(id, key)
		saved.merge({"isle": isle, "x": local.x, "y": local.y, "z": local.z}, true)
		_rows[id][key] = saved


func set_turn(id: String, turn: float) -> void:
	var saved: Dictionary = spot(id, "at")
	if not saved.is_empty() and is_finite(turn):
		saved["turn"] = snappedf(wrapf(turn, -PI, PI), 0.001)


func turn_of(id: String) -> float:
	return _number(spot(id, "at").get("turn"), 0.0)


func spot(id: String, key: String) -> Dictionary:
	var found: Variant = row(id).get(key)
	return found if found is Dictionary else {}


func export_state() -> Dictionary:
	var state: Dictionary = _extra.duplicate(true)
	state["rows"] = _rows.values().duplicate(true) + _other.duplicate(true)
	state["next"] = _next
	return state


func import_state(data: Variant) -> void:
	_rows.clear()
	_other.clear()
	_extra.clear()
	_next = 1
	if not data is Dictionary:
		changed.emit()
		return
	_next = maxi(int(_number((data as Dictionary).get("next"), 1.0)), 1)
	for key: Variant in data:
		if key != "next" and key != "rows":
			_extra[key] = data[key].duplicate(true) if data[key] is Array or data[key] is Dictionary else data[key]
	var rows: Variant = (data as Dictionary).get("rows")
	if rows is Array:
		var seen: Dictionary = {}
		for found: Variant in rows:
			if found is Dictionary and found.has("id"):
				var id: String = str(found["id"])
				if not id.is_empty():
					if seen.has(id):
						continue
					seen[id] = true
			_take(found)
	changed.emit()


func _take(found: Variant) -> void:
	if not found is Dictionary or not found.get("id") is String or found["id"] == "":
		return
	var source: Dictionary = found
	var id: String = source["id"]
	var species: String = str(source.get("species", ""))
	if not SpeciesBook.known(species):
		_other.append(source.duplicate(true))
		return
	var row: Dictionary = source.duplicate(true)
	row["id"] = id
	row["species"] = species
	var name: String = clean_name(str(source.get("name", "")))
	row["name"] = name if name != "" else SpeciesBook.label(species)
	row["place"] = str(source.get("place", "stored"))
	if row["place"] not in PLACES:
		row["place"] = "stored"
	if row["place"] == "ride":
		row["place"] = "follow"
	var forms: Array = []
	if source.get("forms") is Array:
		for form: Variant in source["forms"]:
			if str(form) not in forms:
				forms.append(str(form))
	row["forms"] = forms
	row["form"] = str(source.get("form", ""))
	if row["form"] != "" and (row["form"] not in forms or row["form"] not in SpeciesBook.forms(species)):
		row["form"] = ""
	row["size"] = clampf(_number(source.get("size"), 1.0), 0.4, 1.4)
	for key: String in ["home", "at"]:
		if row.has(key) and not _good_spot(row[key]):
			row.erase(key)
	_rows[id] = row


func _good_spot(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for axis: String in ["x", "y", "z"]:
		if absf(_number((value as Dictionary).get(axis), INF)) > LOST:
			return false
	return (value as Dictionary).get("isle") is String


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is int or value is float) and is_finite(float(value)) else fallback
