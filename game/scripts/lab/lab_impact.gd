class_name LabImpact
extends RefCounted

signal bumped(a: String, b: String, speed: float)

const LEAST_SPEED: float = 0.8
const MOST_RADIUS: float = 2.2
const HEAL_AFTER: float = 40.0
const HEAL_EVERY: float = 0.5
const SMALL: float = 1.4
const SHIELD: float = 2.0
const COOL: float = 1.2

var wounds: Array[Dictionary] = []
var last_ms: float = 0.0

var _world: LabWorld
var _rest: Dictionary = {}
var _clock: float = 0.0


func _init(world: LabWorld) -> void:
	_world = world


func step(delta: float) -> void:
	var from: int = Time.get_ticks_usec()
	for key: String in _rest.keys():
		_rest[key] -= delta
		if _rest[key] <= 0.0:
			_rest.erase(key)
	var groups: Array[Dictionary] = _world.links.groups
	for i: int in groups.size():
		for j: int in range(i + 1, groups.size()):
			if (groups[i]["drift"] as Vector3) == Vector3.ZERO and (groups[j]["drift"] as Vector3) == Vector3.ZERO and groups[i]["spin"] == 0.0 and groups[j]["spin"] == 0.0:
				continue
			for a: LabIsland in groups[i]["members"]:
				for b: LabIsland in groups[j]["members"]:
					_meet(groups[i], groups[j], a, b)
	_clock += delta
	for wound: Dictionary in wounds:
		wound["age"] = float(wound["age"]) + delta
	if _clock > HEAL_EVERY:
		_clock = 0.0
		for wound: Dictionary in wounds.duplicate():
			if wound["radius"] <= SMALL and wound["age"] > HEAL_AFTER and not _in_use(wound):
				_restore(wound)
				break
	last_ms = (Time.get_ticks_usec() - from) / 1000.0


func _meet(one: Dictionary, two: Dictionary, a: LabIsland, b: LabIsland) -> void:
	var from: Vector3 = a.to_scene(a.middle)
	var to: Vector3 = b.to_scene(b.middle)
	if from.distance_to(to) > a.reach + b.reach + 1.0:
		return
	var small: LabIsland = a if a.reach < b.reach else b
	var big: LabIsland = b if small == a else a
	var spot: Vector3 = _contact(small, big)
	if not spot.is_finite():
		return
	var normal: Vector3 = to - from
	normal.y *= 0.5
	normal = normal.normalized()
	var closing: float = (_world.links.speed_at(one, spot) - _world.links.speed_at(two, spot)).dot(normal)
	var fixed: bool = _world.is_pinned(two)
	var share: float = 0.0 if _world.is_pinned(one) else (1.0 if fixed else float(two["mass"]) / (float(one["mass"]) + float(two["mass"])))
	var rest: float = 0.0 if fixed else 1.0 - share
	if closing > 0.0:
		one["drift"] = (one["drift"] as Vector3) - normal * closing * share * 1.2
		two["drift"] = (two["drift"] as Vector3) + normal * closing * rest * 1.2
		one["spin"] = float(one["spin"]) * 0.8
		two["spin"] = float(two["spin"]) * 0.8
	for land: LabIsland in one["members"]:
		land.place = LabSpace.moved(land.place, -normal * 0.08 * share)
	for land: LabIsland in two["members"]:
		land.place = LabSpace.moved(land.place, normal * 0.08 * rest)
	var key: String = a.id + "|" + b.id
	if closing < LEAST_SPEED or _rest.has(key):
		return
	_rest[key] = COOL
	var radius: float = clampf(0.9 + closing * 0.25, 1.0, MOST_RADIUS)
	_hurt(a, spot, radius)
	_hurt(b, spot, radius)
	var tied: bool = (one["members"] as Array).any(func(land: LabIsland) -> bool: return _world.helm._tied_to(land.id, two))
	if not tied and _world.helm.is_sailing() and (_has(one, _world.helm.home) or _has(two, _world.helm.home)):
		_world.helm.cancel()
	bumped.emit(a.id, b.id, closing)


func _has(group: Dictionary, id: String) -> bool:
	return (group["members"] as Array).any(func(land: LabIsland) -> bool: return land.id == id)


func _contact(small: LabIsland, big: LabIsland) -> Vector3:
	return overlap(small.volume, small.transform, big.volume, big.transform)


static func overlap(volume: LabVolume, at_small: Transform3D, other: LabVolume, at_big: Transform3D) -> Vector3:
	var across: Transform3D = at_big.affine_inverse() * at_small
	var back: Transform3D = across.affine_inverse()
	var basis: Basis = across.basis
	var shift: Vector3 = across.origin
	var low := Vector3.ONE * INF
	var high := -Vector3.ONE * INF
	for corner: int in 8:
		var edge: Vector3 = other.origin + Vector3(other.size) * Vector3(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1)
		var here: Vector3 = back * edge - volume.origin
		low = low.min(here)
		high = high.max(here)
	var a: Vector3i = Vector3i(low.floor()).max(Vector3i.ZERO)
	var b: Vector3i = Vector3i(high.ceil()).min(volume.size - Vector3i.ONE)
	var sum := Vector3.ZERO
	var hits: int = 0
	for y: int in range(a.y, b.y + 1, 2):
		for z: int in range(a.z, b.z + 1, 2):
			var index: int = a.x + volume.size.x * (z + volume.size.z * y)
			for x: int in range(a.x, b.x + 1, 2):
				if volume.data[index] >= LabVolume.SOLID:
					var local: Vector3 = volume.origin + Vector3(x, y, z)
					if other.solid(other.to_cell(basis * local + shift)):
						sum += local
						hits += 1
				index += 2
	return at_small * (sum / hits) if hits > 0 else Vector3.INF


func _hurt(land: LabIsland, spot: Vector3, radius: float) -> void:
	var local: Vector3 = land.to_island(spot)
	if land.props_near(local, radius + SHIELD) or _world.is_occupied(spot, radius + SHIELD):
		return
	if land.core_at.is_finite() and land.core_at.distance_to(local) < radius + 4.0:
		return
	var frozen: LabVolume = land.volume.copy()
	var cut: Dictionary = land.volume.carve(local, radius)
	if not cut["touched"]:
		return
	if land.volume.may_split(cut["low"], cut["high"]) and land.volume.components().size() > 1:
		land.volume.paste_box(frozen.copy_box(cut["low"], cut["high"]))
		return
	var before: Dictionary = frozen.copy_box(cut["low"], cut["high"])
	var after: Dictionary = land.volume.copy_box(cut["low"], cut["high"])
	wounds.append({"island": land.id, "radius": radius, "age": 0.0, "at": local, "before": before, "after": after})
	land.touch(cut["low"], cut["high"])


func _in_use(wound: Dictionary) -> bool:
	var land: LabIsland = _world.island(wound["island"])
	return land != null and _world.growth._busy(land, wound["at"], wound["radius"])


func repair(id: String) -> int:
	var done: int = 0
	for wound: Dictionary in wounds.duplicate():
		if wound["island"] == id:
			_restore(wound)
			done += 1
	return done


func _restore(wound: Dictionary) -> void:
	wounds.erase(wound)
	var land: LabIsland = _world.island(wound["island"])
	if land == null:
		return
	var patch: Dictionary = wound["before"]
	var after: Dictionary = wound["after"]
	var shift := Vector3i((Vector3(patch["origin"]) - land.volume.origin).round())
	var low: Vector3i = patch["low"] + shift
	var high: Vector3i = patch["high"] + shift
	var i: int = 0
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			for x: int in range(low.x, high.x + 1):
				var cell := Vector3i(x, y, z)
				if land.volume.inside(cell):
					var index: int = land.volume.index_of(cell)
					if land.volume.data[index] == after["data"][i] and patch["data"][i] > after["data"][i]:
						land.volume.data[index] = patch["data"][i]
						land.volume.kinds[index] = patch["kinds"][i]
				i += 1
	land.touch(low, high)


func export_state() -> Array:
	var packed: Array = []
	for wound: Dictionary in wounds:
		packed.append({"island": wound["island"], "radius": wound["radius"], "age": wound["age"], "patches": Marshalls.raw_to_base64(var_to_bytes([wound["at"], wound["before"], wound["after"]]).compress(FileAccess.COMPRESSION_ZSTD)), "bytes": var_to_bytes([wound["at"], wound["before"], wound["after"]]).size()})
	return packed


func import_state(packed: Array) -> void:
	wounds.clear()
	for saved: Dictionary in packed:
		var parts: Array = bytes_to_var(Marshalls.base64_to_raw(saved["patches"]).decompress(int(saved["bytes"]), FileAccess.COMPRESSION_ZSTD))
		wounds.append({"island": saved["island"], "radius": saved["radius"], "age": saved["age"], "at": parts[0], "before": parts[1], "after": parts[2]})
