class_name LabSpace
extends RefCounted

const LIMIT: float = 512.0
const STEP: float = 256.0

var center: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])


static func far(x: float, y: float, z: float) -> PackedFloat64Array:
	return PackedFloat64Array([x, y, z])


static func moved(place: PackedFloat64Array, by: Vector3) -> PackedFloat64Array:
	return PackedFloat64Array([place[0] + by.x, place[1] + by.y, place[2] + by.z])


static func between(from: PackedFloat64Array, to: PackedFloat64Array) -> Vector3:
	return Vector3(to[0] - from[0], to[1] - from[1], to[2] - from[2])


static func distance(from: PackedFloat64Array, to: PackedFloat64Array) -> float:
	var x: float = to[0] - from[0]
	var y: float = to[1] - from[1]
	var z: float = to[2] - from[2]
	return sqrt(x * x + y * y + z * z)


func to_scene(place: PackedFloat64Array) -> Vector3:
	return between(center, place)


func to_place(point: Vector3) -> PackedFloat64Array:
	return moved(center, point)


func recenter(around: Vector3) -> Vector3:
	if around.length() < LIMIT:
		return Vector3.ZERO
	var by: Vector3 = (around / STEP).round() * STEP
	center = moved(center, by)
	return by
