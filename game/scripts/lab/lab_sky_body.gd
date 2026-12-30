class_name LabSkyBody
extends Node3D

signal first_reached

enum Stage { FAR, MIDDLE, NEAR }

const BODY_ID: String = "sky:first_light"
const POINT_ID: String = "sky:first_light:landing"
const SIDE: int = 12
const CELLS: int = 12
const BALL_CELLS: int = 24
const LOAD_REACH: float = 48.0
const FREE_REACH: float = 62.0
const RESCAN_STEP: float = 2.0
const APPLY_PER_TICK: int = 2
const MAX_JOBS: int = 4
const HOLD_SHARE: float = 0.8
const SINK_DEPTH: float = 1.6
const CRATERS: int = 16
const LANDING_FLAT: float = 5.0
const LANDING_BLEND: float = 16.0
const TOUCH_GAP: float = 0.45
const DENT_MOST: int = 64
const DENT_DEEP: float = 4.0
const DENT_STEP: float = 1.6
const GUARD: float = 8.0
const PIECE_MOST: int = 200
const PIECE_ROOM: float = 0.8
const KEPT: String = "這裡是降落點"
const FACES: Array[Basis] = [
	Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)),
	Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)),
	Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)),
	Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)),
	Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)),
	Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)),
]
const DAWN: Dictionary = {"light": Color("ffe0c8"), "energy": 0.52, "lit": Color("fff0df"), "shade": Color("eec3b2"), "glow": 0.62}
const DAY: Dictionary = {"light": Color("fff6e4"), "energy": 0.67, "lit": Color("fffaea"), "shade": Color("f3d9b0"), "glow": 0.7}
const DUSK: Dictionary = {"light": Color("ffcba6"), "energy": 0.5, "lit": Color("ffe6c9"), "shade": Color("e6ab98"), "glow": 0.62}
const NIGHT: Dictionary = {"light": Color("bcc6f5"), "energy": 0.28, "lit": Color("eef1fb"), "shade": Color("a9b3d8"), "glow": 0.42}
const MARKS: Array[Array] = [[0.125, DAWN], [0.3, DAY], [0.45, DAY], [0.625, DUSK], [0.8, NIGHT], [0.95, NIGHT], [1.125, DAWN]]
const SKIN_CODE: String = """shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D wash : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.8);
uniform vec3 viewer = vec3(0.0);
uniform float sink = 0.0;
uniform float closeness = 0.0;
varying vec3 spot;
varying vec3 facing_up;
varying float relief;
varying float pebble;
void vertex() {
	spot = VERTEX;
	facing_up = NORMAL;
	relief = COLOR.r;
	pebble = COLOR.b - COLOR.g;
	VERTEX -= normalize(VERTEX) * sink * (1.0 - smoothstep(20.0, 35.0, distance(VERTEX, viewer)));
}
float stain(vec3 at, vec3 weight) {
	vec3 p = at + vec3(0.173, 0.419, 0.731);
	return texture(wash, p.zy + p.x * vec2(0.29, -0.17)).r * weight.x + texture(wash, p.xz + p.y * vec2(-0.24, 0.33)).r * weight.y + texture(wash, p.xy + p.z * vec2(0.19, 0.37)).r * weight.z;
}
void fragment() {
	vec3 up = normalize(facing_up);
	vec3 weight = pow(abs(normalize(spot)), vec3(4.0));
	weight /= weight.x + weight.y + weight.z;
	float broad = stain(spot * 0.0031, weight);
	float fine = stain(spot * 0.043, weight);
	float slope = dot(up, normalize(vec3(0.45, 0.75, 0.48))) * 0.5 + 0.5;
	float tone = smoothstep(0.12, 0.95, slope) * mix(0.42, 0.3, closeness);
	tone -= length(up - normalize(spot)) * 1.3 * closeness;
	tone += (relief - 0.5) * 1.5 + (broad - 0.5) * 0.75 + (fine - 0.5) * 0.45 * closeness + mix(0.36, 0.42, closeness);
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	tone = clamp(tone - edge * 0.22 * (1.0 - closeness), 0.0, 1.0);
	vec3 ground = mix(shade, lit, tone);
	float fleck = smoothstep(0.61, 0.72, fine * 0.68 + broad * 0.32);
	ground = mix(ground, shade * vec3(0.92, 0.94, 0.99), fleck * 0.23);
	if (closeness > 0.0) {
		float dust = stain(spot * 0.137, weight);
		float ripple = abs(fract(relief * 10.0 + (fine - 0.5) * 1.9 + dust * 0.24) - 0.5);
		float seam = (1.0 - smoothstep(0.02, 0.12, ripple)) * smoothstep(0.40, 0.63, broad);
		float sand = smoothstep(0.48, 0.74, fine * 0.7 + dust * 0.3) * 0.19;
		ground = mix(ground, shade * vec3(0.77, 0.76, 0.82), (seam * 0.26 + sand) * closeness);
		ground = mix(ground, mix(shade * vec3(0.58, 0.59, 0.67), lit, relief), pebble);
	}
	ALBEDO = ground;
}
"""
const HALO_CODE: String = """shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.5;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float fall = clamp(1.0 - away, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = fall * fall * strength;
}
"""

var body_id: String = BODY_ID
var place: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
var reached: bool = false
var stage: Stage = Stage.FAR
var share: float = 1.0
var view_far: float = 1500.0
var light_color: Color = Color.WHITE
var light_energy: float = 0.0
var last_mesh_ms: float = 0.0
var last_apply_ms: float = 0.0
var ball: MeshInstance3D
var dents: Array[Dictionary] = []
var pieces: Dictionary = {}
var pieces_made: int = 0

var _space: LabSpace
var _radius: float = 120.0
var _broad: FastNoiseLite
var _fine: FastNoiseLite
var _craters: Array[Vector4] = []
var _ground: Node3D
var _halo: MeshInstance3D
var _skin: ShaderMaterial
var _near_skin: ShaderMaterial
var _halo_skin: ShaderMaterial
var _glow: float = 0.0
var _viewer: Vector3 = Vector3.ZERO
var _scanned: Vector3 = Vector3.INF
var _middles: PackedVector3Array = PackedVector3Array()
var _wanted: Array[int] = []
var _chunks: Dictionary = {}
var _jobs: Dictionary = {}
var _ready_parts: Array[Dictionary] = []
var _lock: Mutex = Mutex.new()
var _sink: float = 0.0
var _stale: Dictionary = {}
var _views: Dictionary = {}


func setup(space: LabSpace, body_place: PackedFloat64Array, radius: float, seed_value: int) -> void:
	_space = space
	place = body_place.duplicate()
	_radius = radius
	_broad = _noise(seed_value, 0.016, 3)
	_fine = _noise(seed_value + 1, 0.07, 2)
	_scatter_craters(seed_value)
	_middles.resize(FACES.size() * SIDE * SIDE)
	for key: int in _middles.size():
		_middles[key] = _toward(_corner(key, 0.5, 0.5)) * _radius
	_skin = _paint(SKIN_CODE)
	_near_skin = _paint(SKIN_CODE)
	_halo_skin = _paint(HALO_CODE)
	ball = MeshInstance3D.new()
	ball.name = "Ball"
	ball.mesh = _ball_mesh()
	ball.material_override = _skin
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * _radius * 5.2
	_halo = MeshInstance3D.new()
	_halo.name = "Halo"
	_halo.mesh = sheet
	_halo.material_override = _halo_skin
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(_halo)
	_ground = Node3D.new()
	_ground.name = "Ground"
	add_child(_ground)
	_ground.position = _space.to_scene(place)
	set_hour(0.3)


func follow(viewer: Vector3) -> void:
	_viewer = viewer
	_settle_ball()
	var middle: Vector3 = _space.to_scene(place)
	var local: Vector3 = viewer - middle
	if not _scanned.is_finite() or local.distance_to(_scanned) > RESCAN_STEP:
		_scan(local)
	_pump()
	var covered: bool = not _wanted.is_empty() and is_settled()
	_sink = move_toward(_sink, _sink_depth() if covered else (0.0 if _chunks.is_empty() else _sink), 0.1)
	if not _wanted.is_empty():
		stage = Stage.NEAR
	else:
		stage = Stage.FAR if share < 1.0 else Stage.MIDDLE
	var away: float = local.length()
	var closeness: float = 1.0 - smoothstep(_radius * 1.3, _radius * 6.0, away)
	for skin: ShaderMaterial in [_skin, _near_skin]:
		skin.set_shader_parameter("closeness", closeness)
	_skin.set_shader_parameter("viewer", local)
	_skin.set_shader_parameter("sink", _sink)
	_halo.visible = away > _radius * 1.6
	_halo_skin.set_shader_parameter("strength", _glow * smoothstep(_radius * 1.6, _radius * 4.0, away))


func shifted(by: Vector3) -> void:
	_viewer -= by
	_settle_ground()
	_settle_ball()
	reset_physics_interpolation()


func set_hour(day_share: float) -> void:
	var hour: float = fposmod(day_share, 1.0)
	if hour < float(MARKS[0][0]):
		hour += 1.0
	var index: int = 0
	while index < MARKS.size() - 2 and hour > float(MARKS[index + 1][0]):
		index += 1
	var weight: float = smoothstep(float(MARKS[index][0]), float(MARKS[index + 1][0]), hour)
	var from: Dictionary = MARKS[index][1]
	var to: Dictionary = MARKS[index + 1][1]
	light_color = (from["light"] as Color).lerp(to["light"], weight)
	light_energy = lerpf(from["energy"], to["energy"], weight)
	_glow = lerpf(from["glow"], to["glow"], weight)
	for skin: ShaderMaterial in [_skin, _near_skin]:
		skin.set_shader_parameter("lit", (from["lit"] as Color).lerp(to["lit"], weight))
		skin.set_shader_parameter("shade", (from["shade"] as Color).lerp(to["shade"], weight))
	_halo_skin.set_shader_parameter("tint", light_color)


func up_at(point: Vector3) -> Vector3:
	return (point - _space.to_scene(place)).normalized()


func surface_point(point: Vector3) -> Vector3:
	var up: Vector3 = up_at(point)
	return _space.to_scene(place) + up * (_radius + _relief(up).x)


func dig(point: Vector3, radius: float) -> Dictionary:
	var up: Vector3 = up_at(point)
	if _guarded(up, radius):
		return {"refuse": KEPT, "units": 0}
	for id: String in pieces:
		if _local_of(id).distance_to(up * _radius) < radius + 1.5:
			return {"refuse": "這裡有建物", "units": 0}
	return _press(up, radius, -DENT_STEP, 0x7fffffff)


func fill(point: Vector3, radius: float, budget: int) -> Dictionary:
	var up: Vector3 = up_at(point)
	if _guarded(up, radius):
		return {"refuse": KEPT, "units": 0}
	return _press(up, radius, DENT_STEP, budget)


func _guarded(up: Vector3, radius: float) -> bool:
	return up.distance_to(Vector3.UP) * _radius < GUARD + radius


static func dent_units(radius: float, rise: float) -> int:
	return roundi(PI * radius * radius * absf(rise) / 3.0 * LabWorld.UNIT)


func _press(up: Vector3, radius: float, rise: float, budget: int) -> Dictionary:
	var made: Array[Dictionary] = dents.duplicate(true)
	var at: int = -1
	for i: int in made.size():
		if (made[i]["up"] as Vector3).distance_to(up) * _radius < float(made[i]["radius"]) * 0.5:
			at = i
			break
	if at < 0:
		if made.size() >= DENT_MOST:
			return {"refuse": "先填回一些坑", "units": 0}
		made.append({"up": up, "radius": radius, "rise": 0.0})
		at = made.size() - 1
	var dent: Dictionary = made[at]
	var next: float = clampf(float(dent["rise"]) + rise, -DENT_DEEP, DENT_DEEP)
	var units: int = absi(_signed(dent["radius"], next) - _signed(dent["radius"], dent["rise"]))
	if units == 0:
		return {"refuse": "不能再深" if rise < 0.0 else "不能再高", "units": 0}
	if units > budget:
		return {"refuse": "材料不足", "units": 0}
	dent["rise"] = next
	if is_zero_approx(next):
		made.remove_at(at)
	dents = made
	_renew(dent["up"], dent["radius"])
	return {"refuse": "", "units": units}


static func _signed(radius: float, rise: float) -> int:
	return dent_units(radius, rise) * (1 if rise > 0.0 else -1)


func _renew(up: Vector3, radius: float) -> void:
	var chunk: float = _radius * PI * 0.5 / SIDE
	for key: int in _middles.size():
		if _middles[key].distance_to(up * _radius) < radius + chunk:
			_stale[key] = true


func _sink_depth() -> float:
	var deep: float = 0.0
	for dent: Dictionary in dents:
		deep = maxf(deep, -float(dent["rise"]))
	return SINK_DEPTH + deep


func _local_of(id: String) -> Vector3:
	return pieces[id]["local"]


func build(piece: String, point: Vector3, yaw: float) -> Dictionary:
	var up: Vector3 = up_at(point)
	if _guarded(up, 1.0):
		return {"refuse": KEPT, "id": ""}
	if pieces.size() >= PIECE_MOST or not BuildCatalog.available(piece):
		return {"refuse": "無法放置", "id": ""}
	var local: Vector3 = up * (_radius + _relief(up).x)
	for id: String in pieces:
		if _local_of(id).distance_to(local) < PIECE_ROOM:
			return {"refuse": "這裡有建物", "id": ""}
	pieces_made += 1
	var made: String = "sky:%d" % pieces_made
	pieces[made] = {"piece": piece, "local": local, "yaw": yaw}
	_show_piece(made)
	return {"refuse": "", "id": made}


func unbuild(id: String) -> String:
	if not pieces.has(id):
		return ""
	var piece: String = pieces[id]["piece"]
	pieces.erase(id)
	(_views[id] as Node).queue_free()
	_views.erase(id)
	return piece


func nearest_piece(point: Vector3, reach: float) -> String:
	var local: Vector3 = point - _space.to_scene(place)
	var best: float = reach
	var found: String = ""
	for id: String in pieces:
		var away: float = _local_of(id).distance_to(local)
		if away < best:
			best = away
			found = id
	return found


func _show_piece(id: String) -> void:
	var row: Dictionary = pieces[id]
	var up: Vector3 = (row["local"] as Vector3).normalized()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var box := AABB()
	var meshes: Array[ArrayMesh] = []
	if BuildCatalog.is_raw(row["piece"]):
		meshes.append(BuildRaw.mesh(BuildCatalog.PIECES[row["piece"]]["raw"]))
	else:
		meshes = LabIsland.materials().load_meshes(BuildCatalog.path(row["piece"]), false)
	for mesh: ArrayMesh in meshes:
		var look := MeshInstance3D.new()
		look.mesh = mesh
		body.add_child(look)
		box = mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.get_aabb())
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.05)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position = box.get_center()
	body.add_child(hull)
	body.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, row["yaw"]), row["local"])
	_ground.add_child(body)
	_views[id] = body


func ground_at(x: float, z: float) -> float:
	var middle: Vector3 = _space.to_scene(place)
	var side: float = Vector2(x - middle.x, z - middle.z).length_squared()
	var height: float = sqrt(maxf(_radius * _radius - side, 0.0))
	for i: int in 8:
		var toward: Vector3 = Vector3(x - middle.x, maxf(height, 0.01), z - middle.z).normalized()
		var reach: float = _radius + _relief(toward).x
		if reach * reach < side:
			return -INF
		height = sqrt(reach * reach - side)
	return middle.y + height


func landing_point() -> Vector3:
	return _space.to_scene(place) + Vector3.UP * (_radius + _relief(Vector3.UP).x)


func touched(point: Vector3) -> bool:
	var out: Vector3 = point - _space.to_scene(place)
	var away: float = out.length()
	if away > _radius + 10.0 or out.y < away * 0.6:
		return false
	var gap: float = away - _radius - _relief(out / away).x
	if gap > TOUCH_GAP or gap < -TOUCH_GAP:
		return false
	if not reached:
		reached = true
		first_reached.emit()
	return true


func fixed_point() -> Dictionary:
	if not reached:
		return {}
	var local: Vector3 = landing_point() - _space.to_scene(place)
	return {"id": POINT_ID, "body_id": body_id, "local": local, "place": LabSpace.moved(place, local), "scene": landing_point()}


func export_state() -> Dictionary:
	var hollows: Array = []
	for dent: Dictionary in dents:
		var up: Vector3 = dent["up"]
		hollows.append([up.x, up.y, up.z, dent["radius"], dent["rise"]])
	var built: Dictionary = {}
	for id: String in pieces:
		var local: Vector3 = _local_of(id)
		built[id] = [pieces[id]["piece"], local.x, local.y, local.z, pieces[id]["yaw"]]
	return {"body_id": body_id, "reached": reached, "place": Array(place), "dents": hollows, "pieces": built, "pieces_made": pieces_made}


func import_state(state: Dictionary) -> bool:
	if state.get("body_id") != body_id or not state.get("reached") is bool or not state.get("place") is Array:
		return false
	var row: Array = state["place"]
	if row.size() != 3:
		return false
	for part: Variant in row:
		if not (part is float or part is int) or not is_finite(float(part)):
			return false
	var hollows: Variant = state.get("dents", [])
	var built: Variant = state.get("pieces", {})
	if not hollows is Array or not built is Dictionary:
		return false
	for dent: Variant in (hollows as Array) + [row + [0, 0]]:
		if not dent is Array or (dent as Array).size() != 5 or not (dent as Array).all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(float(part))):
			return false
	for piece: Variant in (built as Dictionary).values():
		if not piece is Array or (piece as Array).size() != 5 or not piece[0] is String or not BuildCatalog.available(piece[0]):
			return false
	for id: String in pieces.keys():
		unbuild(id)
	for dent: Dictionary in dents:
		_renew(dent["up"], dent["radius"])
	var read: Array[Dictionary] = []
	for dent: Array in hollows:
		if read.size() < DENT_MOST:
			read.append({"up": Vector3(dent[0], dent[1], dent[2]).normalized(), "radius": clampf(dent[3], 0.5, 6.0), "rise": clampf(dent[4], -DENT_DEEP, DENT_DEEP)})
	dents = read
	for dent: Dictionary in dents:
		_renew(dent["up"], dent["radius"])
	for id: String in built:
		var piece: Array = built[id]
		pieces[id] = {"piece": piece[0], "local": Vector3(piece[1], piece[2], piece[3]), "yaw": float(piece[4])}
		_show_piece(id)
	pieces_made = maxi(int(state.get("pieces_made", 0)), pieces.size())
	reached = state["reached"]
	place = PackedFloat64Array(row)
	_settle_ground()
	_settle_ball()
	_scanned = Vector3.INF
	reset_physics_interpolation()
	return true


func chunk_total() -> int:
	return _chunks.size()


func is_settled() -> bool:
	if not _jobs.is_empty():
		return false
	for key: int in _wanted:
		if not _chunks.has(key) or _stale.has(key):
			return false
	return true


func _settle_ground() -> void:
	_ground.position = _space.to_scene(place)
	for key: int in _chunks:
		(_chunks[key] as Node3D).force_update_transform()


func _settle_ball() -> void:
	var offset: Vector3 = _space.to_scene(place) - _viewer
	share = minf(1.0, view_far * HOLD_SHARE / maxf(offset.length(), 0.001))
	ball.transform = Transform3D(Basis.from_scale(Vector3.ONE * share), _viewer + offset * share)


func _scan(local: Vector3) -> void:
	_scanned = local
	_wanted.clear()
	if local.length() > _radius + FREE_REACH + 10.0:
		for key: int in _chunks.keys():
			_release(key)
		return
	for key: int in _middles.size():
		var away: float = _middles[key].distance_to(local)
		if away < LOAD_REACH:
			_wanted.append(key)
		elif away > FREE_REACH and _chunks.has(key):
			_release(key)
	_wanted.sort_custom(func(a: int, b: int) -> bool: return _middles[a].distance_squared_to(local) < _middles[b].distance_squared_to(local))


func _release(key: int) -> void:
	(_chunks[key] as Node).queue_free()
	_chunks.erase(key)
	_stale.erase(key)


func _pump() -> void:
	var from: int = Time.get_ticks_usec()
	var applied: int = 0
	while applied < APPLY_PER_TICK:
		_lock.lock()
		var part: Dictionary = {} if _ready_parts.is_empty() else _ready_parts.pop_front()
		_lock.unlock()
		if part.is_empty():
			break
		var key: int = part["key"]
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
		last_mesh_ms = part["ms"]
		if _middles[key].distance_to(_scanned) <= FREE_REACH:
			_apply(part)
			applied += 1
	if applied > 0:
		last_apply_ms = (Time.get_ticks_usec() - from) / 1000.0
	for key: int in _wanted:
		if _jobs.size() >= MAX_JOBS:
			break
		if (not _chunks.has(key) or _stale.has(key)) and not _jobs.has(key):
			_stale.erase(key)
			_jobs[key] = WorkerThreadPool.add_task(_build.bind(key, dents.duplicate(true)))


func _build(key: int, marks: Array[Dictionary]) -> void:
	var from: int = Time.get_ticks_usec()
	@warning_ignore("integer_division")
	var part: Dictionary = {"key": key, "arrays": _patch(FACES[key / (SIDE * SIDE)], _corner(key, 0.0, 0.0), 2.0 / SIDE, CELLS, marks)}
	var points: PackedVector3Array = part["arrays"][Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for index: int in (part["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array):
		faces.append(points[index])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	part["shape"] = shape
	_scatter_stones(key, part["arrays"])
	part["ms"] = (Time.get_ticks_usec() - from) / 1000.0
	_lock.lock()
	_ready_parts.append(part)
	_lock.unlock()


func _scatter_stones(key: int, arrays: Array) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7349 + key
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangles := indices.size() / 3
	for group: int in 10:
		var start := dice.randi_range(0, triangles - 1) * 3
		var a := points[indices[start]]
		var b := points[indices[start + 1]]
		var c := points[indices[start + 2]]
		var up := (c - a).cross(b - a).normalized()
		var axis := (b - a).normalized().rotated(up, dice.randf_range(0.0, TAU))
		var cross_axis := up.cross(axis)
		var origin := (a + b + c) / 3.0
		var scale_at := dice.randf_range(0.12, 0.33)
		for stone: int in dice.randi_range(2, 4):
			var size := scale_at if stone == 0 else scale_at * dice.randf_range(0.24, 0.57)
			var foot := origin + axis * (stone * scale_at * 1.15) + cross_axis * dice.randf_range(-0.26, 0.26)
			var first := points.size()
			points.append(foot + up * size * dice.randf_range(0.37, 0.69) + axis * size * 0.19)
			normals.append(up)
			colors.append(Color(dice.randf_range(0.72, 0.96), 0, 1))
			for edge: int in 5:
				var angle := edge * TAU / 5.0 + 0.61 * stone
				var radial := axis * cos(angle) + cross_axis * sin(angle) * 0.72
				points.append(foot + size * (radial * dice.randf_range(0.92, 1.23) - up * 0.10))
				normals.append((up + radial).normalized())
				colors.append(Color(0.20 + 0.16 * radial.dot(Vector3(0.6, 0.5, 0.6)), 0, 1))
				indices.append_array(PackedInt32Array([first, first + 1 + (edge + 1) % 5, first + 1 + edge]))


func _apply(part: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part["arrays"])
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.material_override = _near_skin
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hull := CollisionShape3D.new()
	hull.shape = part["shape"]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(look)
	body.add_child(hull)
	_ground.add_child(body)
	if _chunks.has(part["key"]):
		(_chunks[part["key"]] as Node).queue_free()
	_chunks[part["key"]] = body


func _corner(key: int, across: float, along: float) -> Vector3:
	@warning_ignore("integer_division")
	var row: int = key / SIDE % SIDE
	@warning_ignore("integer_division")
	var face: int = key / (SIDE * SIDE)
	return Vector3((key % SIDE + across) * 2.0 / SIDE - 1.0, (row + along) * 2.0 / SIDE - 1.0, face)


func _toward(corner: Vector3) -> Vector3:
	return _bend(FACES[int(corner.z)], corner.x, corner.y)


static func _bend(face: Basis, across: float, along: float) -> Vector3:
	return (face.z + face.x * tan(across * PI * 0.25) + face.y * tan(along * PI * 0.25)).normalized()


func _patch(face: Basis, corner: Vector3, width: float, cells: int, marks: Array[Dictionary] = []) -> Array:
	var span: int = cells + 3
	var points := PackedVector3Array()
	var shades := PackedColorArray()
	points.resize(span * span)
	shades.resize(span * span)
	for row: int in span:
		for column: int in span:
			var toward: Vector3 = _bend(face, corner.x + width * (column - 1) / cells, corner.y + width * (row - 1) / cells)
			var relief: Vector2 = _shape_at(toward, marks)
			points[row * span + column] = toward * (_radius + relief.x)
			shades[row * span + column] = Color(relief.y, relief.y, relief.y)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for row: int in range(1, span - 1):
		for column: int in range(1, span - 1):
			var at: int = row * span + column
			vertices.append(points[at])
			colors.append(shades[at])
			normals.append((points[at + 1] - points[at - 1]).cross(points[at + span] - points[at - span]).normalized())
	var indices := PackedInt32Array()
	var line: int = cells + 1
	for row: int in cells:
		for column: int in cells:
			var at: int = row * line + column
			indices.append_array(PackedInt32Array([at, at + line, at + line + 1, at, at + line + 1, at + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _ball_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var whole: Array = []
	for face: Basis in FACES:
		var arrays: Array = _patch(face, Vector3(-1.0, -1.0, 0.0), 2.0, BALL_CELLS)
		if whole.is_empty():
			whole = arrays
			continue
		var base: int = (whole[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in indices.size():
			indices[i] += base
		whole[Mesh.ARRAY_VERTEX].append_array(arrays[Mesh.ARRAY_VERTEX])
		whole[Mesh.ARRAY_NORMAL].append_array(arrays[Mesh.ARRAY_NORMAL])
		whole[Mesh.ARRAY_COLOR].append_array(arrays[Mesh.ARRAY_COLOR])
		whole[Mesh.ARRAY_INDEX].append_array(indices)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole)
	return mesh


func _relief(toward: Vector3) -> Vector2:
	return _shape_at(toward, dents)


func _shape_at(toward: Vector3, marks: Array[Dictionary]) -> Vector2:
	var at: Vector3 = toward * _radius
	var rise: float = _broad.get_noise_3dv(at) * 1.8 + _fine.get_noise_3dv(at) * 0.3
	var bowl: float = 0.0
	for crater: Vector4 in _craters:
		var t: float = Vector3(crater.x, crater.y, crater.z).distance_to(toward) * _radius / crater.w
		if t < 1.5:
			var hollow: float = maxf(1.0 - t * t, 0.0)
			bowl += (0.22 * exp(-pow((t - 1.0) / 0.2, 2.0)) - hollow * hollow) * crater.w * 0.11
	rise += bowl
	var from_landing: float = toward.distance_to(Vector3.UP) * _radius
	rise *= smoothstep(LANDING_FLAT, LANDING_BLEND, from_landing)
	for dent: Dictionary in marks:
		var t: float = (dent["up"] as Vector3).distance_to(toward) * _radius / float(dent["radius"])
		if t < 1.0:
			rise += float(dent["rise"]) * (1.0 - t * t) * (1.0 - t * t)
	return Vector2(rise, clampf(0.5 + rise * 0.11, 0.0, 1.0))


func _scatter_craters(seed_value: int) -> void:
	_craters.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	while _craters.size() < CRATERS:
		var height: float = dice.randf_range(-1.0, 1.0)
		var turn: float = dice.randf_range(0.0, TAU)
		var flat: float = sqrt(1.0 - height * height)
		var toward := Vector3(cos(turn) * flat, height, sin(turn) * flat)
		var size: float = dice.randf_range(0.09, 0.2) * _radius
		var clear: bool = toward.distance_to(Vector3.UP) * _radius > size * 1.5 + LANDING_BLEND
		for other: Vector4 in _craters:
			clear = clear and Vector3(other.x, other.y, other.z).distance_to(toward) * _radius > (other.w + size) * 0.95
		if clear:
			_craters.append(Vector4(toward.x, toward.y, toward.z, size))


func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


func _paint(code: String) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = code
	if code == SKIN_CODE:
		skin.set_shader_parameter("wash", preload("res://assets/textures/paint_wash.png"))
	return skin


func _exit_tree() -> void:
	for key: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
	_jobs.clear()
	_ready_parts.clear()
