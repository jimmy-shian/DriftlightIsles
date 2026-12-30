extends SceneTree

var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _time(what: String, work: Callable) -> Variant:
	var from: int = Time.get_ticks_usec()
	var made: Variant = work.call()
	print("MS ", what, " ", (Time.get_ticks_usec() - from) / 1000.0)
	return made


func _run() -> void:
	var ball: LabVolume = LabVolume.blank(Vector3i(17, 17, 17), Vector3(-8, -8, -8))
	ball.fill(Vector3.ZERO, 5.0, LabVolume.STONE)
	var skin: Dictionary = ball.mesh_chunk(Vector3i.ZERO)
	var faces: PackedVector3Array = skin["faces"]
	var normals: PackedVector3Array = skin["normals"]
	var outward: bool = true
	var round_enough: bool = true
	var clockwise: bool = true
	for i: int in range(0, faces.size(), 3):
		var center: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		outward = outward and normals[i].dot(center) > 0.0
		round_enough = round_enough and absf(faces[i].length() - 5.0) < 0.25
		clockwise = clockwise and (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).dot(center) > 0.0
	_check(faces.size() > 300 and outward and clockwise, "surface faces outward")
	_check(round_enough, "surface follows the sphere")
	var edges: Dictionary = {}
	for i: int in range(0, faces.size(), 3):
		for j: int in 3:
			var a: Vector3 = faces[i + j]
			var b: Vector3 = faces[i + (j + 1) % 3]
			var key: Array = [a, b] if a < b else [b, a]
			edges[key] = int(edges.get(key, 0)) + 1
	var closed: bool = true
	for key: Array in edges:
		closed = closed and edges[key] % 2 == 0
	_check(closed, "surface is watertight")
	var land: LabVolume = _time("generate r24", func() -> LabVolume: return LabVolume.island(7, 24.0, 12.0))
	print("SIZE ", land.size, " samples ", land.data.size(), " solid ", land.solid_count())
	_check(land.components().size() == 1, "generated island is one piece")
	var before: int = land.mass()
	var dug: Dictionary = _time("carve r2.5", func() -> Dictionary: return land.carve(Vector3(3, 1, 3), 2.5))
	var took: int = 0
	for kind: int in dug["gained"]:
		took += dug["gained"][kind]
	_check(took > 0 and before - took == land.mass(), "digging moves exact units")
	var packed: Dictionary = _time("fill r2.5", func() -> Dictionary: return land.fill(Vector3(3, 1, 3), 2.5, LabVolume.SOIL, took))
	_check(packed["spent"] <= took and land.mass() == before - took + packed["spent"], "filling spends exact units")
	_time("local split check", func() -> bool: return land.may_split(dug["low"], dug["high"]))
	_time("components", func() -> int: return land.components().size())
	var whole: LabVolume = land.copy()
	for step: int in range(-30, 31, 2):
		for drop: int in range(-16, 7, 2):
			land.carve(Vector3(6, drop, step), 2.0)
	var after: int = land.mass()
	var parts: Array[PackedInt32Array] = land.components()
	parts.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return LabVolume.run_cells(a) > LabVolume.run_cells(b))
	print("PARTS ", parts.map(LabVolume.run_cells))
	_check(parts.size() >= 2, "a full cut makes two pieces")
	var part: Dictionary = _time("take part", func() -> Dictionary: return land.take_part(parts[1]))
	_check((part["volume"] as LabVolume).mass() + land.mass() == after, "splitting keeps every unit")
	_check((part["volume"] as LabVolume).components().size() == 1, "the piece is whole")
	var slowest: float = 0.0
	var count: Vector3i = whole.chunk_count()
	var total: float = 0.0
	for y: int in count.y:
		for z: int in count.z:
			for x: int in count.x:
				var from: int = Time.get_ticks_usec()
				whole.mesh_chunk(Vector3i(x, y, z))
				var took_ms: float = (Time.get_ticks_usec() - from) / 1000.0
				slowest = maxf(slowest, took_ms)
				total += took_ms
	print("MESH chunks ", count, " slowest ms ", slowest, " total ", total)
	var state: Dictionary = whole.export_state()
	print("SAVE bytes ", JSON.stringify(state).length(), " raw ", whole.data.size() * 2)
	var again: LabVolume = LabVolume.from_state(JSON.parse_string(JSON.stringify(state)))
	_check(again.data == whole.data and again.kinds == whole.kinds and again.origin == whole.origin, "terrain survives saving")
	whole.pad(Vector3i(2, 0, 3), Vector3i(1, 4, 0))
	_check(whole.mass() == again.mass() and is_equal_approx(whole.density(Vector3(3, 0, 3)), again.density(Vector3(3, 0, 3))), "growing the grid keeps the shape in place")
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)
