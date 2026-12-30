class_name StreamWater
extends PondWater

const DEEPEST: float = 2.6
const HALF_CELL: float = 0.25
const SPEED: float = 0.7
const CENTERING: float = 0.12
const CALM_BANK: Vector2 = Vector2(2.0, 3.6)
const CALM_SOURCE: float = 6.0
const CALM_MOUTH: Vector2 = Vector2(6.0, 18.0)
const SPRING_BAND: float = 0.05
const SETTLED_FRAMES: int = 3
const RAYS_PER_FRAME: int = 220
const BRINK: float = 0.85
const PATH: Array[Vector2] = [
	Vector2(-6, -8), Vector2(-13, 0), Vector2(-15, 10), Vector2(-13, 21), Vector2(-15, 32),
	Vector2(-21, 42), Vector2(-29, 52), Vector2(-33, 63), Vector2(-31, 76), Vector2(-32.5, 92),
]

var record_id: String = ""
var record_title: String = ""
var flowing: bool = false

var _wet: Dictionary[Vector2i, bool] = {}
var _born: int = 0
var _paint: ShaderMaterial
var _sheet: MeshInstance3D


static func fill(world: Node3D, paint: ShaderMaterial = null) -> void:
	for piece: MeshInstance3D in world.get_node("water").find_children("*", "MeshInstance3D", true, false):
		var title: String = str(piece.name)
		if title.begins_with("stream"):
			_pour(world, piece, true, paint)
		elif title.begins_with("spring"):
			_pour(world, piece, false)
		elif title.begins_with("isle_spring"):
			_pour(world, piece, false, paint, "IsleSpring")


static func _pour(world: Node3D, piece: MeshInstance3D, stream: bool, paint: ShaderMaterial = null, label: String = "") -> void:
	var levels: Dictionary[float, StreamWater] = {}
	var top: float = (piece.transform * piece.mesh.get_aabb()).end.y
	var faces: PackedVector3Array = piece.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = piece.transform * faces[i]
		var b: Vector3 = piece.transform * faces[i + 1]
		var c: Vector3 = piece.transform * faces[i + 2]
		var level: float = top if stream else snappedf((a.y + b.y + c.y) / 3.0, SPRING_BAND)
		if not levels.has(level):
			var body := StreamWater.new()
			body.built = false
			body.flowing = stream
			body.record_id = "water:stream" if stream else "water:spring"
			body.record_title = "主島溪流" if stream else "主島泉水"
			body.name = "HomeStream" if stream else "HomeSpring%d" % levels.size()
			if label != "":
				body.record_id = ""
				body.record_title = ""
				body.name = "%s%d" % [label, levels.size()]
			body.position.y = level
			levels[level] = body
		levels[level].add_triangle(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))
	for body: StreamWater in levels.values():
		world.add_child(body)
		if (stream or label != "") and paint != null:
			body.wear(piece, paint)


func _ready() -> void:
	super()
	_born = Engine.get_physics_frames()


func wear(sheet: MeshInstance3D, paint: ShaderMaterial) -> void:
	_sheet = sheet
	_paint = paint
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if _sheet == null or Engine.get_physics_frames() - _born <= SETTLED_FRAMES:
		return
	var sheet: MeshInstance3D = _sheet
	_sheet = null
	set_physics_process(false)
	var made: ArrayMesh = await _measured()
	if made != null and is_inside_tree() and is_instance_valid(sheet):
		var view := MeshInstance3D.new()
		view.name = "StreamSheet"
		view.mesh = made
		view.material_override = _paint
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		sheet.visible = false


func _measured() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known: Dictionary[Vector2i, int] = {}
	var wet: int = 0
	for key: Vector2i in _cells:
		var corners: Array[int] = []
		for step: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var at: Vector2i = key + step
			if not known.has(at):
				var spot: Vector2 = (Vector2(at) - Vector2(0.5, 0.5)) * CELL
				var deep: float = _bed(spot.x, spot.y, true)
				if not flowing and deep > BRINK:
					deep = 0.0
				wet += 1 if deep > 0.1 else 0
				known[at] = known.size()
				if known.size() % RAYS_PER_FRAME == 0:
					await get_tree().physics_frame
					if not is_inside_tree():
						return null
				tool.set_normal(Vector3.UP)
				tool.set_color(Color(0.18, 0.46, 0.5))
				tool.set_uv(Vector2(deep, 0.0))
				tool.add_vertex(Vector3(spot.x, 0.0, spot.y))
			corners.append(known[at])
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.add_index(corners[index])
	return tool.commit() if wet > 20 else null


func spots() -> Array:
	return _cells.keys().map(func(key: Vector2i) -> Vector2: return Vector2(key) * CELL)


func covers(point: Vector3) -> bool:
	return point.y > surface_y() - DEEPEST - 0.5 and point.y < surface_y() + 1.5 and over_water(point)


func over_water(point: Vector3) -> bool:
	var key := Vector2i(roundi(point.x / CELL), roundi(point.z / CELL))
	if not _cells.has(key):
		return false
	if _wet.has(key):
		return _wet[key]
	var found: bool = false
	for offset: Vector2 in [Vector2.ZERO, Vector2(HALF_CELL, HALF_CELL), Vector2(-HALF_CELL, HALF_CELL), Vector2(HALF_CELL, -HALF_CELL), Vector2(-HALF_CELL, -HALF_CELL)]:
		var bed: float = _bed(key.x * CELL + offset.x, key.y * CELL + offset.y, true)
		if bed > 0.0 and bed < (BRINK if record_id == "" else DEEPEST):
			found = true
			break
	if found or Engine.get_physics_frames() > _born + SETTLED_FRAMES:
		_wet[key] = found
	return found


func depth_at(point: Vector3) -> float:
	return _bed(point.x, point.z)


func flow_at(point: Vector3) -> Vector3:
	if not flowing:
		return Vector3.ZERO
	var flat := Vector2(point.x, point.z)
	var nearest: Vector2 = PATH[0]
	var way := Vector2.ZERO
	var best: float = INF
	for i: int in PATH.size() - 1:
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(flat, PATH[i], PATH[i + 1])
		var gap: float = flat.distance_squared_to(spot)
		if gap < best:
			best = gap
			nearest = spot
			way = PATH[i].direction_to(PATH[i + 1])
	var strength: float = 1.0 - smoothstep(CALM_BANK.x, CALM_BANK.y, sqrt(best))
	strength *= smoothstep(0.0, CALM_SOURCE, nearest.distance_to(PATH[0]) - 2.0)
	strength *= smoothstep(CALM_MOUTH.x, CALM_MOUTH.y, nearest.distance_to(PATH[-1]))
	var push: Vector2 = (way + (nearest - flat) * CENTERING).limit_length(1.0) * SPEED * strength
	return Vector3(push.x, 0.0, push.y)


func _bed(x: float, z: float, natural: bool = false) -> float:
	var from := Vector3(x, surface_y() + 0.05, z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * PROBE_DEPTH, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if natural:
		var skip: Array[RID] = []
		while not hit.is_empty() and ((hit["collider"] as Node).has_meta("piece") or hit["collider"] is CharacterBody3D):
			skip.append(hit["rid"])
			query.exclude = skip
			hit = get_world_3d().direct_space_state.intersect_ray(query)
	return 0.0 if hit.is_empty() else maxf(surface_y() - (hit["position"] as Vector3).y, 0.0)
