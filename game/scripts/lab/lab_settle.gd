class_name LabSettle
extends RefCounted

signal slumped(island_id: String, columns: int)
signal stranded(key: String)

const THIN: int = 2
const SLAB: int = 9
const MOST: int = 160
const SINK_SPEED: float = 0.8
const DROP: float = 3.0
const FOOT: float = 0.4

var falls: Dictionary = {}
var adrift: Dictionary = {}

var _world: LabWorld


func _init(world: LabWorld) -> void:
	_world = world


func slump(land: LabIsland, before: LabVolume, low: Vector3i, high: Vector3i, gained: Dictionary) -> Dictionary:
	var shape: LabVolume = land.volume
	var roofs: Array[Vector4i] = []
	for z: int in range(low.z, high.z + 1):
		for x: int in range(low.x, high.x + 1):
			var roof: Vector4i = _roof(shape, before, x, z, low.y, high.y)
			if roof.w > 0:
				roofs.append(roof)
	var wide: bool = roofs.size() >= SLAB
	var moved: int = 0
	var box: Array[Vector3i] = [low, high]
	for roof: Vector4i in roofs:
		if moved >= MOST:
			break
		if roof.w > 1 and not wide:
			continue
		_drop(shape, roof, box, gained)
		moved += 1
	if moved > 0:
		slumped.emit(land.id, moved)
	return {"low": box[0], "high": box[1], "columns": moved}


func _roof(shape: LabVolume, before: LabVolume, x: int, z: int, low: int, high: int) -> Vector4i:
	var layer: int = shape.size.x * shape.size.z
	var index: int = x + shape.size.x * (z + shape.size.z * high)
	var y: int = high
	while y >= low and not (before.data[index] >= LabVolume.SOLID and shape.data[index] < LabVolume.SOLID):
		index -= layer
		y -= 1
	if y < low:
		return Vector4i.ZERO
	var start: int = y + 1
	index += layer
	while start < shape.size.y - 1 and start <= y + 2 and shape.data[index] < LabVolume.SOLID:
		start += 1
		index += layer
	var run: int = 0
	while start + run < shape.size.y - 1 and shape.data[index] >= LabVolume.SOLID:
		run += 1
		index += layer
		if run > THIN:
			return Vector4i.ZERO
	return Vector4i(x, start, z, run)


func _drop(shape: LabVolume, roof: Vector4i, box: Array[Vector3i], gained: Dictionary) -> void:
	var loose: Array[Vector2i] = []
	for y: int in range(maxi(roof.y - 1, 1), roof.y + roof.w + 1):
		var index: int = shape.index_of(Vector3i(roof.x, y, roof.z))
		if shape.data[index] > 0:
			loose.append(Vector2i(shape.data[index], shape.kinds[index]))
			shape.data[index] = 0
	var foot: int = roof.y - 1
	while foot > 0 and not shape.solid(Vector3i(roof.x, foot, roof.z)):
		foot -= 1
	box[0] = box[0].min(Vector3i(roof.x, maxi(foot, 1), roof.z))
	box[1] = box[1].max(Vector3i(roof.x, roof.y + roof.w, roof.z))
	for clod: Vector2i in loose:
		var left: int = clod.x
		var y: int = foot + 1
		while foot > 0 and left > 0 and y <= roof.y + roof.w:
			var index: int = shape.index_of(Vector3i(roof.x, y, roof.z))
			var room: int = mini(LabVolume.FULL - shape.data[index], left)
			if room > 0:
				if shape.data[index] < LabVolume.SOLID:
					shape.kinds[index] = clod.y
				shape.data[index] += room
				left -= room
			y += 1
		if left > 0:
			gained[clod.y] = int(gained.get(clod.y, 0)) + left


func groups(land: LabIsland) -> Dictionary:
	var found: Dictionary = {}
	for prop_id: String in land.props:
		var key: String = land.props[prop_id].get("group", prop_id)
		if not found.has(key):
			found[key] = []
		(found[key] as Array).append(prop_id)
	return found


func settle(land: LabIsland, op: Dictionary = {}) -> void:
	var sets: Dictionary = groups(land)
	for key: String in sets:
		var ids: Array = sets[key]
		if _held(land, ids):
			falls.erase(key)
			adrift.erase(key)
			continue
		if falls.has(key) or adrift.has(key):
			var last: Dictionary = falls.get(key, {})
			if last.is_empty() or is_finite(last["ground"]) == is_finite(_ground_under(land, ids)):
				continue
		if not op.is_empty():
			if not op.has("lowered"):
				op["lowered"] = {}
			for prop_id: String in ids:
				op["lowered"][prop_id] = land.props[prop_id]["at"]
		var ground: float = _ground_under(land, ids)
		falls[key] = {"island": land.id, "ids": ids.duplicate(), "ground": ground, "left": _base(land, ids) - ground if is_finite(ground) else DROP}


func _base(land: LabIsland, ids: Array) -> float:
	var low: float = INF
	for prop_id: String in ids:
		low = minf(low, (land.props[prop_id]["at"] as Vector3).y)
	return low


func _feet(land: LabIsland, ids: Array) -> Array[Vector3]:
	var low: float = _base(land, ids)
	var feet: Array[Vector3] = []
	for prop_id: String in ids:
		var thing: Dictionary = land.props[prop_id]
		var at: Vector3 = thing["at"]
		if at.y > low + 0.3:
			continue
		var span: Vector3 = thing.get("size", Vector3.ONE)
		var facing := Basis(Vector3.UP, float(thing.get("yaw", 0.0)))
		for corner: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			feet.append(at + facing * Vector3(corner.x * span.x * FOOT, 0.0, corner.y * span.z * FOOT))
	return feet


func _held(land: LabIsland, ids: Array) -> bool:
	for prop_id: String in ids:
		if land.props[prop_id].get("kind", "") == "flight_stone":
			return true
	for foot: Vector3 in _feet(land, ids):
		for drop: float in [0.3, 0.0, -0.3, -0.6]:
			if land.volume.density(foot + Vector3.UP * drop) >= LabVolume.SOLID:
				return true
	return false


func _ground_under(land: LabIsland, ids: Array) -> float:
	var best: float = -INF
	for foot: Vector3 in _feet(land, ids):
		var at: Vector3 = foot
		while at.y > land.volume.origin.y and at.y > best:
			if land.volume.density(at) >= LabVolume.SOLID:
				best = at.y
				break
			at.y -= 0.2
	return best if is_finite(best) else NAN


func step(delta: float) -> void:
	for key: String in falls.keys():
		var fall: Dictionary = falls[key]
		var land: LabIsland = _world.island(fall["island"])
		if land == null or not (fall["ids"] as Array).all(func(prop_id: String) -> bool: return land.props.has(prop_id)):
			falls.erase(key)
			continue
		var by: float = minf(SINK_SPEED * delta, fall["left"])
		fall["left"] = float(fall["left"]) - by
		for prop_id: String in fall["ids"]:
			land.move_prop(prop_id, Vector3.DOWN * by)
		if fall["left"] > 0.0:
			continue
		falls.erase(key)
		if not is_finite(fall["ground"]):
			adrift[key] = land.id
			stranded.emit(key)


func reclaim(key: String) -> int:
	var land: LabIsland = _world.island(str(adrift.get(key, "")))
	adrift.erase(key)
	if land == null:
		return 0
	var ids: Array = groups(land).get(key, [])
	for prop_id: String in ids:
		_world.take_prop(prop_id)
	return ids.size()


func lift_back(op: Dictionary) -> void:
	for prop_id: String in op.get("lowered", {}):
		var land: LabIsland = _world.island(_world.where_is(prop_id))
		if land == null:
			continue
		land.move_prop(prop_id, (op["lowered"][prop_id] as Vector3) - (land.props[prop_id]["at"] as Vector3))
		var key: String = land.props[prop_id].get("group", prop_id)
		falls.erase(key)
		adrift.erase(key)


func settle_all() -> void:
	falls.clear()
	adrift.clear()
	for id: String in _world.islands:
		settle(_world.island(id))
