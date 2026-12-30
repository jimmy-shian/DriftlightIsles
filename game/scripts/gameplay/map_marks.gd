class_name MapMarks
extends Node

const IslandWorld := preload("res://scripts/world/island_world.gd")
signal changed

const GROUP: StringName = &"save_block"
const LIMIT: int = 60
const NAME_LIMIT: int = 12
const LAYERS: Dictionary[String, String] = {"ground": "地表", "under": "地下", "water": "水域", "sky": "高空"}
const HIGH: float = 45.0
const ISLE_MARGIN: float = 1.15
const TUNNEL_REACH: float = 4.0
const CORE_REACH: float = 12.0

var log: DiscoveryLog
var game: Node

var _rows: Array[Dictionary] = []
var _foreign: Array = []
var _extra: Dictionary = {}
var _next: int = 1


func _ready() -> void:
	add_to_group(GROUP)


func save_key() -> String:
	return "map_marks"


func export_state() -> Variant:
	var rows: Array = []
	for row: Dictionary in _rows:
		var copy: Dictionary = row.duplicate(true)
		var at: Vector3 = position_of(row["id"])
		copy["x"] = at.x
		copy["y"] = at.y
		copy["z"] = at.z
		rows.append(copy)
	rows.append_array(_foreign.duplicate(true))
	var state: Dictionary = _extra.duplicate(true)
	state["next"] = _next
	state["rows"] = rows
	return state


func import_state(data: Variant) -> void:
	_rows.clear()
	_foreign.clear()
	_extra.clear()
	_next = 1
	if data is Dictionary:
		_extra = (data as Dictionary).duplicate(true)
		_extra.erase("next")
		_extra.erase("rows")
		var next: Variant = (data as Dictionary).get("next", 1)
		if _is_number(next):
			_next = clampi(int(next), 1, 1 << 40)
		var rows: Variant = (data as Dictionary).get("rows", [])
		if rows is Array:
			_read(rows)
		else:
			_extra["unread_rows"] = rows
	elif data != null:
		_extra["unread"] = data
	changed.emit()


func _read(rows: Array) -> void:
	var seen: Dictionary = {}
	for row: Variant in rows:
		if not _usable(row) or seen.has(row["id"]):
			_foreign.append(row)
			continue
		seen[row["id"]] = true
		_rows.append((row as Dictionary).duplicate(true))
	for row: Variant in rows:
		if row is Dictionary:
			_next = maxi(_next, str((row as Dictionary).get("id", "")).trim_prefix("mark_").left(15).to_int() + 1)


func _usable(row: Variant) -> bool:
	if not row is Dictionary:
		return false
	var entry: Dictionary = row
	if not entry.get("id") is String or entry["id"] == "" or not entry.get("name") is String:
		return false
	for key: String in ["x", "y", "z"]:
		if not _is_number(entry.get(key)):
			return false
	return true


func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and absf(float(value)) < 1.0e15


func ids() -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in _rows:
		found.append(row["id"])
	return found


func count() -> int:
	return _rows.size()


func is_full() -> bool:
	return _rows.size() >= LIMIT


func has(id: String) -> bool:
	return not _row(id).is_empty()


func _row(id: String) -> Dictionary:
	for row: Dictionary in _rows:
		if row["id"] == id:
			return row
	return {}


func name_of(id: String) -> String:
	return str(_row(id).get("name", ""))


func layer(id: String) -> String:
	return str(_row(id).get("layer", "ground"))


func isle_of(id: String) -> String:
	return str(_row(id).get("isle", ""))


func is_favorite(id: String) -> bool:
	var value: Variant = _row(id).get("favorite", false)
	return value is bool and value


func position_of(id: String) -> Vector3:
	var row: Dictionary = _row(id)
	if row.is_empty():
		return Vector3.INF
	var at := Vector3(float(row["x"]), float(row["y"]), float(row["z"]))
	if row.get("land") is String and _is_number(row.get("lx")) and _is_number(row.get("ly")) and _is_number(row.get("lz")):
		var land: LabIsland = land_of(row["land"])
		return land.to_scene(Vector3(float(row["lx"]), float(row["ly"]), float(row["lz"]))) if land != null else at
	if log == null or not (_is_number(row.get("lx")) and _is_number(row.get("ly")) and _is_number(row.get("lz"))):
		return at
	var place: Dictionary = log.place(isle_of(id))
	if place.is_empty():
		return at
	return (place["center"] as Vector3) + Vector3(float(row["lx"]), float(row["ly"]), float(row["lz"]))


func land_of(id: String) -> LabIsland:
	if _shape() == null:
		return null
	var lands: LabWorld = _shape().land_world
	var key: String = id
	for i: int in 32:
		if lands.island(key) != null or not lands.dormant.has(key):
			break
		key = str((lands.dormant[key] as Dictionary).get("merged_into", ""))
	return lands.island(key)


func follow_split(parent: String, child: String) -> void:
	var lands: LabWorld = _shape().land_world if _shape() != null else null
	if lands == null or lands.island(parent) == null or lands.island(child) == null:
		return
	for row: Dictionary in _rows:
		if not row.get("land") is String or land_of(row["land"]) != lands.island(parent) or not (_is_number(row.get("lx")) and _is_number(row.get("ly")) and _is_number(row.get("lz"))):
			continue
		var local := Vector3(float(row["lx"]), float(row["ly"]) + 0.2, float(row["lz"]))
		if lands.carries(lands.island(child), local) and not lands.carries(lands.island(parent), local):
			row["land"] = child
	changed.emit()


func _shape() -> ShapeIsle:
	var found: ShapeIsle = (game as Gameplay).shape if game is Gameplay else null
	return found if found != null and found.land_world != null else null


func add(title: String, at: Vector3) -> String:
	if is_full() or not at.is_finite():
		return ""
	var id: String = "mark_%d" % _next
	var given: String = clean(title)
	var row: Dictionary = {
		"id": id,
		"name": given if given != "" else "標記 %d" % _next,
		"x": at.x, "y": at.y, "z": at.z,
		"layer": layer_of("", at),
		"favorite": false,
	}
	_next += 1
	var place: Dictionary = isle_at(at)
	var land: LabIsland = _shape().land_at(at + Vector3.UP * 0.2) if _shape() != null else null
	if land != null:
		var on_land: Vector3 = land.to_island(at)
		row["land"] = land.id
		row["lx"] = on_land.x
		row["ly"] = on_land.y
		row["lz"] = on_land.z
	elif not place.is_empty():
		var local: Vector3 = at - (place["center"] as Vector3)
		row["isle"] = place["id"]
		row["lx"] = local.x
		row["ly"] = local.y
		row["lz"] = local.z
	_rows.append(row)
	_touched()
	return id


func rename(id: String, title: String) -> bool:
	var row: Dictionary = _row(id)
	var given: String = clean(title)
	if row.is_empty() or given == "":
		return false
	if row["name"] != given:
		row["name"] = given
		_touched()
	return true


func set_favorite(id: String, on: bool) -> bool:
	var row: Dictionary = _row(id)
	if row.is_empty():
		return false
	if is_favorite(id) != on:
		row["favorite"] = on
		_touched()
	return true


func remove(id: String) -> bool:
	for i: int in _rows.size():
		if _rows[i]["id"] == id:
			_rows.remove_at(i)
			_touched()
			return true
	return false


static func clean(title: String) -> String:
	return CompanionRoster.clean_name(title)


func isle_at(at: Vector3) -> Dictionary:
	var found: Dictionary = {}
	var best: float = INF
	if log == null:
		return found
	for place: Dictionary in log.places:
		var center: Vector3 = place["center"]
		var away: float = Vector2(at.x - center.x, at.z - center.z).length() / (float(place["radius"]) * ISLE_MARGIN)
		if away <= 1.0 and away < best:
			best = away
			found = place
	return found


func layer_of(category: String, at: Vector3) -> String:
	if category == "洞穴" or (category != "水域" and _inside(at)):
		return "under"
	if category == "水域" or (is_inside_tree() and WaterBody.find(get_tree(), at) != null):
		return "water"
	var place: Dictionary = isle_at(at)
	if place.is_empty() or at.y - (place["landing"] as Vector3).y > HIGH:
		return "sky"
	return "ground"


func _inside(at: Vector3) -> bool:
	if log == null or log.world == null:
		return false
	var world: IslandWorld = log.world
	var path: Array = world.isles.row("caveland").get("tunnel", [])
	if path.size() == 2:
		var center: Vector3 = world.isles.center("caveland")
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, center + OuterIsles.vector(path[0]) * 0.9, center + OuterIsles.vector(path[1]) * 0.9)
		if at.distance_to(near) < TUNNEL_REACH:
			return true
	var core: Vector3 = world.core_room.spot("core")
	return absf(at.y - core.y) < 2.5 and Vector2(at.x - core.x, at.z - core.z).length() < CORE_REACH


func _touched() -> void:
	changed.emit()
	if game != null:
		game.call_deferred("save")
