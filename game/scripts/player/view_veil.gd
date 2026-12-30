class_name ViewVeil
extends Node3D

const HEADER: String = "uniform float veil = 1.0;\n"


class Part:
	var view: GeometryInstance3D
	var field: MultiMesh
	var index: int = -1
	var place: Transform3D
	var cast: GeometryInstance3D.ShadowCastingSetting
	var layers: int = 1
	var stand: GeometryInstance3D
	var shade: GeometryInstance3D
	var skins: Array[Material] = []


class Cover:
	var body: Node3D
	var place: Transform3D
	var amount: float = 1.0
	var wanted: bool = false
	var parts: Array[Part] = []
	var canopy: bool = false
	var shell: AABB


@export var near_distance: float = 2.6
@export var check_interval: float = 0.12
@export var cover_limit: int = 6
@export var maximum_size: float = 12.0
@export var least_alpha: float = 0.15
@export var fade_time: float = 0.2
@export var probe_radius: float = 0.35

var passed: Array[RID] = []

var _covers: Dictionary[String, Cover] = {}
var _shaders: Dictionary[Shader, Shader] = {}
var _wait: float = 0.0


func _init() -> void:
	top_level = true
	process_priority = 1000
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func due(delta: float) -> bool:
	_wait -= delta
	if _wait > 0.0:
		return false
	_wait = check_interval
	return true


func count() -> int:
	return _covers.size()


func release() -> void:
	passed.clear()
	for cover: Cover in _covers.values():
		cover.wanted = false


func check(from: Vector3, to: Vector3, clear_distance: float, ignored: RID) -> void:
	var eyes: Array[Vector3] = [from + (to - from).normalized() * clear_distance, to]
	if passed.is_empty() and clear_distance >= near_distance:
		release()
		_check_canopies(eyes)
		return
	release()
	_check_canopies(eyes)
	if from.distance_to(to) < 0.01:
		return
	var hits: Array[Dictionary] = _between(from, to, ignored)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["gap"] < b["gap"])
	var used: int = 0
	for hit: Dictionary in hits:
		if used >= cover_limit:
			return
		var body: CollisionObject3D = hit["collider"]
		var key: String = "%d:%d" % [body.get_instance_id(), int(hit["shape"]) if _is_crowd(body) else 0]
		if body.get_parent() is Grove:
			var worn: Cover = _worn(_shape_place(body, int(hit["shape"])).origin, key)
			if worn != null:
				worn.wanted = true
				if not passed.has(body.get_rid()):
					passed.append(body.get_rid())
				continue
		if not _covers.has(key):
			var cover: Cover = _cover(body, int(hit["shape"]), from.y - 0.9)
			if cover == null:
				continue
			_covers[key] = cover
			_wear(cover)
		if not _covers[key].wanted:
			used += 1
		_covers[key].wanted = true
		if not passed.has(body.get_rid()):
			passed.append(body.get_rid())


func _check_canopies(eyes: Array[Vector3]) -> void:
	for cover: Cover in _covers.values():
		if cover.canopy:
			cover.wanted = _wraps(cover.shell, cover.parts[0].place, eyes)
		elif cover.parts[0].field != null and is_instance_valid(cover.body) and cover.body.get_parent() is Grove and _wraps(cover.parts[0].field.mesh.get_aabb(), cover.parts[0].place, eyes):
			cover.wanted = true
	for grove: Grove in get_tree().get_nodes_in_group("grove"):
		for sector: Grove.Sector in grove.sectors:
			if not sector.box.grow(maximum_size).has_point(eyes[0]):
				continue
			for crop: Grove.Crop in sector.crops:
				if crop.group == "cover" or crop.kind in Grove.LYING or crop.near == null or not crop.near.visible or not crop.near.custom_aabb.grow(1.0).has_point(eyes[0]) and not crop.near.custom_aabb.grow(1.0).has_point(eyes[1]):
					continue
				var shell: AABB = crop.near.multimesh.mesh.get_aabb()
				var spread: float = pow(shell.size.length() * 1.6 + 7.0, 2.0)
				for index: int in _shown(crop.near.multimesh):
					var place: Transform3D = crop.near.multimesh.get_instance_transform(index)
					if place.basis.x == Vector3.ZERO or place.origin.distance_squared_to(eyes[0]) > spread or not _wraps(shell, place, eyes):
						continue
					var worn: Cover = _worn(place.origin, "")
					if worn != null:
						worn.wanted = true
					if worn != null or _covers.size() >= cover_limit * 2:
						continue
					var cover := Cover.new()
					cover.body = grove
					cover.place = grove.global_transform
					cover.canopy = true
					cover.shell = shell
					cover.wanted = true
					cover.parts.append(_part(crop.near, index))
					_covers["canopy:%s" % place.origin] = cover
					_wear(cover)


func _wraps(shell: AABB, place: Transform3D, eyes: Array[Vector3]) -> bool:
	for eye: Vector3 in eyes:
		if _within(shell, place, eye):
			return true
	return false


func _within(shell: AABB, place: Transform3D, eye: Vector3) -> bool:
	if eye.distance_squared_to(place.origin) > maximum_size * maximum_size * 2.0:
		return false
	var own: Vector3 = (place.affine_inverse() * eye - shell.get_center()) / (shell.size * 0.5 + Vector3.ONE * 0.35)
	return own.length_squared() < 1.0


func _worn(at: Vector3, except: String) -> Cover:
	for key: String in _covers:
		var cover: Cover = _covers[key]
		if key == except or cover.parts[0].field == null or not is_instance_valid(cover.body):
			continue
		var origin: Vector3 = cover.parts[0].place.origin
		if cover.body is Grove or cover.body.get_parent() is Grove:
			if absf(origin.x - at.x) < 0.01 and absf(origin.z - at.z) < 0.01:
				return cover
	return null


func _between(from: Vector3, to: Vector3, ignored: RID) -> Array[Dictionary]:
	var line: Vector3 = to - from
	var capsule := CapsuleShape3D.new()
	capsule.radius = probe_radius
	capsule.height = line.length() + probe_radius * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis(Quaternion(Vector3.UP, line.normalized())), (from + to) * 0.5)
	query.collision_mask = 1
	var skipped: Array[RID] = [ignored]
	var seen: Dictionary = {}
	var hits: Array[Dictionary] = []
	for turn: int in cover_limit + 2:
		query.exclude = skipped
		var fresh: bool = false
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 16):
			var body := hit["collider"] as CollisionObject3D
			if body == null:
				continue
			if not _is_crowd(body) and not skipped.has(body.get_rid()):
				skipped.append(body.get_rid())
				fresh = true
			var key: String = "%d:%d" % [body.get_instance_id(), int(hit["shape"])]
			if seen.has(key) or body.is_queued_for_deletion():
				continue
			seen[key] = true
			hit["gap"] = from.distance_squared_to(_shape_place(body, int(hit["shape"])).origin)
			hits.append(hit)
		if not fresh:
			break
	return hits


func _is_crowd(body: CollisionObject3D) -> bool:
	return body.get_parent() is Grove or body.get_parent() is Flora


func _shape_place(body: CollisionObject3D, shape: int) -> Transform3D:
	if shape < 0:
		return body.global_transform
	return body.global_transform * body.shape_owner_get_transform(body.shape_find_owner(shape))


func _cover(body: CollisionObject3D, shape: int, feet: float) -> Cover:
	var parts: Array[Part] = []
	var holder: Node = body.get_parent()
	if body.has_meta("piece"):
		parts = _batched(holder, str(body.get_meta("piece")), body as Node3D)
	elif holder is Grove:
		parts = _tree(holder as Grove, _shape_place(body, shape).origin)
	elif holder is Flora:
		parts = _plant(holder as Flora, _shape_place(body, shape).origin)
	elif not holder is WaterBody:
		parts = _single(body, holder)
	if parts.is_empty():
		return null
	var top: float = -INF
	for part: Part in parts:
		var mesh: Mesh = part.field.mesh if part.field != null else (part.view as MeshInstance3D).mesh
		var box: AABB = part.view.global_transform * part.place * mesh.get_aabb()
		if part.field == null and box.get_longest_axis_size() > maximum_size:
			return null
		top = maxf(top, box.end.y)
	if top < feet:
		return null
	var cover := Cover.new()
	cover.body = body
	cover.place = body.global_transform
	cover.parts = parts
	return cover


func _single(body: Node, holder: Node) -> Array[Part]:
	var parts: Array[Part] = []
	for source: Node in [body, holder]:
		for child: Node in source.get_children():
			var view := child as MeshInstance3D
			if view == null or view.mesh == null or not view.is_visible_in_tree():
				continue
			var part := Part.new()
			part.view = view
			parts.append(part)
		if not parts.is_empty():
			return parts
	return parts


func _batched(holder: Node, piece: String, body: Node3D) -> Array[Part]:
	var parts: Array[Part] = []
	var batches: Variant = holder.get("_batches")
	if not batches is Dictionary:
		return parts
	for batch: String in batches:
		if BuildCut.base(batch.get_slice(";", 0)) != piece:
			continue
		for view: MultiMeshInstance3D in batches[batch]:
			var index: int = _seek(view.multimesh, body.transform)
			if index >= 0:
				parts.append(_part(view, index))
	return parts


func _tree(grove: Grove, at: Vector3) -> Array[Part]:
	var parts: Array[Part] = []
	for sector: Grove.Sector in grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if not Grove.TRUNKS.has(crop.kind):
				continue
			for row: Array in crop.spots:
				if absf(float(row[0]) - at.x) > 0.01 or absf(float(row[2]) - at.z) > 0.01:
					continue
				var index: int = _seek_near(crop.near.multimesh, at)
				if index >= 0:
					parts.append(_part(crop.near, index))
				return parts
	return parts


func _plant(flora: Flora, at: Vector3) -> Array[Part]:
	var parts: Array[Part] = []
	for patch: Flora.Patch in flora.patches:
		if patch.view.visible and patch.box.has_point(at):
			var index: int = _seek_near(patch.crowd, at)
			if index >= 0:
				parts.append(_part(patch.view, index))
				return parts
	return parts


func _part(view: MultiMeshInstance3D, index: int) -> Part:
	var part := Part.new()
	part.view = view
	part.field = view.multimesh
	part.index = index
	part.place = part.field.get_instance_transform(index)
	return part


func _shown(field: MultiMesh) -> int:
	return field.instance_count if field.visible_instance_count < 0 else field.visible_instance_count


func _seek(field: MultiMesh, place: Transform3D) -> int:
	for index: int in _shown(field):
		if field.get_instance_transform(index).is_equal_approx(place):
			return index
	return -1


func _seek_near(field: MultiMesh, at: Vector3) -> int:
	for index: int in _shown(field):
		var origin: Vector3 = field.get_instance_transform(index).origin
		if absf(origin.x - at.x) < 0.01 and absf(origin.z - at.z) < 0.01:
			return index
	return -1


func _wear(cover: Cover) -> void:
	for part: Part in cover.parts:
		part.cast = part.view.cast_shadow
		part.layers = part.view.layers
		if part.field != null and part.field.use_custom_data:
			part.stand = _copy_crowd(part)
			part.skins.append(_skin(_main_material(part.field.mesh)))
			part.stand.material_override = part.skins[0]
		else:
			var view := MeshInstance3D.new()
			view.mesh = part.field.mesh if part.field != null else (part.view as MeshInstance3D).mesh
			for surface: int in view.mesh.get_surface_count():
				var source: Material = view.mesh.surface_get_material(surface)
				if part.field == null:
					source = (part.view as MeshInstance3D).get_active_material(surface)
				part.skins.append(_skin(source))
				view.set_surface_override_material(surface, part.skins[-1])
			part.stand = view
		part.stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.stand.layers = part.layers
		add_child(part.stand)
		part.stand.global_transform = part.view.global_transform * part.place
		if part.field == null:
			if part.cast == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				part.view.layers = 0
			else:
				part.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			continue
		if part.cast != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			part.shade = _copy_crowd(part) if part.field.use_custom_data else MeshInstance3D.new()
			if part.shade is MeshInstance3D:
				(part.shade as MeshInstance3D).mesh = part.field.mesh
			part.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			add_child(part.shade)
			part.shade.global_transform = part.stand.global_transform
		_hide(part)


func _copy_crowd(part: Part) -> MultiMeshInstance3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = part.field.use_colors
	one.use_custom_data = true
	one.mesh = part.field.mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	one.set_instance_custom_data(0, part.field.get_instance_custom_data(part.index))
	if one.use_colors:
		one.set_instance_color(0, part.field.get_instance_color(part.index))
	var view := MultiMeshInstance3D.new()
	view.multimesh = one
	return view


func _main_material(mesh: Mesh) -> Material:
	var best: Material = null
	var most: int = -1
	for surface: int in mesh.get_surface_count():
		var length: int = (mesh as ArrayMesh).surface_get_array_index_len(surface) if mesh is ArrayMesh else 0
		if length > most:
			most = length
			best = mesh.surface_get_material(surface)
	return best


func _skin(source: Material) -> Material:
	if source is ShaderMaterial and (source as ShaderMaterial).shader != null:
		var faded: ShaderMaterial = source.duplicate()
		faded.next_pass = null
		faded.shader = _veiled((source as ShaderMaterial).shader)
		faded.set_shader_parameter("veil", 1.0)
		ShaderFeed.watch(faded)
		return faded
	var plain: BaseMaterial3D = source.duplicate() if source is BaseMaterial3D else StandardMaterial3D.new()
	plain.next_pass = null
	plain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plain.set_meta("alpha", plain.albedo_color.a)
	return plain


func _veiled(source: Shader) -> Shader:
	if _shaders.has(source):
		return _shaders[source]
	var made: Shader = source
	var finder := RegEx.create_from_string("void\\s+fragment\\s*\\(\\s*\\)\\s*\\{")
	var found: RegExMatch = finder.search(source.code)
	if found != null:
		made = Shader.new()
		made.code = source.code.substr(0, found.get_start()) + HEADER + found.get_string() + "\n\tALPHA = veil;" + source.code.substr(found.get_end())
	_shaders[source] = made
	return made


func _is_hidden(part: Part) -> bool:
	if part.index >= part.field.instance_count:
		return false
	var held: Transform3D = part.field.get_instance_transform(part.index)
	return held.basis.x == Vector3.ZERO and held.origin.is_equal_approx(part.place.origin)


func _hide(part: Part) -> void:
	part.field.set_instance_transform(part.index, Transform3D(Basis.from_scale(Vector3.ZERO), part.place.origin))


func _process(delta: float) -> void:
	for key: String in _covers.keys():
		var cover: Cover = _covers[key]
		var gone: bool = not is_instance_valid(cover.body) or not cover.body.is_inside_tree() or not cover.body.global_transform.is_equal_approx(cover.place)
		if not gone:
			for part: Part in cover.parts:
				gone = gone or not is_instance_valid(part.view)
		if not gone:
			cover.amount = move_toward(cover.amount, least_alpha if cover.wanted else 1.0, delta / maxf(fade_time, 0.01))
			gone = not cover.wanted and cover.amount >= 1.0
		if gone:
			_undo(cover)
			_covers.erase(key)
			continue
		for part: Part in cover.parts:
			_tone(part, cover.amount)
			if part.field == null or _is_hidden(part):
				continue
			var index: int = _seek(part.field, part.place)
			if index >= 0:
				part.index = index
				_hide(part)


func _tone(part: Part, amount: float) -> void:
	for skin: Material in part.skins:
		if skin is ShaderMaterial:
			(skin as ShaderMaterial).set_shader_parameter("veil", amount)
		elif skin is BaseMaterial3D:
			(skin as BaseMaterial3D).albedo_color.a = float(skin.get_meta("alpha")) * amount


func _undo(cover: Cover) -> void:
	for part: Part in cover.parts:
		for extra: GeometryInstance3D in [part.stand, part.shade]:
			if is_instance_valid(extra):
				extra.queue_free()
		if part.field != null:
			if _is_hidden(part):
				part.field.set_instance_transform(part.index, part.place)
		elif is_instance_valid(part.view):
			part.view.cast_shadow = part.cast
			part.view.layers = part.layers


func _exit_tree() -> void:
	passed.clear()
	for cover: Cover in _covers.values():
		_undo(cover)
	_covers.clear()
