class_name DigPits
extends Node3D

const IslandWorld := preload("res://scripts/world/island_world.gd")
signal settled

var settled_at: Vector3 = Vector3.INF

const LIMIT: int = 40
const WAKE: float = 14.0
const LOOK: float = 0.4
const PEEK: float = 0.1
const WARM_PER_FRAME: int = 3
const GREENS: Array[String] = ["turf", "clutter_near"]
const THINGS: Array[String] = ["altar", "arch", "bridge", "terrace_stairs", "isle_stairs", "lanterns", "boulders", "pillars_warm", "pillars_cool", "home_rocks"]
const GROUNDS: Array[String] = ["home_ground", "isle_ground"]
const BODIES: Dictionary = {"solid_home": "home_ground", "solid_isle": "isle_ground"}
const CROWDS: Array[String] = ["Flora", "Shore", "Grove"]
const Rainwater := preload("res://scripts/world/dig_puddle.gd")

var pits: Array[Dictionary] = []
var plates: Array[DigPlate] = []
var world: IslandWorld
var eye: Node3D
var last_work_ms: float = 0.0
var last_apply_ms: float = 0.0
var apply_ms: Dictionary = {}

var _paint: ShaderMaterial
var _water_paint: ShaderMaterial
var _puddles: Array[Rainwater] = []
var _queue: Array[DigPlate] = []
var _preparing: DigPlate
var _busy: bool = false
var _tasks: Array[int] = []
var _pending_body: StaticBody3D
var _working_at: Vector3 = Vector3.INF
var _wait: float = 0.0
var _peek: float = 0.0
var _leafed: bool = false
var _clear: float = 0.0
var _listed: bool = false
var _stale: Array[Dictionary] = []
var _fields: Array[MultiMeshInstance3D] = []
var _tucked: Array[Dictionary] = []
var _laid: Array[AABB] = []
var _relay: bool = false


func _ready() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/pit_ground.gdshader")
	SoftMaterials.bind_land(_paint)
	_paint.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
	_paint.set_shader_parameter("land_tiles", SoftMaterials.LAND_TILES)
	_paint.set_shader_parameter("meadow_paper", preload("res://assets/textures/meadow_wash.png"))
	_paint.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	_water_paint = ShaderMaterial.new()
	_water_paint.shader = preload("res://shaders/dig_water.gdshader")
	_water_paint.set_shader_parameter("wc_water", SoftMaterials.WC_WATER)
	_water_paint.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	ShaderFeed.watch(_water_paint)


func _list() -> void:
	_listed = true
	for holder: Node in world.get_children():
		var title: String = holder.name
		if holder is StaticBody3D and BODIES.has(title):
			_note(holder, DigPlate.Role.BODY, _extent(world.get_node_or_null(str(BODIES[title]))))
		elif title in GROUNDS:
			_note_all(holder, DigPlate.Role.GROUND)
		elif title in GREENS:
			_note_all(holder, DigPlate.Role.GREEN)
		elif title in THINGS:
			_note_all(holder, DigPlate.Role.THING)
		elif title == "water":
			_note_all(holder, DigPlate.Role.WATER)
	for isle: Node in world.isles.get_children():
		for part: Node in isle.get_children():
			var title: String = part.name
			if part is StaticBody3D:
				_note(part, DigPlate.Role.BODY, _extent(isle))
			elif part is MeshInstance3D and (part as MeshInstance3D).visibility_range_begin <= 0.0:
				if "_ground" in title:
					_note(part, DigPlate.Role.GROUND)
				elif "_rocks" in title:
					_note(part, DigPlate.Role.THING)
				elif "_water" in title:
					_note(part, DigPlate.Role.WATER)
				elif "_turf" in title or "_plants" in title or "_green" in title:
					_note(part, DigPlate.Role.GREEN)


func _note_all(holder: Node, role: DigPlate.Role) -> void:
	for piece: Node in holder.find_children("*", "MeshInstance3D", true, false):
		if not str(piece.name).begins_with("home_cliff") and not str(piece.name).begins_with("isle_cliff"):
			_note(piece, role)


func _extent(holder: Node) -> AABB:
	var whole := AABB()
	if holder == null:
		return whole
	for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if piece.visibility_range_begin > 0.0:
			continue
		var own: AABB = piece.global_transform * piece.mesh.get_aabb()
		whole = own if whole.size == Vector3.ZERO else whole.merge(own)
	return whole


func _note(node: Node3D, role: DigPlate.Role, known: AABB = AABB()) -> void:
	if role == DigPlate.Role.BODY:
		plates.append(DigPlate.new(node, role, 0, known))
		return
	var mesh: Mesh = (node as MeshInstance3D).mesh
	for i: int in mesh.get_surface_count():
		plates.append(DigPlate.new(node, role, i))


func _look_out(delta: float) -> void:
	_peek -= delta
	if _peek <= 0.0 and not _busy:
		_peek = PEEK
		var camera: Camera3D = get_viewport().get_camera_3d()
		_leafed = false
		for plate: DigPlate in plates if camera != null else []:
			if plate.ready and plate.role == DigPlate.Role.GREEN and is_instance_valid(plate.node) and plate.box.has_point(camera.global_position) and plate.wraps(camera.global_position):
				_leafed = true
				break
	var wanted: float = 1.0 if _leafed else 0.0
	if is_equal_approx(_clear, wanted):
		return
	_clear = move_toward(_clear, wanted, delta * 8.0)
	var ink := world._materials.morph.next_pass as ShaderMaterial
	if ink != null:
		ink.set_shader_parameter("inside", _clear)


func _process(delta: float) -> void:
	_look_out(delta)
	_wait -= delta
	if _wait <= 0.0 and eye != null:
		_wait = LOOK
		wake(eye.global_position)
	if not _busy and not _queue.is_empty():
		_prepare(_queue.pop_front())
	elif not _busy:
		for i: int in _stale.size():
			var region: Dictionary = _stale[i]
			if ready_at(region["at"]):
				_stale.remove_at(i)
				_revise(region["at"], region["reach"])
				break
		if _relay and not _busy:
			_shade()


func cover(boxes: Array[AABB]) -> void:
	_laid = boxes
	_relay = true


func _shade() -> void:
	_relay = false
	_busy = true
	var touched: Dictionary[DigPlate, Array] = {}
	for plate: DigPlate in plates:
		if not plate.ready or plate.role != DigPlate.Role.GREEN or not is_instance_valid(plate.node):
			continue
		var near: Array[AABB] = _laid.filter(func(box: AABB) -> bool: return box.grow(DigPlate.HEADROOM).intersects(plate.box))
		if not near.is_empty() or plate.covered() > 0:
			touched[plate] = near
	if not touched.is_empty():
		await _in_thread(func() -> void:
			for plate: DigPlate in touched:
				plate.shelter(touched[plate]))
		for plate: DigPlate in touched:
			if plate.index_changed and is_instance_valid(plate.node):
				await get_tree().process_frame
				_apply(plate)
	_busy = false


func covered() -> int:
	var total: int = 0
	for plate: DigPlate in plates:
		total += plate.covered()
	return total


func wake(at: Vector3) -> void:
	if not _listed:
		_list()
	for plate: DigPlate in plates:
		if not plate.ready and plate != _preparing and plate not in _queue and is_instance_valid(plate.node) and plate.box.grow(WAKE).has_point(at):
			if plate.role == DigPlate.Role.GROUND or plate.role == DigPlate.Role.BODY:
				_queue.push_front(plate)
			else:
				_queue.append(plate)


func ready_at(at: Vector3) -> bool:
	if not _listed:
		return false
	var grounded: bool = false
	for plate: DigPlate in plates:
		if plate.box.grow(3.0).has_point(at):
			if not plate.ready:
				return false
			grounded = grounded or plate.role == DigPlate.Role.GROUND
	return grounded


func is_idle() -> bool:
	if _busy or _relay or not _queue.is_empty():
		return false
	for region: Dictionary in _stale:
		if ready_at(region["at"]):
			return false
	return true


func pending_at(at: Vector3) -> bool:
	# 只等附近地形和碰撞同步，其他島嶼的預載不必擋操作。
	var reach: float = 2.0 * DigShape.reach(DigShape.TOP_LEVEL)
	if _working_at.distance_squared_to(at) < reach * reach:
		return true
	for region: Dictionary in _stale:
		if (region["at"] as Vector3).distance_squared_to(at) < reach * reach:
			return true
	return false


func _prepare(plate: DigPlate) -> void:
	_busy = true
	_preparing = plate
	plate.fetch()
	await _in_thread(plate.sort_out)
	if plate.role == DigPlate.Role.BODY and is_instance_valid(plate.node):
		await _parcel(plate)
	plate.ready = true
	_preparing = null
	_relay = _relay or plate.role == DigPlate.Role.GREEN and not _laid.is_empty()
	_busy = false


func _parcel(plate: DigPlate) -> void:
	var old: StaticBody3D = plate.node
	var body := StaticBody3D.new()
	_pending_body = body
	body.collision_layer = old.collision_layer
	body.collision_mask = old.collision_mask
	body.transform = old.transform
	var sets: Dictionary[Vector2i, PackedVector3Array] = {}
	await _in_thread(func() -> void:
		for key: Vector2i in plate.chunk_keys():
			sets[key] = plate.chunk_faces(key))
	var warm := StaticBody3D.new()
	warm.collision_layer = 0
	warm.collision_mask = 0
	warm.position = Vector3(0.0, -4000.0, 0.0)
	add_child(warm)
	var made: int = 0
	for key: Vector2i in sets:
		var faces := ConcavePolygonShape3D.new()
		faces.backface_collision = true
		faces.set_faces(sets[key])
		var shape := CollisionShape3D.new()
		shape.shape = faces
		body.add_child(shape)
		plate.shapes[key] = shape
		var trial := CollisionShape3D.new()
		trial.shape = faces
		warm.add_child(trial)
		made += 1
		if made % WARM_PER_FRAME == 0:
			await get_tree().process_frame
			for child: Node in warm.get_children():
				child.free()
	await get_tree().physics_frame
	var title: String = old.name
	var home: Node = old.get_parent()
	home.add_child(body)
	_pending_body = null
	old.name = title + "_whole"
	body.name = title
	old.queue_free()
	plate.node = body
	warm.queue_free()


func _in_thread(what: Callable) -> void:
	var task: int = WorkerThreadPool.add_task(what)
	_tasks.append(task)
	while task in _tasks and not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	if task in _tasks:
		_tasks.erase(task)
		WorkerThreadPool.wait_for_task_completion(task)


func _exit_tree() -> void:
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	if is_instance_valid(_pending_body):
		_pending_body.free()
		_pending_body = null


func find(at: Vector3, margin: float = 0.0) -> int:
	var best: int = -1
	var near: float = INF
	for i: int in pits.size():
		var pit: Vector3 = pits[i]["at"]
		var gap: float = Vector2(pit.x - at.x, pit.z - at.z).length()
		if absf(pit.y - at.y) < DigShape.BAND + 0.4 and gap < DigShape.RADII[int(pits[i]["level"])] + margin and gap < near:
			near = gap
			best = i
	return best


func drop_at(at: Vector3) -> float:
	return DigShape.new(pits).fall(at.x, at.y + 0.7, at.z) if not pits.is_empty() else 0.0


static func seed_at(at: Vector3) -> int:
	return absi(hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0)))) % 100000


func open(at: Vector3, kind: String) -> int:
	pits.append({"at": at, "level": 0, "seed": seed_at(at), "kind": kind, "water": 0.0})
	return pits.size() - 1


func set_level(index: int, level: int) -> void:
	var pit: Dictionary = pits[index]
	var at: Vector3 = pit["at"]
	var reach: float = DigShape.reach(maxi(level, int(pit["level"])))
	pit["level"] = level
	if level <= 0:
		pits.remove_at(index)
		for pool: Rainwater in _puddles:
			for member: Dictionary in pool.bed.members:
				if (member["at"] as Vector3).is_equal_approx(at):
					pool.share_out()
					break
	_stale.append({"at": at, "reach": reach})


func replace_all(rows: Array[Dictionary]) -> void:
	for puddle: Rainwater in _puddles:
		puddle.queue_free()
	_puddles.clear()
	for pit: Dictionary in pits:
		_stale.append({"at": pit["at"], "reach": DigShape.reach(DigShape.TOP_LEVEL)})
	pits = rows
	for pit: Dictionary in pits:
		_stale.append({"at": pit["at"], "reach": DigShape.reach(DigShape.TOP_LEVEL)})


func _revise(at: Vector3, reach: float) -> void:
	_busy = true
	_working_at = at
	var near: Array[Dictionary] = []
	for pit: Dictionary in pits:
		var gap: Vector3 = (pit["at"] as Vector3) - at
		if int(pit["level"]) > 0 and Vector2(gap.x, gap.z).length() < reach + DigShape.reach(DigShape.TOP_LEVEL) + 24.0 and absf(gap.y) < 12.0:
			near.append(pit.duplicate())
	var shape := DigShape.new(near)
	var touched: Array[DigPlate] = []
	var ground: Array[DigPlate] = []
	var beds: Array[Rainwater.Bed] = _beds_at(at, reach)
	for plate: DigPlate in plates:
		if plate.ready and plate.role == DigPlate.Role.GROUND:
			ground.append(plate)
		if plate.ready and is_instance_valid(plate.node) and plate.role != DigPlate.Role.THING and plate.role != DigPlate.Role.WATER and plate.box.grow(3.0).has_point(at):
			touched.append(plate)
	var spent: Array[float] = [0.0]
	await _in_thread(func() -> void:
		var from: int = Time.get_ticks_usec()
		for plate: DigPlate in touched:
			plate.work(shape, at, reach)
		for bed: Rainwater.Bed in beds:
			bed.collect(ground)
		spent[0] = (Time.get_ticks_usec() - from) / 1000.0)
	last_work_ms = spent[0]
	last_apply_ms = 0.0
	for role: DigPlate.Role in [DigPlate.Role.GROUND, DigPlate.Role.BODY, DigPlate.Role.GREEN]:
		for plate: DigPlate in touched:
			if plate.role != role or not is_instance_valid(plate.node):
				continue
			if role == DigPlate.Role.GREEN:
				if not plate.index_changed:
					continue
				await get_tree().process_frame
			var start: int = Time.get_ticks_usec()
			_apply(plate)
			_log_time(DigPlate.Role.keys()[role], start)
	var last: int = Time.get_ticks_usec()
	_tuck(shape, at, reach)
	_log_time("CROWD", last)
	for bed: Rainwater.Bed in beds:
		if _unsettled(bed):
			continue
		if bed.volumes.is_empty() or bed.volumes[-1] <= Rainwater.DRY:
			continue
		var puddle := Rainwater.new()
		add_child(puddle)
		puddle.configure(bed, _water_paint)
		_puddles.append(puddle)
	_working_at = Vector3.INF
	_busy = false
	settled_at = at
	settled.emit()


func _beds_at(at: Vector3, reach: float) -> Array[Rainwater.Bed]:
	# 只重建這一鏟會碰到的蓄水區。相接的坑共用液面，填斷時拆回各自的水量。
	var nearby: Dictionary[Vector3, Dictionary] = {}
	for pit: Dictionary in pits:
		if (pit["at"] as Vector3).is_equal_approx(at):
			nearby[at] = pit
	var frontier: Array = nearby.values()
	while not frontier.is_empty():
		var from: Dictionary = frontier.pop_back()
		for pit: Dictionary in pits:
			if int(pit["level"]) > 0 and not nearby.has(pit["at"]) and _joined(from, pit):
				nearby[pit["at"]] = pit
				frontier.append(pit)
	for pool: Rainwater in _puddles.duplicate():
		if pool.bed.center.distance_to(at) > pool.bed.reach + reach:
			continue
		var remaining: bool = false
		for pit: Dictionary in pool.bed.members:
			if int(pit["level"]) > 0:
				nearby[pit["at"]] = pit
				remaining = true
		if remaining:
			pool.share_out()
		_puddles.erase(pool)
		pool.visible = false
		if pool.is_in_group(WaterBody.GROUP):
			pool.remove_from_group(WaterBody.GROUP)
		pool.queue_free()
	var beds: Array[Rainwater.Bed] = []
	while not nearby.is_empty():
		var bed := Rainwater.Bed.new()
		var first: Vector3 = nearby.keys()[0]
		bed.members.append(nearby[first])
		nearby.erase(first)
		var index: int = 0
		while index < bed.members.size():
			var member: Dictionary = bed.members[index]
			for point: Vector3 in nearby.keys():
				if _joined(member, nearby[point]):
					bed.members.append(nearby[point])
					nearby.erase(point)
			index += 1
		beds.append(bed)
	return beds


func _joined(a: Dictionary, b: Dictionary) -> bool:
	var gap: Vector3 = (b["at"] as Vector3) - (a["at"] as Vector3)
	var angle: float = atan2(gap.z, gap.x)
	return absf(gap.y) <= DigShape.BAND and Vector2(gap.x, gap.z).length() < DigShape.rim_at(a, angle) + DigShape.rim_at(b, angle + PI)


func _unsettled(bed: Rainwater.Bed) -> bool:
	for pit: Dictionary in bed.members:
		for region: Dictionary in _stale:
			if (region["at"] as Vector3).is_equal_approx(pit["at"]):
				return true
	return false


func advance_water(seconds: float, raining: bool) -> bool:
	_water_paint.set_shader_parameter("raining", raining)
	_paint.set_shader_parameter("raining", raining)
	var changed: bool = false
	for pool: Rainwater in _puddles:
		if pool.advance(seconds, raining):
			changed = true
	return changed


func _log_time(what: String, from: int) -> void:
	var spent: float = (Time.get_ticks_usec() - from) / 1000.0
	apply_ms[what] = maxf(float(apply_ms.get(what, 0.0)), spent)
	last_apply_ms = maxf(last_apply_ms, spent)


func _apply(plate: DigPlate) -> void:
	if plate.role == DigPlate.Role.BODY:
		for key: Vector2i in plate.next_faces:
			(plate.shapes[key].shape as ConcavePolygonShape3D).set_faces(plate.next_faces[key])
		return
	var view := plate.node as MeshInstance3D
	if plate.index_changed:
		view.mesh = plate.rest_mesh(view.mesh)
	for key: Vector2i in plate.next_patches:
		var piece: DigPlate.Piece = plate.next_patches[key]
		if not plate.patches.has(key):
			var made := MeshInstance3D.new()
			made.name = "Pit_%d_%d" % [key.x, key.y]
			made.material_override = _paint
			made.custom_aabb = view.custom_aabb
			made.visibility_range_end = view.visibility_range_end
			made.visibility_range_end_margin = view.visibility_range_end_margin
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			view.add_child(made)
			plate.patches[key] = made
		var patch: MeshInstance3D = plate.patches[key]
		if piece.points.is_empty():
			patch.mesh = null
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piece.points
		arrays[Mesh.ARRAY_NORMAL] = piece.normals
		arrays[Mesh.ARRAY_COLOR] = piece.colors
		arrays[Mesh.ARRAY_TEX_UV] = piece.uvs
		arrays[Mesh.ARRAY_TEX_UV2] = piece.soils
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		patch.mesh = mesh


func _crowds() -> Array[MultiMeshInstance3D]:
	if not _fields.is_empty():
		return _fields
	var found: Array[MultiMeshInstance3D] = []
	var scenery: Node = world.get_parent().get_node_or_null("Scenery")
	for holder: Node in ([scenery, world] if scenery != null else [world]):
		for title: String in CROWDS:
			var home: Node = holder.get_node_or_null(title)
			if home != null:
				for view: Node in home.find_children("*", "MultiMeshInstance3D", true, false):
					found.append(view)
	_fields = found
	return found


func _tuck(shape: DigShape, at: Vector3, reach: float) -> void:
	for i: int in range(_tucked.size() - 1, -1, -1):
		var row: Dictionary = _tucked[i]
		var field: MultiMesh = row["field"]
		if (row["at"] as Vector3).distance_to(at) < reach + 2.0 and not shape.inside(row["at"], 0.3):
			field.set_instance_transform(row["index"], row["pose"])
			_tucked.remove_at(i)
	if shape.size() == 0:
		return
	for view: MultiMeshInstance3D in _crowds():
		if view.get_parent() is Grove or not (view.global_transform * view.get_aabb()).grow(1.0).has_point(at):
			continue
		var field: MultiMesh = view.multimesh
		for i: int in field.instance_count:
			var pose: Transform3D = field.get_instance_transform(i)
			var spot: Vector3 = view.global_transform * pose.origin
			if spot.distance_squared_to(at) < reach * reach * 1.5 and pose.basis.x.length_squared() > 0.0001 and shape.inside(spot, 0.3):
				_tucked.append({"field": field, "index": i, "pose": pose, "at": spot})
				field.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), pose.origin))


func tall_crowd(at: Vector3, reach: float) -> bool:
	for view: MultiMeshInstance3D in _crowds():
		var field: MultiMesh = view.multimesh
		if field.mesh == null or not (view.global_transform * view.get_aabb()).grow(1.0).has_point(at):
			continue
		var high: float = field.mesh.get_aabb().size.y
		for i: int in field.instance_count:
			var pose: Transform3D = field.get_instance_transform(i)
			var spot: Vector3 = view.global_transform * pose.origin
			if high * pose.basis.get_scale().y > 1.3 and absf(spot.y - at.y) < 1.5 and Vector2(spot.x - at.x, spot.z - at.z).length() < reach:
				return true
	return false


func cover_at(at: Vector3) -> Dictionary:
	for plate: DigPlate in plates:
		if plate.ready and plate.role == DigPlate.Role.GROUND and plate.box.grow(1.0).has_point(at):
			var found: Dictionary = plate.cover_at(at)
			if not found.is_empty():
				return found
	return {}


func meets(role: DigPlate.Role, at: Vector3, reach: float, low: float, high: float) -> bool:
	for plate: DigPlate in plates:
		if plate.ready and plate.role == role and plate.box.grow(reach + 3.0).has_point(at) and plate.touches_disc(at, reach, low, high):
			return true
	return false


func is_ground_body(node: Object) -> bool:
	for plate: DigPlate in plates:
		if plate.role == DigPlate.Role.BODY and plate.node == node:
			return true
	return false
