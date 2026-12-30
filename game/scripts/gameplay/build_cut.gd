class_name BuildCut
extends RefCounted

const SHARES: int = 8
const LIMIT: int = 6
const SLACK: float = 0.0001

static var _meshes: Dictionary[String, ArrayMesh] = {}


static func form(id: String, extra: Dictionary) -> String:
	var cuts: Variant = extra.get("cut", [])
	if not cuts is Array or cuts.size() > LIMIT:
		return ""
	if cuts.is_empty():
		return id
	if planes(cuts).size() != cuts.size():
		return ""
	return id + "|" + JSON.stringify(cuts, "", true, true)


static func base(form_key: String) -> String:
	return form_key.get_slice("|", 0)


static func planes(value: Variant) -> Array[Plane]:
	var list: Array[Plane] = []
	if not value is Array or value.size() > LIMIT:
		return list
	for row: Variant in value:
		if not row is Array or row.size() != 4:
			return [] as Array[Plane]
		for part: Variant in row:
			if not (part is int or part is float) or not is_finite(float(part)):
				return [] as Array[Plane]
		var normal := Vector3(row[0], row[1], row[2])
		if absf(normal.length() - 1.0) > 0.001:
			return [] as Array[Plane]
		list.append(Plane(normal, float(row[3])))
	return list


static func shares(id: String, value: Variant) -> int:
	if not value is Array:
		return 0
	if value.is_empty():
		return SHARES
	var list: Array[Plane] = planes(value)
	if list.is_empty():
		return 0
	var part: float = volume(id, list) / volume(id, []) * SHARES
	return roundi(part) if absf(part - roundf(part)) < 0.02 else 0


static func valid(id: String, extra: Dictionary, mats: Variant) -> bool:
	if not extra.has("cut"):
		return true
	if not BuildCatalog.is_raw(id):
		return false
	var left: int = shares(id, extra["cut"])
	if left < 1 or left >= SHARES or not mats is Array or mats.size() != left:
		return false
	for mat: Variant in mats:
		if not mat is Dictionary or mat.get("kind") != ItemCatalog.SCRAP + str(BuildCatalog.PIECES[id]["raw"]):
			return false
	return true


static func solve(id: String, value: Array, normal: Vector3, removed: int) -> Array:
	var have: int = shares(id, value)
	if removed < 1 or removed >= have or value.size() >= LIMIT:
		return []
	var list: Array[Plane] = planes(value)
	var full: float = volume(id, [])
	list.append(Plane(normal, 0.0))
	var low: float = -2.0
	var high: float = 2.0
	for i: int in 48:
		var middle: float = (low + high) * 0.5
		list[-1] = Plane(normal, middle)
		if volume(id, list) / full * SHARES > have - removed:
			high = middle
		else:
			low = middle
	var made: Array = value.duplicate(true)
	made.append([normal.x, normal.y, normal.z, high])
	return made if shares(id, made) == have - removed else []


static func volume(id: String, cuts: Array[Plane]) -> float:
	var span: Vector3 = _span(id)
	var faces: Array[PackedVector3Array] = _box(span)
	for plane: Plane in cuts:
		var next: Array[PackedVector3Array] = []
		var rim := PackedVector3Array()
		for face: PackedVector3Array in faces:
			var kept: PackedVector3Array = Geometry3D.clip_polygon(face, plane)
			if kept.size() < 3:
				continue
			next.append(kept)
			for at: Vector3 in kept:
				if absf(plane.distance_to(at)) < SLACK:
					rim.append(at)
		var cap: PackedVector3Array = _ordered(rim, plane.normal)
		if cap.size() >= 3:
			next.append(cap)
		faces = next
	var total: float = 0.0
	var heart := Vector3.ZERO
	var points: int = 0
	for face: PackedVector3Array in faces:
		for at: Vector3 in face:
			heart += at
			points += 1
	heart /= maxi(points, 1)
	for face: PackedVector3Array in faces:
		for i: int in range(1, face.size() - 1):
			total += absf((face[0] - heart).dot((face[i] - heart).cross(face[i + 1] - heart))) / 6.0
	return total


static func mesh(form_key: String) -> ArrayMesh:
	if not _meshes.has(form_key):
		var id: String = base(form_key)
		var cuts: Variant = JSON.parse_string(form_key.substr(id.length() + 1))
		_meshes[form_key] = carve(BuildRaw.mesh(BuildCatalog.PIECES[id]["raw"]), planes(cuts))
	return _meshes[form_key]


static func carve(source: ArrayMesh, cuts: Array[Plane]) -> ArrayMesh:
	var arrays: Array = source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var corners: Array[Array] = []
	for i: int in order:
		corners.append([points[i], normals[i], tints[i]])
	for plane: Plane in cuts:
		corners = _slice(corners, plane)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Array in corners:
		tool.set_normal((corner[1] as Vector3).normalized())
		tool.set_color(corner[2])
		tool.add_vertex(corner[0])
	tool.index()
	var made: ArrayMesh = tool.commit()
	if made.get_surface_count() > 0:
		made.surface_set_material(0, source.surface_get_material(0))
	return made


static func _slice(corners: Array[Array], plane: Plane) -> Array[Array]:
	var kept: Array[Array] = []
	var rim := PackedVector3Array()
	var tint := Color(0, 0, 0, 0)
	for i: int in range(0, corners.size(), 3):
		var face: Array[Array] = []
		for j: int in 3:
			var a: Array = corners[i + j]
			var b: Array = corners[i + (j + 1) % 3]
			var from: float = plane.distance_to(a[0])
			var to: float = plane.distance_to(b[0])
			if from <= 0.0:
				face.append(a)
			if (from < 0.0 and to > 0.0) or (from > 0.0 and to < 0.0):
				var part: float = from / (from - to)
				var edge: Array = [(a[0] as Vector3).lerp(b[0], part), (a[1] as Vector3).lerp(b[1], part), (a[2] as Color).lerp(b[2], part)]
				face.append(edge)
				rim.append(edge[0])
				tint += edge[2]
		for j: int in range(1, face.size() - 1):
			kept.append_array([face[0], face[j], face[j + 1]])
	var cap: PackedVector3Array = _ordered(rim, plane.normal)
	if cap.size() < 3:
		return kept
	tint = (tint / rim.size()).darkened(0.06)
	tint.a = 1.0
	var middle := Vector3.ZERO
	for at: Vector3 in cap:
		middle += at / cap.size()
	for i: int in cap.size():
		var a: Vector3 = cap[i]
		var b: Vector3 = cap[(i + 1) % cap.size()]
		if (b - middle).cross(a - middle).dot(plane.normal) < 0.0:
			var held: Vector3 = a
			a = b
			b = held
		for at: Vector3 in [middle, a, b]:
			kept.append([at, plane.normal, tint])
	return kept


static func _ordered(rim: PackedVector3Array, normal: Vector3) -> PackedVector3Array:
	var found: Array[Vector3] = []
	for at: Vector3 in rim:
		if not found.any(func(other: Vector3) -> bool: return other.distance_squared_to(at) < 0.0000001):
			found.append(at)
	if found.size() < 3:
		return PackedVector3Array()
	var middle := Vector3.ZERO
	for at: Vector3 in found:
		middle += at / found.size()
	var side: Vector3 = normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var other: Vector3 = normal.cross(side)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2((a - middle).dot(other), (a - middle).dot(side)) < atan2((b - middle).dot(other), (b - middle).dot(side)))
	return PackedVector3Array(found)


static func _span(id: String) -> Vector3:
	match BuildCatalog.snap_kind(id):
		"log":
			return BuildRaw.LOG
		"gem":
			return BuildRaw.ORE
	return BuildRaw.BLOCK


static func _box(span: Vector3) -> Array[PackedVector3Array]:
	var low := Vector3(-span.x * 0.5, 0.0, -span.z * 0.5)
	var high := Vector3(span.x * 0.5, span.y, span.z * 0.5)
	var faces: Array[PackedVector3Array] = []
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for edge: Vector3 in [low, high]:
			var face := PackedVector3Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var at := Vector3.ZERO
				at[axis] = edge[axis]
				at[u] = high[u] if corner.x == 1 else low[u]
				at[v] = high[v] if corner.y == 1 else low[v]
				face.append(at)
			faces.append(face)
	return faces
