class_name WildlifeSky
extends Node3D

const SEEN: float = 620.0
const SMOOTH: float = 120.0
const MOTH_CLOSE: float = 25.0
const MOTH_GRID: int = 13
const MOTH_CELL: float = 1.2
const MOTH_LIFT: float = 0.3
const HIDDEN_SKIP: int = 8
const BESIDE: float = 40.0
const SLOW_FRAME: float = 0.025
const LEAVE: float = 0.14
const RAIN_SHARE: float = 0.34
const NIGHT_SHARE: float = 0.34
const FLOCKS: Array[Dictionary] = [
	{"kind": "bird", "at": Vector3(12, 52, -4), "ring": 66.0, "count": 7, "speed": 7.5, "size": 1.7},
	{"kind": "bird", "at": Vector3(-190, 58, -60), "ring": 150.0, "count": 9, "speed": 8.5, "size": 1.9},
	{"kind": "bird", "at": Vector3(30, 92, -420), "ring": 58.0, "count": 6, "speed": 7.0, "size": 1.7},
	{"kind": "crane_fly", "at": Vector3(290, 24, -250), "ring": 62.0, "count": 3, "speed": 6.0, "size": 1.0},
]

var time: float = 0.0
var flights: Array[Dictionary] = []
var moths: Array[Dictionary] = []

var _cast: WildlifeCast
var _frame: int = 0


func setup(cast: WildlifeCast) -> void:
	_cast = cast
	for row: Dictionary in FLOCKS:
		var ring: float = float(row["ring"]) + 60.0
		var box := AABB((row["at"] as Vector3) - Vector3(ring, 24.0, ring), Vector3(ring * 2.0, 84.0, ring * 2.0))
		var flight: Dictionary = row.duplicate()
		flight["crowd"] = _cast.crowd(self, _cast.dress(row["kind"]), row["count"], box, SEEN + ring, false)
		var gone := PackedFloat32Array()
		gone.resize(int(row["count"]))
		flight["gone"] = gone
		var last := PackedVector3Array()
		last.resize(gone.size())
		flight["last"] = last
		var stamps := PackedInt32Array()
		stamps.resize(gone.size())
		stamps.fill(-9)
		flight["seen"] = stamps
		flights.append(flight)


func add_swarm(at: Vector3, count: int, floors: PackedFloat32Array = PackedFloat32Array()) -> void:
	var box := AABB(at - Vector3(9.0, 3.0, 9.0), Vector3(18.0, 9.0, 18.0))
	var last := PackedVector3Array()
	last.resize(count)
	moths.append({"floors": floors, "last": last, "stamp": -9, "at": at, "count": count, "scare": 0.0, "crowd": _cast.crowd(self, _cast.dress("butterfly"), count, box, 60.0, false)})


func share(rain: bool, night: bool) -> float:
	return minf(RAIN_SHARE if rain else 1.0, NIGHT_SHARE if night else 1.0)


func aloft() -> int:
	var total: int = 0
	for row: Dictionary in flights:
		for gone: float in row["gone"]:
			total += 1 if gone < 0.5 else 0
	return total


func tick(delta: float, eye: Vector3, visitor: Vector3, rain: bool, night: bool) -> void:
	time += delta
	_frame += 1
	var keep: float = share(rain, night)
	for i: int in flights.size():
		var row: Dictionary = flights[i]
		_thin(row, keep, delta)
		var last: PackedVector3Array = row["last"]
		var skip: int = 1
		if last[0].distance_to(eye) > BESIDE + last.size() * 3.0:
			skip = 2 if eye.distance_to(row["at"]) < float(row["ring"]) + SMOOTH else 3
		if delta > SLOW_FRAME:
			skip = mini(skip, 2) if skip == 3 else 1
		if (_frame + i) % skip == 0:
			_fly(row)
	_flutter(delta, eye, visitor, rain)


func _thin(row: Dictionary, keep: float, delta: float) -> void:
	var gone: PackedFloat32Array = row["gone"]
	var stay: int = ceili(gone.size() * keep)
	for i: int in gone.size():
		gone[i] = move_toward(gone[i], 0.0 if i < stay else 1.0, delta * LEAVE * (0.8 + 0.13 * (i % 4)))
	row["gone"] = gone


func flight_point(row: Dictionary, index: int, moment: float) -> Vector3:
	return _bird_point(row["at"], row["ring"], row["speed"], row["size"], index, moment)


func _bird_point(middle: Vector3, ring: float, speed: float, size: float, index: int, moment: float) -> Vector3:
	var rank: int = (index + 1) / 2
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var angle: float = (moment * speed - rank * 2.6 * size) / ring
	var wide: float = ring * (1.0 + 0.16 * sin(angle * 2.0 + ring)) + side * rank * 1.9 * size + sin(moment * 0.5 + index * 1.9) * 0.9
	return middle + Vector3(cos(angle) * wide, sin(angle * 3.0) * 5.0 + sin(moment * 0.7 + index) * 0.8, sin(angle) * wide)


func _fly(row: Dictionary) -> void:
	var crowd: MultiMesh = row["crowd"]
	var gone: PackedFloat32Array = row["gone"]
	var last: PackedVector3Array = row["last"]
	var seen: PackedInt32Array = row["seen"]
	var ring: float = row["ring"]
	var speed: float = row["speed"]
	var scale_up: float = row["size"]
	var beat: float = _cast.trait_of(row["kind"], "beat") * TAU
	var middle: Vector3 = row["at"]
	for i: int in gone.size():
		if gone[i] >= 1.0:
			if seen[i] != -9:
				crowd.set_instance_transform(i, WildlifeCast.hidden(middle))
				seen[i] = -9
			continue
		if seen[i] != -9 and _frame - seen[i] < HIDDEN_SKIP and _cast.unseen(last[i], 20.0):
			continue
		var at: Vector3 = _bird_point(middle, ring, speed, scale_up, i, time)
		if gone[i] > 0.0:
			at += (((at - middle) * Vector3(1.0, 0.0, 1.0)).normalized() + Vector3.UP * 0.7) * gone[i] * gone[i] * 46.0
		var way: Vector3 = at - last[i]
		if _frame - seen[i] > 4 or way.length_squared() < 0.000001:
			way = _bird_point(middle, ring, speed, scale_up, i, time + 0.2) - _bird_point(middle, ring, speed, scale_up, i, time)
		last[i] = at
		seen[i] = _frame
		var tilted: Basis = Basis.looking_at(way, Vector3.UP) * Basis(Vector3.FORWARD, 0.22)
		var effort: float = 0.25 + 0.75 * smoothstep(-0.2, 0.5, sin(time * 0.55 + i * 0.35))
		var size: float = scale_up * (1.0 - smoothstep(0.6, 1.0, gone[i]))
		crowd.set_instance_transform(i, Transform3D(tilted.scaled(Vector3.ONE * maxf(size, 0.001)), at))
		crowd.set_instance_custom_data(i, Color(fposmod(time * beat + i * 1.3, TAU), effort, 0.0, 0.0))
	row["last"] = last
	row["seen"] = seen


func _flutter(delta: float, eye: Vector3, visitor: Vector3, rain: bool) -> void:
	for k: int in moths.size():
		var row: Dictionary = moths[k]
		var home: Vector3 = row["at"]
		var far: float = home.distance_to(eye)
		if far > 70.0:
			continue
		var crowd: MultiMesh = row["crowd"]
		crowd.visible_instance_count = 0 if rain else -1
		var scare: float = lerpf(float(row["scare"]), 1.0 if visitor.distance_to(home) < 3.0 else 0.0, 1.0 - exp(-1.8 * delta))
		row["scare"] = scare
		if rain or far > MOTH_CLOSE and (_frame + k) % 2 == 0 or _cast.unseen(home, 16.0):
			continue
		var last: PackedVector3Array = row["last"]
		var fresh: bool = _frame - int(row["stamp"]) > 2
		row["stamp"] = _frame
		for i: int in last.size():
			var at: Vector3 = _over_ground(row, moth_point(home, i, time, scare))
			var way: Vector3 = _over_ground(row, moth_point(home, i, time + 0.12, scare)) - at if fresh else at - last[i]
			last[i] = at
			way.y *= 0.3
			var turned := Basis.IDENTITY
			if way.length_squared() > 0.0000001:
				turned = Basis.looking_at(way, Vector3.UP)
			turned = turned * Basis(Vector3.RIGHT, 0.35)
			crowd.set_instance_transform(i, Transform3D(turned.scaled(Vector3.ONE * (1.5 + 0.15 * (i % 3))), at))
			crowd.set_instance_custom_data(i, Color(fposmod(time * 20.0 + i * 1.7 + sin(time * 1.3 + i) * 2.0, TAU), 1.0, 0.0, 0.0))
		row["last"] = last


func _over_ground(row: Dictionary, at: Vector3) -> Vector3:
	var floors: PackedFloat32Array = row["floors"]
	if floors.size() != MOTH_GRID * MOTH_GRID:
		return at
	var local: Vector3 = (at - (row["at"] as Vector3)) / MOTH_CELL + Vector3.ONE * (MOTH_GRID / 2)
	var x: int = clampi(floori(local.x), 0, MOTH_GRID - 2)
	var z: int = clampi(floori(local.z), 0, MOTH_GRID - 2)
	var high: float = maxf(maxf(floors[z * MOTH_GRID + x], floors[z * MOTH_GRID + x + 1]), maxf(floors[(z + 1) * MOTH_GRID + x], floors[(z + 1) * MOTH_GRID + x + 1]))
	var gap: float = at.y - high - MOTH_LIFT
	at.y = high + MOTH_LIFT + (gap if gap > 0.4 else 0.4 * exp((gap - 0.4) / 0.4))
	return at


func moth_point(home: Vector3, i: int, moment: float, scare: float) -> Vector3:
	var t: float = moment * 0.42 + i * 7.3
	var wide: float = 2.6 + scare * 2.2 + (i % 3) * 0.7
	return home + Vector3(sin(t) * wide + sin(t * 2.7) * 0.7, 0.95 + 0.4 * sin(t * 1.9) + 0.13 * sin(moment * 5.0 + i) + scare * 1.4 + (i % 4) * 0.16, cos(t * 0.83) * wide + cos(t * 2.3) * 0.7)
