class_name DigShape
extends RefCounted

const DEPTHS: Array[float] = [0.0, 0.42, 0.82, 1.16, 1.45]
const RADII: Array[float] = [0.0, 1.0, 1.35, 1.65, 1.9]
const RIM: float = 0.6
const RIM_HIGH: float = 0.085
const BAND: float = 1.6
const TOP_LEVEL: int = 4

var _x: PackedFloat64Array = PackedFloat64Array()
var _y: PackedFloat64Array = PackedFloat64Array()
var _z: PackedFloat64Array = PackedFloat64Array()
var _r: PackedFloat64Array = PackedFloat64Array()
var _d: PackedFloat64Array = PackedFloat64Array()
var _s: PackedFloat64Array = PackedFloat64Array()


func _init(pits: Array[Dictionary] = []) -> void:
	for pit: Dictionary in pits:
		var at: Vector3 = pit["at"]
		var level: int = pit["level"]
		_x.append(at.x)
		_y.append(at.y)
		_z.append(at.z)
		_r.append(RADII[level])
		_d.append(DEPTHS[level])
		_s.append(float(int(pit["seed"]) % 628) * 0.01)


static func reach(level: int) -> float:
	return RADII[level] * 1.1 + RIM


func size() -> int:
	return _x.size()


func part(low: Vector3, high: Vector3) -> DigShape:
	var some: DigShape = new()
	for i: int in _x.size():
		if low.y > _y[i] + BAND or high.y < _y[i] - BAND or not touches(i, low.x, low.z, high.x, high.z):
			continue
		some._x.append(_x[i])
		some._y.append(_y[i])
		some._z.append(_z[i])
		some._r.append(_r[i])
		some._d.append(_d[i])
		some._s.append(_s[i])
	return some


func touches(i: int, low_x: float, low_z: float, high_x: float, high_z: float) -> bool:
	var dx: float = clampf(_x[i], low_x, high_x) - _x[i]
	var dz: float = clampf(_z[i], low_z, high_z) - _z[i]
	var far: float = _r[i] * 1.1 + RIM
	return dx * dx + dz * dz < far * far


func any_touch(low_x: float, low_z: float, high_x: float, high_z: float) -> bool:
	for i: int in _x.size():
		if touches(i, low_x, low_z, high_x, high_z):
			return true
	return false


func inside(point: Vector3, margin: float = 0.0) -> bool:
	for i: int in _x.size():
		if point.y < _y[i] - BAND or point.y > _y[i] + BAND:
			continue
		var dx: float = point.x - _x[i]
		var dz: float = point.z - _z[i]
		var far: float = _edge(i, dx, dz) + margin
		if dx * dx + dz * dz < far * far:
			return true
	return false


func _edge(i: int, dx: float, dz: float) -> float:
	return edge_radius(_r[i], atan2(dz, dx), _s[i])


static func edge_radius(radius: float, turn: float, phase: float) -> float:
	return radius * (1.0 + 0.055 * sin(turn * 3.0 + phase) + 0.035 * sin(turn * 5.0 + phase * 2.3))


static func rim_at(pit: Dictionary, turn: float) -> float:
	return edge_radius(RADII[int(pit["level"])], turn, float(int(pit["seed"]) % 628) * 0.01)


func drop(x: float, y: float, z: float) -> Vector3:
	var bowl: float = 0.0
	var rim: float = 0.0
	var soil: float = 0.0
	for i: int in _x.size():
		if absf(y - _y[i]) > BAND:
			continue
		var dx: float = x - _x[i]
		var dz: float = z - _z[i]
		var far: float = _r[i] * 1.1 + RIM
		var gap: float = dx * dx + dz * dz
		if gap >= far * far:
			continue
		gap = sqrt(gap)
		var edge: float = _edge(i, dx, dz)
		if gap < edge:
			soil = 1.0
			var t: float = clampf((gap / edge - 0.42) / 0.58, 0.0, 1.0)
			bowl = maxf(bowl, _d[i] * (1.0 - t * t * (3.0 - 2.0 * t)))
		elif gap < edge + RIM:
			var out: float = (gap - edge) / RIM
			var turn: float = atan2(dz, dx)
			var wave: float = sin(out * PI)
			rim = maxf(rim, RIM_HIGH * wave * wave * (0.6 + 0.4 * sin(turn * 4.0 + _s[i])))
			var spread: float = 0.62 + 0.2 * sin(turn * 4.0 + _s[i]) + 0.12 * sin(turn * 7.0 + _s[i] * 3.1)
			soil = maxf(soil, clampf(0.5 + (spread - out) * 1.8, 0.0, 1.0))
	return Vector3(bowl, rim * (1.0 - clampf(bowl * 10.0, 0.0, 1.0)), soil)


func fall(x: float, y: float, z: float) -> float:
	var both: Vector3 = drop(x, y, z)
	return both.x - both.y
