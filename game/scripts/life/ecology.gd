class_name Ecology
extends Node

signal changed(id: String, count: int)

const HOME: String = "home"
const ISLE_HABITATS: Dictionary = {
	"home": ["grass", "forest", "wet"],
	"home_isle": ["grass", "forest"],
	"wetland": ["wet"],
	"windland": ["grass"],
	"caveland": ["forest", "grass"],
	"coldland": ["snow"],
}
const OWN_KEYS: Array[String] = ["id", "species", "habitat", "young", "adult", "old", "capacity", "links", "fed", "water", "keeper", "seen", "count"]
const SUMMARY_LINES: int = 4
const BLOOM: float = 1.25
const REGION_ISLES: Dictionary[String, String] = {"home": "home", "forest": "home_isle", "water": "wetland", "sky": "windland", "cold": "coldland"}

var _rows: Array[Dictionary] = []
var _places: Dictionary = {}
var _starts: Dictionary = {}
var _bases: Dictionary[String, float] = {}
var _bloom: Array[String] = []
var _herd_ids: Array[String] = []
var _row_extra: Dictionary = {}
var _state_extra: Dictionary = {}
var _kept: Array = []


func _init() -> void:
	var numbers: Dictionary = {}
	for herd: Dictionary in Wildlife.HERDS:
		var isle: String = str(herd.get("isle", HOME))
		var kind: String = herd["kind"]
		var key: String = "%s:%s" % [isle, kind]
		var number: int = numbers.get(key, 0)
		numbers[key] = number + 1
		var id: String = "%s:%d" % [key, number]
		var count: float = float(herd["count"])
		_herd_ids.append(id)
		_add(PopulationModel.make_row(id, kind, _habitat(isle, kind), count, count * float(SpeciesBook.row(kind).get("room", 1.0))), count)
	for row: Dictionary in _rows:
		var roams: bool = SpeciesBook.row(row["species"]).get("roams", false)
		for other: Dictionary in _rows:
			if row["id"] == other["id"] or row["species"] != other["species"]:
				continue
			if roams or PopulationModel.isle_of(row["id"]) == PopulationModel.isle_of(other["id"]):
				(row["links"] as Array).append(other["id"])


func set_bloom(regions: Array[String]) -> void:
	_bloom = regions.duplicate()
	var isles: Array[String] = []
	for region: String in regions:
		if REGION_ISLES.has(region):
			isles.append(REGION_ISLES[region])
	for id: String in _herd_ids:
		var base: float = _bases[id]
		_rows[_places[id]]["capacity"] = maxf(base * BLOOM, base + 1.0) if PopulationModel.isle_of(id) in isles else base


func bloomed() -> Array[String]:
	return _bloom.duplicate()


func add_water(id: String, species: String, count: float, capacity: float, links: Array = [], keeper: bool = false) -> bool:
	if id.is_empty() or not SpeciesBook.is_fish(species):
		return false
	if _places.has(id):
		var row: Dictionary = _rows[_places[id]]
		if row["species"] != species or not row["water"]:
			return false
		row["capacity"] = PopulationModel.amount(capacity, 0.0)
		row["links"] = links.duplicate()
		row["keeper"] = keeper
		return true
	var start: float = PopulationModel.amount(count, 0.0)
	_add(PopulationModel.make_row(id, species, "water", start, capacity, links, true, keeper), start)
	for i: int in _kept.size():
		if _matches(_kept[i], id, species):
			_load_row(_rows[_places[id]], _kept[i])
			_kept.remove_at(i)
			break
	return true


func rows() -> Array:
	var result: Array = []
	for row: Dictionary in _rows:
		var copy: Dictionary = row.duplicate(true)
		copy["count"] = row["seen"]
		result.append(copy)
	return result


func count_of(id: String) -> int:
	return int(_rows[_places[id]]["seen"]) if _places.has(id) else 0


func counts() -> Dictionary:
	var result: Dictionary = {}
	for row: Dictionary in _rows:
		result[row["id"]] = int(row["seen"])
	return result


func species_counts() -> Dictionary:
	var result: Dictionary = {}
	for row: Dictionary in _rows:
		result[row["species"]] = int(result.get(row["species"], 0)) + int(row["seen"])
	return result


func id_of_herd(index: int) -> String:
	return _herd_ids[index] if index >= 0 and index < _herd_ids.size() else ""


func herd_of(id: String) -> int:
	return _herd_ids.find(id)


func home_patch(species: String, home: Dictionary) -> String:
	if home.is_empty():
		return ""
	var isle: String = "home_isle" if home["isle"] == "forest" else str(home["isle"])
	var spot := Vector2(float(home["x"]), float(home["z"]))
	var nearest: String = ""
	var best: float = INF
	for i: int in Wildlife.HERDS.size():
		var herd: Dictionary = Wildlife.HERDS[i]
		if herd["kind"] != species or herd.get("isle", HOME) != isle:
			continue
		var at: Vector3 = herd["at"]
		var gap: float = spot.distance_to(Vector2(at.x, at.z))
		if gap < best and gap <= float(herd["reach"]):
			nearest = _herd_ids[i]
			best = gap
	return nearest


func take(id: String) -> bool:
	if not _places.has(id):
		return false
	var before: Dictionary = counts()
	if not PopulationModel.take(_rows[_places[id]]):
		return false
	_tell(before)
	return true


func give(id: String) -> bool:
	if not _places.has(id):
		return false
	var before: Dictionary = counts()
	PopulationModel.give(_rows[_places[id]])
	_tell(before)
	return true


func set_amount(id: String, amount: float) -> void:
	if not _places.has(id) or not is_finite(amount) or amount < 0.0:
		return
	var before: Dictionary = counts()
	PopulationModel.fill(_rows[_places[id]], amount)
	_tell(before)


func advance(seconds: float, residents: Dictionary = {}) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		return
	var before: Dictionary = counts()
	PopulationModel.advance(_rows, seconds, residents)
	for row: Dictionary in _rows:
		PopulationModel.settle(row)
	_tell(before)


func summary(before: Dictionary) -> Array[String]:
	var species: Array[String] = []
	var was: Dictionary = {}
	var now: Dictionary = {}
	for row: Dictionary in _rows:
		if not before.has(row["id"]):
			continue
		var kind: String = row["species"]
		if not species.has(kind):
			species.append(kind)
		was[kind] = int(was.get(kind, 0)) + roundi(PopulationModel.amount(before[row["id"]], 0.0))
		now[kind] = int(now.get(kind, 0)) + int(row["seen"])
	var lines: Array[String] = []
	while lines.size() < SUMMARY_LINES:
		var best: String = ""
		var gap: int = 0
		for kind: String in species:
			if absi(int(now[kind]) - int(was[kind])) > gap:
				gap = absi(int(now[kind]) - int(was[kind]))
				best = kind
		if best.is_empty():
			break
		species.erase(best)
		var label: String = SpeciesBook.label(best)
		if int(now[best]) == 0:
			lines.append("%s暫時不見蹤影了" % label)
		elif int(was[best]) == 0:
			lines.append("%s來到這裡了" % label)
		else:
			lines.append("%s%s了，現在約 %d 隻" % [label, "變多" if int(now[best]) > int(was[best]) else "變少", int(now[best])])
	return lines


func export_state() -> Dictionary:
	var state: Dictionary = _state_extra.duplicate(true)
	var list: Array = []
	for row: Dictionary in _rows:
		var item: Dictionary = (_row_extra.get(row["id"], {}) as Dictionary).duplicate(true)
		for key: String in ["id", "species", "young", "adult", "old", "seen"]:
			item[key] = row[key]
		list.append(item)
	list.append_array(_kept.duplicate(true))
	state["rows"] = list
	return state


func import_state(data: Variant) -> void:
	if not data is Dictionary:
		return
	var before: Dictionary = counts()
	var state: Dictionary = data
	_state_extra = state.duplicate(true)
	_state_extra.erase("rows")
	_row_extra.clear()
	_kept.clear()
	for row: Dictionary in _rows:
		PopulationModel.fill(row, _starts[row["id"]])
		row["fed"] = 1.0
	var loaded: Dictionary = {}
	var list: Variant = state.get("rows")
	if list is Array:
		for item: Variant in list:
			var id: String = _id_in(item)
			if _places.has(id) and not loaded.has(id) and _matches(item, id, _rows[_places[id]]["species"]):
				loaded[id] = true
				_load_row(_rows[_places[id]], item)
			else:
				_kept.append(item.duplicate(true) if item is Dictionary or item is Array else item)
	_tell(before)


func _add(row: Dictionary, start: float) -> void:
	_places[row["id"]] = _rows.size()
	_bases[row["id"]] = float(row["capacity"])
	_starts[row["id"]] = start
	_rows.append(row)


func _habitat(isle: String, kind: String) -> String:
	var choices: Array = SpeciesBook.row(kind).get("habitats", [])
	for habitat: String in choices:
		if (ISLE_HABITATS.get(isle, []) as Array).has(habitat):
			return habitat
	return str(choices[0]) if not choices.is_empty() else ""


func _id_in(item: Variant) -> String:
	if item is Dictionary and item.get("id") is String:
		return item["id"]
	return ""


func _matches(item: Variant, id: String, species: String) -> bool:
	if _id_in(item) != id:
		return false
	var saved: Variant = item.get("species", species)
	return saved is String and saved == species


func _load_row(row: Dictionary, item: Dictionary) -> void:
	for age: String in PopulationModel.AGES:
		row[age] = PopulationModel.amount(item.get(age), float(row[age]))
	row["seen"] = roundi(PopulationModel.amount(item.get("seen"), roundf(PopulationModel.total(row))))
	PopulationModel.settle(row)
	var extra: Dictionary = {}
	for key: Variant in item:
		if not OWN_KEYS.has(key):
			extra[key] = item[key].duplicate(true) if item[key] is Dictionary or item[key] is Array else item[key]
	_row_extra[row["id"]] = extra


func _tell(before: Dictionary) -> void:
	var now: Dictionary = counts()
	for id: String in now:
		if now[id] != before.get(id, 0):
			changed.emit(id, now[id])
