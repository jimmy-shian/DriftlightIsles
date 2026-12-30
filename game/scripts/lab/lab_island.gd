class_name LabIsland
extends StaticBody3D

signal rebuilt

const APPLY_PER_TICK: int = 2
const GroveView := preload("res://scripts/lab/lab_grove.gd")

static var _surface: ShaderMaterial
static var _materials: SoftMaterials
static var _hut_meshes: Dictionary = {}

var id: String = ""
var origin_id: String = ""
var lineage: Array[String] = []
var core_id: String = ""
var managed_by: String = ""
var core_at: Vector3 = Vector3.INF
var maturity: float = 0.0
var volume: LabVolume
var water: LabWater
var pool: LabPool
var place: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
var yaw: float = 0.0
var drift: Vector3 = Vector3.ZERO
var spin: float = 0.0
var props: Dictionary = {}
var solid_units: int = 0
var middle: Vector3 = Vector3.ZERO
var reach: float = 0.0
var glade: float = 1.8
var last_mesh_ms: float = 0.0
var last_apply_ms: float = 0.0

var _chunks: Dictionary = {}
var _dirty: Dictionary = {}
var _jobs: Dictionary = {}
var _ready_parts: Array[Dictionary] = []
var _lock: Mutex = Mutex.new()
var _views: Dictionary = {}
var _grove: GroveView


func _ready() -> void:
	LabGrowth.show_core(self)
	_grove = GroveView.new()
	add_child(_grove)


static func materials() -> SoftMaterials:
	if _materials == null:
		_materials = SoftMaterials.new(false)
	return _materials


static func land_paint() -> ShaderMaterial:
	if _surface == null:
		_surface = ShaderMaterial.new()
		_surface.shader = preload("res://shaders/lab_land.gdshader")
		SoftMaterials.bind_land(_surface)
		_surface.set_shader_parameter("am_rockface", SoftMaterials.AM_ROCKFACE)
		_surface.set_shader_parameter("land_tiles", SoftMaterials.LAND_TILES)
		_surface.set_shader_parameter("meadow_paper", preload("res://assets/textures/meadow_wash.png"))
		_surface.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
		ShaderFeed.watch(_surface)
	return _surface


func setup(new_id: String, shape: LabVolume, runs: PackedInt32Array = PackedInt32Array(), from: LabVolume = null) -> void:
	id = new_id
	name = new_id.replace(":", "_").replace("/", "_")
	volume = shape
	collision_layer = 1
	collision_mask = 0
	measure(runs, from)
	touch_all()


func inherit(land: LabIsland) -> void:
	origin_id = land.id
	lineage.assign(land.lineage)
	lineage.append(land.id)
	managed_by = land.managed_by
	place = land.place.duplicate()
	yaw = land.yaw


func attach_water(made: LabWater) -> void:
	water = made
	add_child(water)
	water.setup(volume)
	if pool == null:
		pool = LabPool.new()
		pool.name = "Pool"
		pool.land = self
		add_child(pool)


func measure(runs: PackedInt32Array = PackedInt32Array(), from: LabVolume = null) -> void:
	if from == null:
		from = volume
	if runs.is_empty():
		for piece: PackedInt32Array in from.components():
			runs.append_array(piece)
	var sum := Vector3.ZERO
	var low := Vector3(from.size)
	var high := Vector3.ZERO
	var total: int = 0
	for i: int in range(0, runs.size(), 2):
		var a := Vector3(from.cell_of(runs[i]))
		var count: int = runs[i + 1] - runs[i] + 1
		total += count
		sum += (a + Vector3((count - 1) * 0.5, 0, 0)) * count
		low = low.min(a)
		high = high.max(a + Vector3(count - 1, 0, 0))
	solid_units = total
	if total > 0:
		middle = from.origin + sum / total
		reach = maxf((from.origin + low - middle).length(), (from.origin + high - middle).length())


func stretch(at: Vector3, radius: float, units: int) -> void:
	solid_units = maxi(solid_units + roundi(units / 255.0), 0)
	reach = maxf(reach, at.distance_to(middle) + radius)


func touch_all() -> void:
	var count: Vector3i = volume.chunk_count()
	for y: int in count.y:
		for z: int in count.z:
			for x: int in count.x:
				_dirty[Vector3i(x, y, z)] = true
	for key: Vector3i in _chunks:
		_dirty[key] = true


func touch(low: Vector3i, high: Vector3i) -> void:
	var a: Vector3i = (low - Vector3i.ONE).max(Vector3i.ZERO) / LabVolume.CHUNK
	var b: Vector3i = (high + Vector3i.ONE).min(volume.size - Vector3i.ONE) / LabVolume.CHUNK
	for y: int in range(a.y, b.y + 1):
		for z: int in range(a.z, b.z + 1):
			for x: int in range(a.x, b.x + 1):
				_dirty[Vector3i(x, y, z)] = true
	if water != null:
		water.terrain_changed(low, high)


func is_settled() -> bool:
	return _dirty.is_empty() and _jobs.is_empty() and _ready_parts.is_empty()


func pump() -> void:
	for key: Vector3i in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[key]):
			WorkerThreadPool.wait_for_task_completion(_jobs[key])
			_jobs.erase(key)
	if not _dirty.is_empty():
		var frozen: LabVolume = volume.copy()
		for key: Vector3i in _dirty.keys():
			if not _jobs.has(key):
				_dirty.erase(key)
				_jobs[key] = WorkerThreadPool.add_task(_mesh.bind(frozen, key))
	var from: int = Time.get_ticks_usec()
	var applied: int = 0
	while applied < APPLY_PER_TICK:
		_lock.lock()
		var part: Dictionary = {} if _ready_parts.is_empty() else _ready_parts.pop_front()
		_lock.unlock()
		if part.is_empty():
			break
		_apply(part)
		applied += 1
	if applied > 0:
		last_apply_ms = (Time.get_ticks_usec() - from) / 1000.0
		if is_settled():
			rebuilt.emit()


func finish_now() -> void:
	while not is_settled():
		pump()
		if not _jobs.is_empty():
			OS.delay_msec(1)


func _mesh(frozen: LabVolume, key: Vector3i) -> void:
	var from: int = Time.get_ticks_usec()
	var made: Dictionary = {}
	if key.x < frozen.chunk_count().x and key.y < frozen.chunk_count().y and key.z < frozen.chunk_count().z:
		made = frozen.mesh_chunk(key)
	var part: Dictionary = {"key": key}
	if not made.is_empty() and not (made["faces"] as PackedVector3Array).is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = made["faces"]
		arrays[Mesh.ARRAY_NORMAL] = made["normals"]
		arrays[Mesh.ARRAY_COLOR] = made["colors"]
		part["arrays"] = arrays
	part["ms"] = (Time.get_ticks_usec() - from) / 1000.0
	_lock.lock()
	_ready_parts.append(part)
	_lock.unlock()


func _apply(part: Dictionary) -> void:
	last_mesh_ms = part["ms"]
	var key: Vector3i = part["key"]
	if _grove != null:
		if part.has("arrays"):
			_grove.update_chunk(key, part["arrays"][Mesh.ARRAY_VERTEX], part["arrays"][Mesh.ARRAY_COLOR])
		else:
			_grove.update_chunk(key, PackedVector3Array(), PackedColorArray())
	if not part.has("arrays"):
		if _chunks.has(key):
			for node: Node in _chunks[key]:
				node.queue_free()
			_chunks.erase(key)
		return
	if not _chunks.has(key):
		var look := MeshInstance3D.new()
		look.material_override = land_paint()
		var hull := CollisionShape3D.new()
		add_child(look)
		add_child(hull)
		_chunks[key] = [look, hull]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part["arrays"])
	var back_faces: PackedVector3Array = part["arrays"][Mesh.ARRAY_VERTEX].duplicate()
	back_faces.reverse()
	var shadow: Array = []
	shadow.resize(Mesh.ARRAY_MAX)
	shadow[Mesh.ARRAY_VERTEX] = back_faces
	var caster := ArrayMesh.new()
	caster.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shadow)
	mesh.shadow_mesh = caster
	(_chunks[key][0] as MeshInstance3D).mesh = mesh
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(part["arrays"][Mesh.ARRAY_VERTEX])
	(_chunks[key][1] as CollisionShape3D).shape = shape


func triangle_count() -> int:
	var total: int = 0
	for key: Vector3i in _chunks:
		total += ((_chunks[key][0] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	@warning_ignore("integer_division")
	return total / 3


func settle_transform(space: LabSpace) -> void:
	transform = Transform3D(Basis(Vector3.UP, yaw), space.to_scene(place))


func to_island(point: Vector3) -> Vector3:
	return Basis(Vector3.UP, -yaw) * (point - position)


func to_scene(point: Vector3) -> Vector3:
	return position + Basis(Vector3.UP, yaw) * point


func add_prop(prop_id: String, record: Dictionary) -> void:
	props[prop_id] = record
	show_prop(prop_id)


func move_prop(prop_id: String, by: Vector3) -> void:
	props[prop_id]["at"] = (props[prop_id]["at"] as Vector3) + by
	if _views.has(prop_id):
		(_views[prop_id] as Node3D).position += by


func remove_prop(prop_id: String) -> Dictionary:
	var record: Dictionary = props.get(prop_id, {})
	props.erase(prop_id)
	if _views.has(prop_id):
		(_views[prop_id] as Node).queue_free()
		_views.erase(prop_id)
	return record


func show_prop(prop_id: String) -> void:
	if _views.has(prop_id):
		(_views[prop_id] as Node).queue_free()
	var record: Dictionary = props[prop_id]
	var extent: Vector3 = record.get("size", Vector3.ONE)
	var look: Node3D
	if record.get("group", "") == "hut" and prop_id in ["hut:walls", "hut:roof"]:
		look = _hut_view(prop_id == "hut:roof", extent, record)
	else:
		var box := BoxMesh.new()
		box.size = extent
		var block := MeshInstance3D.new()
		block.mesh = box
		var paint := StandardMaterial3D.new()
		paint.albedo_color = record.get("tint", Color(0.74, 0.60, 0.46))
		paint.roughness = 1.0
		paint.metallic_specular = 0.0
		block.material_override = paint
		look = block
	var hull := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extent
	hull.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = (record["at"] as Vector3) + Vector3.UP * extent.y * 0.5
	body.rotation.y = record.get("yaw", 0.0)
	body.add_child(look)
	body.add_child(hull)
	add_child(body)
	_views[prop_id] = body


func _hut_view(roof: bool, extent: Vector3, record: Dictionary) -> Node3D:
	var foot: Vector3 = record["at"] - Vector3.UP * (2.4 if roof else 0.0)
	var facing := Basis(Vector3.UP, record.get("yaw", 0.0))
	var lift := 0.0
	for x: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
		for z: float in [-1.44, 0.0, 1.44]:
			var top := volume.top_at(foot + facing * Vector3(x, 0, z))
			if is_finite(top):
				lift = maxf(lift, top - foot.y - 0.05)
	lift = minf(lift, 1.1)
	var trim := minf(lift * 0.32, 0.27)
	var holder := Node3D.new()
	holder.position.y = -extent.y * 0.5 + lift - (trim if roof else 0.0)
	holder.scale = Vector3(0.80, 0.74 if roof else 1.0, 0.72)
	for item: Dictionary in BuildCatalog.parts("hut"):
		var piece: String = item["id"]
		if (BuildCatalog.snap_kind(piece) == "roof") != roof:
			continue
		if not _hut_meshes.has(piece):
			_hut_meshes[piece] = materials().load_meshes(BuildCatalog.path(piece), false)
		for mesh: ArrayMesh in _hut_meshes[piece]:
			var view := MeshInstance3D.new()
			view.mesh = mesh
			view.rotation.y = int(item["turn"]) * PI * 0.5
			view.position = Vector3.ZERO if roof else item["offset"]
			if piece == "floor_wood":
				view.position.y -= lift
				view.scale.y = 1.0 + lift / 0.2
			elif not roof:
				view.scale.y = 1.0 - trim / 2.2
			holder.add_child(view)
	return holder


func prop_supported(record: Dictionary) -> bool:
	var at: Vector3 = record["at"]
	return volume.density(at + Vector3.DOWN * 0.6) >= LabVolume.SOLID and volume.density(at + Vector3.UP * 0.8) < LabVolume.SOLID


func props_near(point: Vector3, radius: float) -> bool:
	for prop_id: String in props:
		var record: Dictionary = props[prop_id]
		var extent: Vector3 = record.get("size", Vector3.ONE)
		if ((record["at"] as Vector3) + Vector3.UP * extent.y * 0.5).distance_to(point) < radius + extent.length() * 0.5:
			return true
	return false


func export_state() -> Dictionary:
	var things: Dictionary = {}
	for prop_id: String in props:
		things[prop_id] = pack_prop(props[prop_id])
	return {
		"id": id,
		"origin_id": origin_id,
		"lineage": lineage.duplicate(),
		"core_id": core_id,
		"managed_by": managed_by,
		"core_at": [core_at.x, core_at.y, core_at.z] if core_at.is_finite() else [],
		"maturity": maturity,
		"place": Array(place),
		"yaw": yaw,
		"drift": [drift.x, drift.y, drift.z],
		"spin": spin,
		"terrain": volume.export_state(),
		"water": water.export_state() if water != null else null,
		"props": things,
	}


func import_state(state: Dictionary) -> void:
	setup(state["id"], LabVolume.from_state(state["terrain"]))
	origin_id = state["origin_id"]
	lineage.assign(state["lineage"])
	core_id = state["core_id"]
	managed_by = state["managed_by"]
	var heart: Array = state["core_at"]
	core_at = Vector3(heart[0], heart[1], heart[2]) if heart.size() == 3 else Vector3.INF
	maturity = state["maturity"]
	place = PackedFloat64Array(state["place"])
	yaw = state["yaw"]
	drift = Vector3(state["drift"][0], state["drift"][1], state["drift"][2])
	spin = state["spin"]
	for prop_id: String in props.keys():
		remove_prop(prop_id)
	for prop_id: String in state["props"]:
		add_prop(prop_id, unpack_prop(state["props"][prop_id]))


static func pack_prop(record: Dictionary) -> Dictionary:
	var packed: Dictionary = record.duplicate()
	for key: String in ["at", "size"]:
		if packed.has(key):
			packed[key] = [packed[key].x, packed[key].y, packed[key].z]
	if packed.has("tint"):
		packed["tint"] = (packed["tint"] as Color).to_html()
	return packed


static func unpack_prop(packed: Dictionary) -> Dictionary:
	var record: Dictionary = packed.duplicate()
	for key: String in ["at", "size"]:
		if record.has(key):
			record[key] = Vector3(record[key][0], record[key][1], record[key][2])
	if record.has("tint"):
		record["tint"] = Color(record["tint"])
	return record


func finish_jobs() -> void:
	for key: Vector3i in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
	_jobs.clear()


func _exit_tree() -> void:
	finish_jobs()
