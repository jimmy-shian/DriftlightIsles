class_name GatherSystem
extends Node3D

signal gathered(kind: String)

const PER_ISLE: Dictionary = {"flower": 4, "stone": 3, "wood": 3}
const REGROW_SECONDS: float = 180.0
const CLOCK_SLACK: float = 60.0
const PICK_REACH: float = 1.3
const RING_NEAR: float = 6.0
const RING_FAR: float = 24.0
const TRIES: int = 40
const CLEAR_SIDE: float = 0.35
const CLEAR_HIGH: float = 0.6
const PIT_DROP: float = 0.05
const SPROUT_SECONDS: float = 1.5
const ROUND_TICKS: int = 30

var player: Player
var dig: DigSystem
var build: BuildSystem
var inventory: Inventory
var places: Array[Dictionary] = []
var nodes: Array[Dictionary] = []

var _state: Dictionary = {}
var _meshes: Dictionary = {}
var _material: Material
var _grown: bool = false
var _turn: int = 0


func _ready() -> void:
	_material = SoftMaterials.new(false, 1.2).surface
	_meshes = {"flower": _flower(), "stone": _stone(), "wood": _wood()}


func _physics_process(_delta: float) -> void:
	if not _grown:
		_grow()
		return
	for i: int in range(_turn, nodes.size(), ROUND_TICKS):
		var sprout: MeshInstance3D = nodes[i]["view"]
		var hidden: bool = not sprout.visible
		_show(nodes[i])
		if hidden and sprout.visible:
			sprout.scale = Vector3.ONE * 0.05
			sprout.create_tween().tween_property(sprout, "scale", Vector3.ONE, SPROUT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn = (_turn + 1) % ROUND_TICKS
	var at: Vector3 = player.global_position
	for node: Dictionary in nodes:
		var view: MeshInstance3D = node["view"]
		if not view.visible or view.scale.x < 0.99:
			continue
		if player.state == Player.State.GROUND and (dig == null or not dig.busy()) and view.position.distance_to(at) < PICK_REACH:
			collect(node)


func blocked(at: Vector3) -> bool:
	if dig != null and dig.pits != null and dig.pits.drop_at(at) > PIT_DROP:
		return true
	if build == null:
		return false
	var room := AABB(at - Vector3(CLEAR_SIDE, 0.0, CLEAR_SIDE), Vector3(CLEAR_SIDE * 2.0, CLEAR_HIGH, CLEAR_SIDE * 2.0))
	for box: AABB in build.boxes_near(at, CLEAR_SIDE + CLEAR_HIGH):
		if box.intersects(room):
			return true
	return false


func _show(node: Dictionary) -> void:
	var view: MeshInstance3D = node["view"]
	var until: float = float(_state.get(node["id"], {}).get("until", 0.0))
	view.visible = wait_left(until, REGROW_SECONDS) <= 0.0 and not blocked(view.position)


func collect(node: Dictionary) -> bool:
	var view: MeshInstance3D = node["view"]
	if not view.visible:
		return false
	if blocked(view.position):
		view.visible = false
		return false
	if not harvest(node, inventory, _state, REGROW_SECONDS):
		return false
	view.visible = false
	gathered.emit(node["kind"])
	return true


static func harvest(node: Dictionary, bag: Inventory, state: Dictionary, seconds: float) -> bool:
	var row: Dictionary = state.get(node["id"], {})
	var turn: int = int(row.get("turn", 0))
	for i: int in bag.size() + 1:
		var id: String = "%s#%d" % [node["id"], turn + i]
		if bag.has(id):
			continue
		var meta: Dictionary = {"object_id": id, "origin": node["isle"]}
		if ItemCatalog.MINERALS.has(node["kind"]):
			meta["category"] = "mineral"
		bag.begin_batch()
		if bag.add(node["kind"], meta) == "":
			bag.end_batch()
			return false
		row["turn"] = turn + i + 1
		row["until"] = Time.get_unix_time_from_system() + seconds
		state[node["id"]] = row
		bag.end_batch()
		return true
	return false


func export_state() -> Dictionary:
	return _state.duplicate(true)


func import_state(data: Variant) -> void:
	_state = restore_timers(data, REGROW_SECONDS)
	for node: Dictionary in nodes:
		_show(node)


static func wait_left(until: float, seconds: float) -> float:
	var left: float = until - Time.get_unix_time_from_system()
	return 0.0 if left > seconds + CLOCK_SLACK else left


static func restore_timers(data: Variant, seconds: float) -> Dictionary:
	var state: Dictionary = {}
	if not data is Dictionary:
		return state
	var latest: float = Time.get_unix_time_from_system() + seconds
	for id: Variant in data:
		if not data[id] is Dictionary:
			continue
		var row: Dictionary = data[id].duplicate(true)
		var turn: Variant = row.get("turn")
		var until: Variant = row.get("until")
		row["turn"] = maxi(0, int(turn)) if (turn is int or turn is float) and is_finite(float(turn)) else 0
		row["until"] = clampf(float(until), 0.0, latest) if (until is int or until is float) and is_finite(float(until)) else 0.0
		state[str(id)] = row
	return state


func _grow() -> void:
	_grown = true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if build != null:
		for piece: Node in build.get_children():
			if piece is StaticBody3D:
				skip.append((piece as StaticBody3D).get_rid())
	var random := RandomNumberGenerator.new()
	for place: Dictionary in places:
		random.seed = hash(place["id"])
		var landing: Vector3 = place["landing"]
		for kind: String in PER_ISLE:
			var made: int = 0
			var tries: int = 0
			while made < int(PER_ISLE[kind]) and tries < TRIES:
				tries += 1
				var angle: float = random.randf() * TAU
				var reach: float = random.randf_range(RING_NEAR, RING_FAR)
				var from: Vector3 = landing + Vector3(cos(angle) * reach, 6.0, sin(angle) * reach)
				var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 1, skip)
				var hit: Dictionary = space.intersect_ray(query)
				if hit.is_empty() or (hit["normal"] as Vector3).y < 0.92 or WaterBody.find(get_tree(), hit["position"]) != null or Thicket.bits(hit["position"]) != 0:
					continue
				var view := MeshInstance3D.new()
				view.mesh = _meshes[kind]
				view.material_override = _material
				view.position = hit["position"]
				view.rotation.y = angle
				view.visibility_range_end = 60.0
				add_child(view)
				nodes.append({"id": "%s:%s:%d" % [place["id"], kind, made], "kind": kind, "isle": place["id"], "view": view})
				made += 1
	import_state(_state.duplicate(true))


func _oval(tint: String, center: Vector3, span: Vector3, turn: Basis = Basis.IDENTITY) -> Array:
	var source := SphereMesh.new()
	source.radius = 1.0
	source.height = 2.0
	source.radial_segments = 7
	source.rings = 3
	return [source, Color(tint), Transform3D(turn * Basis.from_scale(span), center)]


func _twig(tint: String, start: Vector3, end: Vector3, base: float, tip: float) -> Array:
	var source := CylinderMesh.new()
	source.top_radius = tip
	source.bottom_radius = base
	source.height = start.distance_to(end)
	source.radial_segments = 9
	source.rings = 0
	var turn := Basis(Quaternion(Vector3.UP, start.direction_to(end)))
	return [source, Color(tint), Transform3D(turn, (start + end) * 0.5)]


func _leaf(tint: String, base: Vector3, end: Vector3, width: float) -> Array:
	var turn := Basis.looking_at(base.direction_to(end), Vector3.UP)
	return _oval(tint, (base + end) * 0.5, Vector3(width, width * 0.30, end.distance_to(base) * 0.54), turn)


func _flower() -> ArrayMesh:
	var bud := Vector3(-0.106, 0.334, -0.053)
	var bend := Vector3(0.037, 0.194, 0.01)
	var crown := Vector3(0.012, 0.456, 0.008)
	var parts: Array = [
		_twig("657447", Vector3.ZERO, bend, 0.018, 0.014),
		_twig("7f9149", bend, crown, 0.014, 0.011),
		_twig("889050", bend, bud, 0.011, 0.007),
		_oval("e8a487", bud, Vector3(0.041, 0.059, 0.042), Basis(Vector3.BACK, 0.56)),
		_leaf("87a165", bend, Vector3(0.23, 0.32, 0.047), 0.061),
		_leaf("71904f", bend * 0.44, Vector3(-0.19, 0.20, 0.14), 0.066),
		_leaf("587d5c", bend * 0.23, Vector3(0.16, 0.135, -0.18), 0.069),
	]
	var slope := Basis(Vector3.RIGHT, 0.57)
	for i: int in 5:
		var turn := slope * Basis(Vector3.UP, i * TAU / 5.0)
		var center := crown + turn * Vector3(0.083, 0.018, 0)
		parts.append(_oval("ffefe1" if i % 2 else "fffbdd", center, Vector3(0.086, 0.024, 0.058), turn * Basis(Vector3.BACK, 0.26)))
	parts.append(_oval("e4a13b", crown + slope.y * 0.026, Vector3(0.052, 0.035, 0.052), slope))
	return _mesh(parts)


func _stone() -> ArrayMesh:
	var lean := Basis(Vector3.BACK, 0.31)
	return _mesh([
		_oval("9e9592", Vector3(-0.04, 0.122, 0.0), Vector3(0.22, 0.16, 0.178), lean),
		_oval("b8ad98", Vector3(0.141, 0.073, 0.107), Vector3(0.135, 0.099, 0.119), Basis(Vector3.UP, 0.52)),
		_oval("817c78", Vector3(-0.124, 0.04, 0.158), Vector3(0.103, 0.055, 0.087)),
		_oval("a5ac65", Vector3(-0.063, 0.254, 0.045), Vector3(0.119, 0.037, 0.096), lean),
		_oval("828e54", Vector3(-0.123, 0.211, 0.096), Vector3(0.084, 0.036, 0.066), lean),
		_leaf("7d914e", Vector3(0.124, 0.0, -0.05), Vector3(0.24, 0.188, -0.047), 0.036),
		_leaf("a3ac62", Vector3(0.132, 0.01, -0.05), Vector3(0.18, 0.239, -0.137), 0.039),
	])


func _wood() -> ArrayMesh:
	var start := Vector3(-0.369, 0.11, 0.0)
	var end := Vector3(0.363, 0.084, 0.0)
	var fork := Vector3(0.106, 0.274, 0.013)
	var parts: Array = [
		_twig("865434", start, end, 0.11, 0.084),
		_twig("9a6842", Vector3(-0.03, 0.118, 0.0), fork, 0.059, 0.034),
		_leaf("7b924f", fork, Vector3(0.252, 0.349, 0.046), 0.047),
		_leaf("a0a85a", fork, Vector3(0.027, 0.379, -0.062), 0.043),
		_oval("776e41", Vector3(-0.211, 0.186, 0.04), Vector3(0.108, 0.033, 0.064)),
	]
	for at: Vector3 in [start, end]:
		var out := (end.direction_to(start) if at == start else start.direction_to(end)) * 0.002
		var r: float = 0.091 if at == start else 0.068
		parts.append(_twig("e0b675", at, at + out, r, r))
		parts.append(_twig("a87345", at + out, at + out * 2, r * 0.64, r * 0.64))
		parts.append(_twig("d9a563", at + out * 2, at + out * 3, r * 0.50, r * 0.50))
	return _mesh(parts)


func _mesh(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var arrays: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var move: Transform3D = part[2]
		var shift: int = vertices.size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			vertices.append(move * vertex)
			var tint: Color = part[1]
			var lift: float = clampf((move.basis * vertex).y * 1.4, -0.19, 0.12)
			colors.append((tint.lightened(lift) if lift > 0.0 else tint.darkened(-lift)).srgb_to_linear())
		var normal_basis := move.basis.inverse().transposed()
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((normal_basis * normal).normalized())
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(index + shift)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
