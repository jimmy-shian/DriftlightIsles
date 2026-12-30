class_name BuildRaw
extends RefCounted

const KINDS: Array[String] = ["soil", "sand", "stone", "wood", "quartz", "amethyst", "copper_ore", "iron_ore", "jade", "ore_chip", "flight_stone"]
const HEIGHT: float = 0.5
const BLOCK: Vector3 = Vector3(0.99, HEIGHT, 0.99)
const LOG: Vector3 = Vector3(1.98, HEIGHT, 0.5)
const ORE: Vector3 = Vector3(0.49, HEIGHT, 0.49)
const LOG_SIDES: int = 16

static var _cache: Dictionary = {}
static var _material: Material

var _tool := SurfaceTool.new()
var _noise := FastNoiseLite.new()
var _random := RandomNumberGenerator.new()


static func mesh(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		_cache[kind] = BuildRaw.new()._make(kind)
	return _cache[kind]


func _make(kind: String) -> ArrayMesh:
	if _material == null:
		_material = SoftMaterials.new(false, 1.2).surface
	_random.seed = hash(kind)
	_noise.seed = _random.randi_range(1, 9999)
	_noise.frequency = 2.2
	_noise.fractal_octaves = 2
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"soil", "sand":
			_mound(kind)
		"wood":
			_log()
		"stone", "flight_stone":
			_facets(kind, BLOCK, 0.055, 0.12)
		"quartz", "amethyst", "copper_ore", "iron_ore", "jade", "ore_chip":
			_facets(kind, ORE, 0.05, 0.10)
		_:
			push_error("BuildRaw: %s" % kind)
	_tool.index()
	var arrays := _tool.commit_to_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var sums: Dictionary[Vector3, Color] = {}
	var axes: Dictionary[Vector3, Vector3] = {}
	for i: int in points.size():
		var key := points[i].snapped(Vector3.ONE * 0.0001)
		sums[key] = (sums.get(key, Color(0.0, 0.0, 0.0, 0.0)) as Color) + colors[i]
		axes[key] = (axes.get(key, Vector3.ZERO) as Vector3) + normals[i]
	for i: int in points.size():
		var key := points[i].snapped(Vector3.ONE * 0.0001)
		colors[i] = colors[i].lerp(sums[key] / maxf(sums[key].a, 1.0), 0.72)
		normals[i] = normals[i].lerp(axes[key].normalized(), 0.34).normalized()
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	var made := ArrayMesh.new()
	if not points.is_empty():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if made.get_surface_count() > 0:
		made.surface_set_material(0, _material)
	return made


func _mound(kind: String) -> void:
	var levels: Array[Vector2] = [Vector2(0.0, 0.05), Vector2(0.05, 0.008), Vector2(0.25, 0.0), Vector2(0.42, 0.004), Vector2(0.478, 0.022), Vector2(HEIGHT, 0.065), Vector2(HEIGHT, 0.26)]
	var rings: Array[PackedVector3Array] = []
	for i: int in levels.size():
		var ring: PackedVector3Array = _outline(BLOCK.x * 0.5 - levels[i].y, maxf(0.13 - levels[i].y * 0.6, 0.05))
		for j: int in ring.size():
			var at: Vector3 = ring[j]
			var dent: float = 1.0 - 0.016 * (0.5 + 0.5 * _noise.get_noise_3d(at.x * 2.0, levels[i].x * 2.0, at.z * 2.0))
			ring[j] = Vector3(at.x * dent, levels[i].x, at.z * dent)
			if i > 0 and i < 5:
				ring[j].y += _random.randf_range(-0.012, 0.012)
		rings.append(ring)
	_fit(rings, BLOCK)
	_loft(rings, func(at: Vector3) -> Color: return _earth(kind, at), true, true)


func _outline(half: float, radius: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var inner: float = half - radius
	for side: int in 4:
		var turn := Basis(Vector3.UP, -side * PI * 0.5)
		for step: int in 3:
			var angle: float = (step - 1) * PI * 0.25 + PI * 0.25
			ring.append(turn * Vector3(inner + cos(angle) * radius, 0.0, inner + sin(angle) * radius))
		for step: int in 2:
			ring.append(turn * Vector3(lerpf(inner, -inner, (step + 1) / 3.0), 0.0, half))
	return ring


func _fit(rings: Array[PackedVector3Array], span: Vector3) -> void:
	var box := AABB(rings[0][0], Vector3.ZERO)
	for ring: PackedVector3Array in rings:
		for at: Vector3 in ring:
			box = box.expand(at)
	var origin := Vector3(-span.x * 0.5, 0.0, -span.z * 0.5)
	for i: int in rings.size():
		var ring: PackedVector3Array = rings[i]
		for j: int in ring.size():
			ring[j] = origin + (ring[j] - box.position) / box.size * span
		rings[i] = ring


func _loft(rings: Array[PackedVector3Array], paint: Callable, first: bool, last: bool) -> void:
	var points := PackedVector3Array()
	for i: int in rings.size() - 1:
		var low: PackedVector3Array = rings[i]
		var high: PackedVector3Array = rings[i + 1]
		for j: int in low.size():
			var k: int = (j + 1) % low.size()
			if (i + j) % 2 == 0:
				points.append_array([low[j], low[k], high[k], low[j], high[k], high[j]])
			else:
				points.append_array([low[j], low[k], high[j], low[k], high[k], high[j]])
	for cap: int in 2:
		if (cap == 0 and not first) or (cap == 1 and not last):
			continue
		var ring: PackedVector3Array = rings[0] if cap == 0 else rings[-1]
		var middle: Vector3 = _middle(ring)
		for j: int in ring.size():
			points.append_array([ring[j], ring[(j + 1) % ring.size()], middle])
	_smooth(points, paint)


func _smooth(points: PackedVector3Array, paint: Callable) -> void:
	var sums: Dictionary = {}
	for i: int in range(0, points.size(), 3):
		var normal: Vector3 = _cross(points[i], points[i + 1], points[i + 2])
		if normal.dot((points[i] + points[i + 1] + points[i + 2]) / 3.0 - Vector3(0.0, HEIGHT * 0.5, 0.0)) < 0.0:
			var held: Vector3 = points[i + 1]
			points[i + 1] = points[i + 2]
			points[i + 2] = held
			normal = -normal
		for j: int in 3:
			var key: Vector3 = points[i + j].snapped(Vector3.ONE * 0.0002)
			sums[key] = (sums.get(key, Vector3.ZERO) as Vector3) + normal
	for at: Vector3 in points:
		_vertex(at, (sums[at.snapped(Vector3.ONE * 0.0002)] as Vector3).normalized(), paint.call(at))


func _log() -> void:
	var stations: Array[Vector2] = [Vector2(-0.99, 0.90), Vector2(-0.95, 1.0), Vector2(-0.52, 1.0), Vector2(-0.08, 1.0), Vector2(0.42, 1.0), Vector2(0.95, 1.0), Vector2(0.99, 0.90)]
	var rings: Array[PackedVector3Array] = []
	for station: Vector2 in stations:
		var ring := PackedVector3Array()
		for j: int in LOG_SIDES:
			var angle: float = (j + 0.5) * TAU / LOG_SIDES
			var side: float = cos(angle)
			var rise: float = sin(angle)
			var bark: float = 0.0
			if absf(rise) < 0.9 and absf(side) < 0.95:
				bark = _random.randf_range(0.0, 0.012)
			var reach: float = 0.262 * station.y - bark
			ring.append(Vector3(station.x, clampf(rise * reach, -0.25, 0.25) + 0.25, clampf(side * reach, -0.25, 0.25)))
		rings.append(ring)
	_fit(rings, LOG)
	var streaks: Array[Color] = [Color("7a5238"), Color("93694a"), Color("865c40"), Color("a07653"), Color("74503a"), Color("8d6244")]
	_loft(rings, func(at: Vector3) -> Color:
		var turn: int = floori((atan2(at.y - 0.25, at.z) + PI) / TAU * LOG_SIDES)
		var tint: Color = streaks[absi(turn * 7 + floori(at.x * 2.0)) % streaks.size()]
		return tint.lerp(Color("986e4d"), 0.35).lerp(Color("8d9560"), clampf(_noise.get_noise_3dv(at) * 1.6, 0.0, 0.45) * smoothstep(0.3, 0.5, at.y))
	, false, false)
	for end: int in [0, rings.size() - 1]:
		_rounds(rings[end])


func _rounds(edge: PackedVector3Array) -> void:
	var middle: Vector3 = _middle(edge)
	var normal := Vector3(signf(middle.x), 0.0, 0.0)
	var sizes: Array[float] = [1.0, 0.88, 0.56, 0.32]
	var tints: Array[Color] = [Color("a67a52"), Color("ecd0a0"), Color("cfa370"), Color("ecd0a0")]
	for i: int in sizes.size():
		for j: int in edge.size():
			var k: int = (j + 1) % edge.size()
			var a: Vector3 = middle.lerp(edge[j], sizes[i])
			var b: Vector3 = middle.lerp(edge[k], sizes[i])
			if i == sizes.size() - 1:
				_flat([a, b, middle], [tints[i], tints[i], Color("b98a5c")], normal)
				continue
			var c: Vector3 = middle.lerp(edge[k], sizes[i + 1])
			var d: Vector3 = middle.lerp(edge[j], sizes[i + 1])
			_flat([a, b, c], [tints[i], tints[i], tints[i + 1]], normal)
			_flat([a, c, d], [tints[i], tints[i + 1], tints[i + 1]], normal)


func _facets(kind: String, span: Vector3, small: float, large: float) -> void:
	var half: Vector3 = span * 0.5
	var planes: Array[Plane] = []
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = way
			planes.append(Plane(normal, half[axis]))
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				var count: int = absi(x) + absi(y) + absi(z)
				if count < 2:
					continue
				var way := Vector3(x, y, z)
				var normal: Vector3 = (way + Vector3(_random.randf_range(-0.22, 0.22), _random.randf_range(-0.22, 0.22), _random.randf_range(-0.22, 0.22))).normalized()
				var corner: Vector3 = way * half
				var cut: float = _random.randf_range(small, large) * (0.62 if count == 2 else 1.15)
				planes.append(Plane(normal, normal.dot(corner) - cut))
	var points: PackedVector3Array = Geometry3D.compute_convex_mesh_points(planes)
	for plane: Plane in planes:
		var face: PackedVector3Array = _face(points, plane)
		if face.size() >= 3:
			_split(kind, face, plane.normal, _random.randf_range(-0.06, 0.08))


func _face(points: PackedVector3Array, plane: Plane) -> PackedVector3Array:
	var found: Array[Vector3] = []
	for at: Vector3 in points:
		if absf(plane.distance_to(at)) > 0.0002:
			continue
		var fresh: bool = true
		for other: Vector3 in found:
			fresh = fresh and other.distance_to(at) > 0.0005
		if fresh:
			found.append(at)
	if found.size() < 3:
		return PackedVector3Array()
	var middle: Vector3 = _middle(PackedVector3Array(found))
	var side: Vector3 = (found[0] - middle).normalized()
	var other_side: Vector3 = plane.normal.cross(side)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2((a - middle).dot(other_side), (a - middle).dot(side)) < atan2((b - middle).dot(other_side), (b - middle).dot(side)))
	return PackedVector3Array(found)


func _split(kind: String, face: PackedVector3Array, normal: Vector3, shade: float) -> void:
	var veins: Array[float] = []
	var lean := Vector3(0.42, 0.86, 0.30).normalized()
	match kind:
		"flight_stone":
			veins = [-0.27, -0.20, 0.02, 0.10, 0.30, 0.34]
		"jade":
			lean = Vector3(0.75, 0.5, -0.45).normalized()
			veins = [-0.02, 0.03]
		"copper_ore":
			lean = Vector3(-0.6, 0.7, 0.4).normalized()
			veins = [0.05, 0.12]
		"iron_ore":
			lean = Vector3(0.2, 0.95, -0.2).normalized()
			veins = [-0.09, -0.01]
		"ore_chip":
			lean = Vector3(0.7, 0.55, 0.45).normalized()
			veins = [-0.04, 0.03]
	var rest: PackedVector3Array = face
	for i: int in veins.size():
		var plane := Plane(lean, veins[i])
		_paint_face(kind, _below(rest, plane), normal, shade, i % 2 == 1)
		rest = _below(rest, -plane)
	_paint_face(kind, rest, normal, shade, false)


func _below(face: PackedVector3Array, plane: Plane) -> PackedVector3Array:
	var kept := PackedVector3Array()
	for i: int in face.size():
		var a: Vector3 = face[i]
		var b: Vector3 = face[(i + 1) % face.size()]
		var from: float = plane.distance_to(a)
		var to: float = plane.distance_to(b)
		if from <= 0.0:
			kept.append(a)
		if (from < 0.0 and to > 0.0) or (from > 0.0 and to < 0.0):
			kept.append(a.lerp(b, from / (from - to)))
	return kept


func _paint_face(kind: String, face: PackedVector3Array, normal: Vector3, shade: float, vein: bool) -> void:
	if face.size() < 3:
		return
	var middle: Vector3 = _middle(face)
	for i: int in face.size():
		var a: Vector3 = face[i]
		var b: Vector3 = face[(i + 1) % face.size()]
		if kind == "stone" and _cross(a, b, middle).length() > 0.03:
			var ab: Vector3 = (a + b) * 0.5
			var bc: Vector3 = (b + middle) * 0.5
			var ca: Vector3 = (middle + a) * 0.5
			for part: Array in [[a, ab, ca], [ab, b, bc], [ca, bc, middle], [ab, bc, ca]]:
				_mineral_face(kind, part, normal, shade, vein)
		else:
			_mineral_face(kind, [a, b, middle], normal, shade, vein)


func _mineral_face(kind: String, corners: Array, normal: Vector3, shade: float, vein: bool) -> void:
	var tints: Array[Color] = []
	for at: Vector3 in corners:
		tints.append(_mineral(kind, at + Vector3(0.0, HEIGHT * 0.5, 0.0), normal, shade, vein))
	_flat([corners[0] + Vector3(0.0, HEIGHT * 0.5, 0.0), corners[1] + Vector3(0.0, HEIGHT * 0.5, 0.0), corners[2] + Vector3(0.0, HEIGHT * 0.5, 0.0)], tints, normal)


func _flat(corners: Array[Vector3], tints: Array[Color], normal: Vector3) -> void:
	var facing: float = _cross(corners[0], corners[1], corners[2]).dot(normal)
	if absf(facing) < 0.0000001:
		return
	var order: Array[int] = [0, 1, 2]
	if facing < 0.0:
		order = [0, 2, 1]
	for i: int in order:
		_vertex(corners[i], normal, tints[i])


func _vertex(at: Vector3, normal: Vector3, tint: Color) -> void:
	_tool.set_color(tint.srgb_to_linear())
	_tool.set_normal(normal)
	_tool.add_vertex(at)


func _earth(kind: String, at: Vector3) -> Color:
	var wave: float = _noise.get_noise_3dv(at * 1.5)
	var top: float = smoothstep(0.30, 0.5, at.y)
	if kind == "sand":
		var grain: Color = Color("cdb088").lerp(Color("bf9c70"), clampf(0.35 - wave * 1.4, 0.0, 0.8))
		return grain.lerp(Color("e2c99c"), top * clampf(0.7 + wave, 0.3, 1.0))
	var clay: Color = Color("8f6a50").lerp(Color("74533f"), clampf(0.35 - wave * 1.5, 0.0, 0.9))
	var crest: Color = Color("a37e5e").lerp(Color("93965c"), smoothstep(0.0, 0.28, wave))
	return clay.lerp(crest, top)


func _mineral(kind: String, at: Vector3, normal: Vector3, shade: float, vein: bool) -> Color:
	var wave: float = _noise.get_noise_3dv(at * 1.6)
	var tint: Color
	match kind:
		"stone":
			tint = Color("a0958a").lerp(Color("877b72"), clampf(0.4 - wave * 1.3, 0.0, 1.0))
			tint = tint.lerp(Color("8f9a63"), smoothstep(0.02, 0.3, wave) * smoothstep(0.3, 0.5, at.y) * 0.8)
		"flight_stone":
			tint = Color("f4fff8") if vein else Color("a9d3d8").lerp(Color("c4e4e4"), at.y * 2.0)
		"jade":
			tint = Color("d9ecd2") if vein else ItemCatalog.MINERALS[kind]["tint"]
		"copper_ore":
			tint = Color("7fb3a0") if vein else ItemCatalog.MINERALS[kind]["tint"]
		"iron_ore":
			tint = Color("7c5650") if vein else ItemCatalog.MINERALS[kind]["tint"]
		"ore_chip":
			tint = Color("f3d98e") if vein else ItemCatalog.MINERALS[kind]["tint"]
		_:
			tint = ItemCatalog.MINERALS[kind]["tint"]
			tint = tint.darkened(0.12 * (1.0 - at.y * 2.0))
	var lift: float = shade * 0.4 + 0.032 * smoothstep(-0.15, 0.86, normal.y) + wave * 0.06
	return tint.lightened(lift) if lift > 0.0 else tint.darkened(-lift)


func _middle(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for at: Vector3 in points:
		sum += at
	return sum / points.size()


func _cross(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a)
