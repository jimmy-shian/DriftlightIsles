class_name MeadowGrass
extends Node3D

const COUNTS: Dictionary = {"low": 650, "mid": 1100, "high": 1800}
const CAPACITY: int = 1800
const INNER: float = 0.5
const OUTER: float = 44.0
const CELL: float = 4.0
const TALL: float = 0.6
const WIDE: float = 0.12
const PIT_EDGE: float = 0.3

var _world: IslandWorld
var _grove: Grove
var _player: Player
var _material := ShaderMaterial.new()
var _crowd: MultiMesh
var _limit: int = 1100
var _filled: int = 0
var _attempts: int = 0
var _poses: Array[Transform3D] = []
var _looks: Array[Color] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _hidden: Dictionary[int, bool] = {}
var _boxes: Array[AABB] = []
var _pits: Array[Dictionary] = []


func setup(world: IslandWorld, grove: Grove, player: Player) -> void:
	_world = world
	_grove = grove
	_player = player


func counts() -> Dictionary:
	return {"limit": _limit, "filled": _filled, "visible": _crowd.visible_instance_count if _crowd != null else 0}


func apply_quality(level: String) -> void:
	_limit = COUNTS.get(level, COUNTS["mid"])
	if _crowd != null:
		_show_count()


func shelter(boxes: Array[AABB], pits: Array[Dictionary]) -> void:
	_boxes = boxes
	_pits = pits.duplicate(true)
	if not is_physics_processing():
		_rehide()


func is_hidden(index: int) -> bool:
	return _hidden.has(index)


func spots() -> Array[Transform3D]:
	return _poses


func _rehide() -> void:
	var hidden: Dictionary[int, bool] = {}
	for box: AABB in _boxes:
		var area: AABB = box.grow(WIDE)
		for i: int in _around(area.position, area.end):
			var foot: Vector3 = _poses[i].origin
			if foot.y < box.end.y and foot.y + TALL > box.position.y and foot.x > area.position.x and foot.x < area.end.x and foot.z > area.position.z and foot.z < area.end.z:
				hidden[i] = true
	for pit: Dictionary in _pits:
		if int(pit["level"]) <= 0:
			continue
		var alone: Array[Dictionary] = [pit]
		var shape := DigShape.new(alone)
		var reach: Vector3 = Vector3.ONE * (DigShape.reach(int(pit["level"])) + PIT_EDGE)
		for i: int in _around((pit["at"] as Vector3) - reach, (pit["at"] as Vector3) + reach):
			if shape.inside(_poses[i].origin, PIT_EDGE):
				hidden[i] = true
	if hidden.size() == _hidden.size() and hidden.has_all(_hidden.keys()):
		return
	_hidden = hidden
	_lay()


func _around(low: Vector3, high: Vector3) -> PackedInt32Array:
	var found := PackedInt32Array()
	for x: int in range(maxi(floori(low.x / CELL), -12), mini(floori(high.x / CELL), 12) + 1):
		for z: int in range(maxi(floori(low.z / CELL), -12), mini(floori(high.z / CELL), 12) + 1):
			found.append_array(_cells.get(Vector2i(x, z), PackedInt32Array()))
	return found


func _lay() -> void:
	var slot: int = 0
	for i: int in _poses.size():
		if _hidden.has(i):
			continue
		_crowd.set_instance_transform(slot, _poses[i])
		_crowd.set_instance_custom_data(slot, _looks[i])
		slot += 1
	_show_count()


func _show_count() -> void:
	var count: int = mini(_limit, _filled)
	var shown: int = count
	for i: int in _hidden:
		if i < count:
			shown -= 1
	_crowd.visible_instance_count = shown


func _ready() -> void:
	_material.shader = preload("res://shaders/meadow_grass.gdshader")
	ShaderFeed.watch(_material)
	var mesh := _tuft()
	mesh.surface_set_material(0, _material)
	_crowd = SoftMaterials.crowd(mesh, CAPACITY)
	_crowd.visible_instance_count = 0
	var view := SoftMaterials.crowd_view(_crowd)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 0.6
	view.visibility_range_end = 105.0
	add_child(view)


func _process(_delta: float) -> void:
	if _player != null:
		_material.set_shader_parameter("traveler", _player.global_position)


func _physics_process(_delta: float) -> void:
	_attempts += 1
	_sample()
	if _filled == CAPACITY or _attempts >= 2:
		set_physics_process(false)
		_lay()
		_rehide()
		if _filled < CAPACITY:
			push_warning("主島草坡有效落點不足 %d / %d" % [_filled, CAPACITY])


func _sample() -> void:
	var ground := _world.get_node_or_null("solid_home") as StaticBody3D
	if ground == null or _world.pond == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 478521
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3.UP, Vector3.DOWN, 1)
	var skipped: Array[RID] = []
	if _player != null:
		skipped.append(_player.get_rid())
	query.exclude = skipped
	var altar := _world.point("altar")
	var spawn := _world.point("spawn")
	var top := _world.get_node("home_ground").find_child("home_top*", true, false) as MeshInstance3D
	if top == null:
		return
	var arrays := top.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var terrain := top.global_transform
	var ring := PackedInt32Array()
	var nearby := PackedInt32Array()
	var spawn_xz := Vector2(spawn.x, spawn.z)
	var focus_xz := spawn_xz.lerp(Vector2.ZERO, 0.55)
	var focus_radius := 20.0
	var altar_xz := Vector2(altar.x, altar.z)
	for k: int in range(0, indices.size(), 3):
		var vertex := terrain * vertices[indices[k]]
		var xz := Vector2(vertex.x, vertex.z)
		if xz.length_squared() > (OUTER + 3.0) * (OUTER + 3.0):
			continue
		var a := indices[k]
		var b := indices[k + 1]
		var c := indices[k + 2]
		if maxf(uv[a].x, maxf(uv[b].x, uv[c].x)) <= 0.467:
			continue
		if maxf(colors[a].g - colors[a].r, maxf(colors[b].g - colors[b].r, colors[c].g - colors[c].r)) <= 0.022:
			continue
		var gap := xz.distance_to(focus_xz)
		if gap < focus_radius + 3.0:
			nearby.append(k)
		if gap > focus_radius - 3.0:
			ring.append(k)
	if ring.is_empty() or nearby.is_empty():
		return
	var used: Dictionary[Vector2i, bool] = {}
	var reserved: Array[Dictionary] = []
	for area: Dictionary in _grove.clear_spots:
		if area["isle"] == "home" and area["use"] in ["build", "core", "court", "terrace", "ruin"]:
			reserved.append(area)
	for kind: String in ["mossrock", "coldrock", "log", "snowlog"]:
		for row: Array in _grove.rows("home", kind):
			var reach := float(_grove.book[kind]["radius"]) * float(row[4]) + 0.23
			reserved.append({"at": Vector2(row[0], row[2]), "radius": reach})
	_filled = 0
	_poses.clear()
	_looks.clear()
	_cells.clear()
	var paved: Dictionary[int, bool] = {}
	var listed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/world_m1/paved.json"))
	for code: Variant in listed if listed is Array else []:
		paved[int(code)] = true
	var probes := 0
	for trial: int in 36000:
		var focused := _filled % 10 < 7
		var pool := nearby if focused else ring
		var triangle := pool[rng.randi_range(0, pool.size() - 1)]
		var a := indices[triangle]
		var b := indices[triangle + 1]
		var c := indices[triangle + 2]
		var u := sqrt(rng.randf())
		var v := rng.randf()
		var weights := Vector3(1.0 - u, u * (1.0 - v), u * v)
		if weights.dot(Vector3(uv[a].x, uv[b].x, uv[c].x)) <= 0.467:
			continue
		var green := Vector3(colors[a].g - colors[a].r, colors[b].g - colors[b].r, colors[c].g - colors[c].r)
		if weights.dot(green) <= 0.022:
			continue
		var surface := terrain * (vertices[a] * weights.x + vertices[b] * weights.y + vertices[c] * weights.z)
		var pos := Vector2(surface.x, surface.z)
		if (pos.distance_squared_to(focus_xz) < focus_radius * focus_radius) != focused:
			continue
		if pos.length_squared() < INNER * INNER or pos.length_squared() > OUTER * OUTER:
			continue
		if pos.distance_squared_to(altar_xz) < 13.4 * 13.4 or _world.pond.over_water(surface) or _reserved(pos, reserved):
			continue
		if paved.has((floori(pos.x * 4.0) + 1024) * 4096 + floori(pos.y * 4.0) + 1024):
			continue
		var cell := Vector2i((pos * 5.0).floor())
		if used.has(cell):
			continue
		query.from = Vector3(pos.x, 70.0, pos.y)
		query.to = Vector3(pos.x, -1.0, pos.y)
		var hit := space.intersect_ray(query)
		while not hit.is_empty() and (hit["collider"] as Node).has_meta("piece"):
			skipped.append(hit["rid"])
			query.exclude = skipped
			hit = space.intersect_ray(query)
		probes += 1
		if hit.is_empty() or hit["collider"] != ground:
			if probes >= 64 and _filled == 0 and _attempts == 1:
				return
			continue
		var at: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		if normal.y < 0.80 or at.y < 0.38 or absf(at.y - surface.y) > 0.045:
			continue
		if _world.pond.covers(at) or _grove.brush_near(at, 0.32):
			continue
		var tone := 0.5 + 0.24 * sin(at.x * 0.79 + at.z * 0.46) + 0.17 * sin(at.z * 1.75 - at.x * 0.33)
		var spin := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, rng.randf_range(-PI, PI))
		_poses.append(Transform3D(spin, at - normal * 0.024))
		_looks.append(Color(rng.randf(), tone, rng.randf(), 1.0))
		var home := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if not _cells.has(home):
			_cells[home] = PackedInt32Array()
		_cells[home].append(_filled)
		used[cell] = true
		_filled += 1
		if _filled == CAPACITY:
			break


func _reserved(pos: Vector2, areas: Array[Dictionary]) -> bool:
	for area: Dictionary in areas:
		var radius: float = area["radius"]
		if pos.distance_squared_to(area["at"]) < radius * radius:
			return true
	return false


func _tuft() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i: int in 5:
		var angle := i * 2.39996
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x) * lerpf(0.036, 0.052, float((i * 2) % 5) * 0.25)
		var foot := direction * (0.023 + 0.018 * i)
		var seed := float((i * 3) % 5) * 0.25
		var stem := Vector3.UP * lerpf(0.46, 0.72, seed)
		var outward := direction * (0.063 + 0.019 * i)
		var mid := foot + stem * 0.56 + outward * 0.29
		var k := vertices.size()
		vertices.append_array([foot - side, foot + side, mid - side * 0.58, mid + side * 0.58, foot + stem + outward])
		for h: float in [0.0, 0.0, 0.56, 0.56, 1.0]:
			uv.append(Vector2(seed, h))
		indices.append_array([k, k + 1, k + 2, k + 2, k + 1, k + 3, k + 2, k + 3, k + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
