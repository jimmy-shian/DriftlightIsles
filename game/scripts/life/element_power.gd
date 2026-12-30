class_name ElementPower
extends Node3D

const ICE_RADIUS: float = 1.6
const ICE_LIMIT: int = 6
const ICE_SECONDS: float = 90.0
const MELT_SECONDS: float = 12.0
const FORM_SECONDS: float = 0.5
const ICE_DEPTH: float = 0.6
const ICE_LIFT: float = 0.12
const ICE_THICK: float = 0.34
const ICE_APART: float = 1.2
const BURN_RADIUS: float = 2.0
const BURN_HIGH: float = 2.0
const BURN_GAP: float = 1.5
const BURN_SECONDS: float = 2.6
const GONE_SECONDS: float = 600.0
const GROW_SECONDS: float = 120.0
const BURN_TOTAL: float = BURN_SECONDS + GONE_SECONDS + GROW_SECONDS
const FIRE_LIMIT: int = 3
const FUEL: Array[String] = ["meadow", "fern", "reed", "plume", "starbloom"]
const HIDDEN: float = 0.002
const TUCKED: float = 0.0005
const SINK: float = 1.5
const MATCH: float = 0.02
const TICK: float = 0.05
const SLOW: float = 1.0
const DRY_CHECKS: int = 10
const MAX_AWAY: float = 30.0 * 86400.0


class Ice:
	var at: Vector3 = Vector3.ZERO
	var left: float = 0.0
	var born: float = 0.0
	var dry: int = 0
	var body: StaticBody3D
	var shape: CylinderShape3D
	var view: MeshInstance3D
	var extra: Dictionary = {}


class Burnt:
	var kind: String = ""
	var x: float = 0.0
	var z: float = 0.0
	var left: float = 0.0
	var drop: float = 0.0
	var crowd: MultiMesh
	var index: int = -1
	var pose: Transform3D = Transform3D.IDENTITY
	var shown: float = -1.0
	var held: bool = false
	var extra: Dictionary = {}


var player: Player
var build: BuildSystem
var flora: Flora: set = bind_flora

var _ice: Array[Ice] = []
var _burnt: Array[Burnt] = []
var _fires: Array[Dictionary] = []
var _odd_ice: Array = []
var _odd_burnt: Array = []
var _raw: Dictionary = {}
var _lead: float = 0.0
var _beat: float = 0.0
var _slow: float = 0.0
var _unlinked: bool = false
var _ice_mesh: ArrayMesh
var _ice_skin: Material
var _flame: QuadMesh


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY


func bind_flora(found: Flora) -> void:
	if found == flora:
		return
	for row: Burnt in _burnt:
		row.crowd = null
		row.index = -1
		row.shown = -1.0
	flora = found
	_unlinked = not _burnt.is_empty()


func relink() -> void:
	_unlinked = not _burnt.is_empty()


func holds(crowd: MultiMesh, index: int) -> bool:
	return _burnt.any(func(row: Burnt) -> bool: return row.crowd == crowd and row.index == index)


func ice_count() -> int:
	return _ice.size()


func burnt_count() -> int:
	return _burnt.size()


func freeze_reason(at: Vector3) -> String:
	return str(_look_water(at)["reason"])


func freeze(at: Vector3) -> bool:
	var found: Dictionary = _look_water(at)
	if str(found["reason"]) != "":
		return false
	var one: Ice = _add_ice(found["at"], ICE_SECONDS + _lead)
	one.view.scale = Vector3(0.2, 1.0, 0.2)
	return true


func burn_reason(at: Vector3) -> String:
	return str(_look_fuel(at)["reason"])


func burn(at: Vector3) -> bool:
	var found: Dictionary = _look_fuel(at)
	if str(found["reason"]) != "":
		return false
	var points := PackedVector3Array()
	for row: Burnt in found["rows"]:
		row.left = BURN_TOTAL + _lead
		row.drop = _drop_under(row.pose.origin)
		_burnt.append(row)
		points.append(row.pose.origin - at + Vector3.UP * 0.15)
		points.append(row.pose.origin - at + Vector3.UP * 0.4)
	_light(at, points)
	return true


func advance(seconds: float) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		return
	var step: float = maxf(minf(seconds, MAX_AWAY), _lead)
	_lead = 0.0
	for one: Ice in _ice:
		one.left -= step
	for row: Burnt in _burnt:
		row.left = maxf(row.left - step, 0.0)
	_melt()


func export_state() -> Dictionary:
	var sheets: Array = []
	for one: Ice in _ice:
		var row: Dictionary = one.extra.duplicate(true)
		row.merge({"x": one.at.x, "y": one.at.y, "z": one.at.z, "left": maxf(one.left - _lead, 0.0)}, true)
		sheets.append(row)
	sheets.append_array(_odd_ice.duplicate(true))
	var ashes: Array = []
	for one: Burnt in _burnt:
		var row: Dictionary = one.extra.duplicate(true)
		row.merge({"kind": one.kind, "x": one.x, "z": one.z, "drop": one.drop, "left": maxf(one.left - _lead, 0.0)}, true)
		ashes.append(row)
	ashes.append_array(_odd_burnt.duplicate(true))
	var state: Dictionary = _raw.duplicate(true)
	state["ice"] = sheets
	state["burnt"] = ashes
	return state


func import_state(data: Variant) -> void:
	_clear()
	_raw = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	var sheets: Variant = _raw.get("ice")
	var ashes: Variant = _raw.get("burnt")
	_raw.erase("ice")
	_raw.erase("burnt")
	if sheets is Array:
		for item: Variant in sheets:
			_read_ice(item)
	var seen: Dictionary = {}
	if ashes is Array:
		for item: Variant in ashes:
			_read_burnt(item, seen)
	_unlinked = not _burnt.is_empty()


func _read_ice(item: Variant) -> void:
	var row: Dictionary = item if item is Dictionary else {}
	var at := Vector3(Garden.number(row.get("x"), INF), Garden.number(row.get("y"), INF), Garden.number(row.get("z"), INF))
	var left: float = minf(Garden.number(row.get("left"), 0.0), ICE_SECONDS)
	if not at.is_finite():
		_odd_ice.append(row.duplicate(true) if item is Dictionary else item)
	elif left > 0.0 and _ice.size() < ICE_LIMIT:
		var one: Ice = _add_ice(at, left)
		one.born = FORM_SECONDS
		one.extra = row.duplicate(true)


func _read_burnt(item: Variant, seen: Dictionary) -> void:
	var row: Dictionary = item if item is Dictionary else {}
	var x: float = Garden.number(row.get("x"), INF)
	var z: float = Garden.number(row.get("z"), INF)
	if not is_finite(x) or not is_finite(z) or not row.get("kind") is String or row["kind"] not in FUEL:
		_odd_burnt.append(row.duplicate(true) if item is Dictionary else item)
		return
	var key: String = "%s:%.2f:%.2f" % [row["kind"], x, z]
	if seen.has(key):
		return
	seen[key] = true
	var one := Burnt.new()
	one.kind = row["kind"]
	one.x = x
	one.z = z
	one.left = clampf(Garden.number(row.get("left"), 0.0), 0.0, BURN_TOTAL)
	one.drop = clampf(Garden.number(row.get("drop"), 0.0), 0.0, 1.0)
	one.extra = row.duplicate(true)
	_burnt.append(one)


func _clear() -> void:
	for one: Ice in _ice:
		one.body.queue_free()
	for row: Burnt in _burnt:
		if row.crowd != null and _size_now(row) >= TUCKED:
			row.crowd.set_instance_transform(row.index, row.pose)
			if is_instance_valid(flora):
				flora.size_shade(row.pose.origin.x, row.pose.origin.z, 1.0)
	for fire: Dictionary in _fires:
		(fire["node"] as Node).queue_free()
	_ice.clear()
	_burnt.clear()
	_fires.clear()
	_odd_ice.clear()
	_odd_burnt.clear()
	_lead = 0.0
	_beat = 0.0
	_unlinked = false


func _look_water(at: Vector3) -> Dictionary:
	if not at.is_finite() or not is_inside_tree():
		return {"reason": "這裡沒有水面"}
	var water: WaterBody = null
	for lower: float in [0.0, 1.4, 2.8]:
		water = WaterBody.find(get_tree(), at + Vector3.DOWN * lower)
		if water != null:
			break
	if water == null:
		return {"reason": "這裡沒有水面"}
	var spot := Vector3(at.x, water.level_at(at), at.z)
	for one: Ice in _ice:
		if one.at.distance_to(spot) < ICE_APART:
			return {"reason": "這裡已經結冰了"}
	if _ice.size() >= ICE_LIMIT:
		return {"reason": "冰面已經夠多了，等舊的融化吧"}
	if water.depth_at(spot) < ICE_DEPTH:
		return {"reason": "這裡的水太淺了"}
	if player != null and player.is_inside_tree():
		var gap: Vector3 = player.global_position - spot
		if Vector2(gap.x, gap.z).length() < ICE_RADIUS + 0.5 and gap.y < ICE_LIFT - 0.04 and gap.y > -8.0:
			return {"reason": "先離開這片水面，再請牠結冰"}
	if Garden.covered(Garden.soles(build, spot, Garden.SOLE_REACH), spot, ICE_RADIUS + 0.1, 4.0, 2.0):
		return {"reason": "離建物太近了，換個水面吧"}
	return {"reason": "", "at": spot}


func _look_fuel(at: Vector3) -> Dictionary:
	if not at.is_finite() or not is_inside_tree() or not _flora_ready():
		return {"reason": "這裡沒有可以燒的花草"}
	if _fires.size() >= FIRE_LIMIT:
		return {"reason": "先等這邊的火光安靜下來"}
	if _unlinked:
		_link_all()
	var taken: Dictionary = {}
	for row: Burnt in _burnt:
		if row.crowd != null:
			taken[[row.crowd, row.index]] = true
	var spots: Array[Dictionary] = Garden.soles(build, at, BURN_RADIUS + BURN_GAP + Garden.SOLE_REACH)
	var rows: Array[Burnt] = []
	var spared: bool = false
	for patch: Flora.Patch in flora.patches:
		if not patch.box.grow(BURN_RADIUS).has_point(at):
			continue
		var kind: String = _kind_of(patch)
		if kind == "":
			continue
		for i: int in patch.crowd.instance_count:
			var pose: Transform3D = patch.crowd.get_instance_transform(i)
			var gap: Vector3 = pose.origin - at
			if Vector2(gap.x, gap.z).length() > BURN_RADIUS or absf(gap.y) > BURN_HIGH or pose.basis.y.length() < 0.05 or taken.has([patch.crowd, i]):
				continue
			if Garden.covered(spots, pose.origin, BURN_GAP, 4.0, 4.0):
				spared = true
				continue
			var row := Burnt.new()
			row.kind = kind
			row.x = pose.origin.x
			row.z = pose.origin.z
			row.crowd = patch.crowd
			row.index = i
			row.pose = pose
			rows.append(row)
	if rows.is_empty():
		return {"reason": "離建物太近了，先放過這些花草" if spared else "這裡沒有可以燒的花草"}
	return {"reason": "", "rows": rows}


func _flora_ready() -> bool:
	return is_instance_valid(flora) and not flora.patches.is_empty()


func _kind_of(patch: Flora.Patch) -> String:
	var skin: Material = patch.crowd.mesh.surface_get_material(0)
	for kind: String in FUEL:
		if flora.book.has(kind) and flora.skin(kind) == skin:
			return kind
	return ""


func _link_all() -> void:
	_unlinked = false
	var waiting: Dictionary = {}
	for row: Burnt in _burnt:
		if row.crowd == null:
			if not waiting.has(row.kind):
				waiting[row.kind] = []
			waiting[row.kind].append(row)
	for patch: Flora.Patch in flora.patches:
		var kind: String = _kind_of(patch)
		for row: Burnt in waiting.get(kind, []):
			if row.crowd != null or row.x < patch.box.position.x or row.x > patch.box.end.x or row.z < patch.box.position.z or row.z > patch.box.end.z:
				continue
			for i: int in patch.crowd.instance_count:
				var pose: Transform3D = patch.crowd.get_instance_transform(i)
				if absf(pose.origin.x - row.x) < MATCH and absf(pose.origin.z - row.z) < MATCH:
					row.crowd = patch.crowd
					row.index = i
					row.pose = pose if pose.basis.y.length() > 0.05 else _pose_from_book(row, pose)
					break


func _pose_from_book(row: Burnt, fallback: Transform3D) -> Transform3D:
	for spot: Array in flora.spots(row.kind):
		if absf(float(spot[0]) - row.x) < MATCH and absf(float(spot[2]) - row.z) < MATCH:
			return Transform3D(Basis(Vector3.UP, float(spot[3])).scaled(Vector3.ONE * float(spot[4])), Vector3(spot[0], spot[1], spot[2]))
	return Transform3D(Basis.IDENTITY, fallback.origin)


func _process(delta: float) -> void:
	if _ice.is_empty() and _burnt.is_empty() and _fires.is_empty():
		_lead = 0.0
		return
	_lead += delta
	_beat += delta
	if _beat < TICK:
		return
	var step: float = _beat
	_beat = 0.0
	_slow += step
	var slow: bool = _slow >= SLOW
	if slow:
		_slow = 0.0
	if _unlinked and _flora_ready():
		_link_all()
	_melt()
	for one: Ice in _ice:
		_show_ice(one, step, slow)
	for i: int in range(_burnt.size() - 1, -1, -1):
		if _regrow(_burnt[i], slow):
			_burnt.remove_at(i)
	for i: int in range(_fires.size() - 1, -1, -1):
		var fire: Dictionary = _fires[i]
		fire["left"] = float(fire["left"]) - step
		var node: CPUParticles3D = fire["node"]
		var glow: OmniLight3D = fire["glow"]
		var remaining := float(fire["left"])
		glow.light_energy = (3.1 + 0.35 * sin(remaining * 17.0) + 0.22 * sin(remaining * 29.0)) * smoothstep(0.0, node.lifetime, remaining) * smoothstep(0.0, 0.3, BURN_SECONDS + node.lifetime - remaining)
		if float(fire["left"]) < node.lifetime:
			node.emitting = false
		if float(fire["left"]) <= 0.0:
			node.queue_free()
			_fires.remove_at(i)


func _melt() -> void:
	for i: int in range(_ice.size() - 1, -1, -1):
		if _ice[i].left - _lead <= 0.0:
			remove_child(_ice[i].body)
			_ice[i].body.queue_free()
			if build != null:
				build.ground_lost(AABB(_ice[i].at, Vector3.ZERO).grow(ICE_RADIUS))
			_ice.remove_at(i)


func carry_ice(shift: Transform3D, wanted: Callable) -> void:
	for one: Ice in _ice:
		if wanted.call(one.at):
			one.at = shift * one.at
			one.body.position = one.at


func _show_ice(one: Ice, step: float, slow: bool) -> void:
	one.born = minf(one.born + step, FORM_SECONDS)
	if slow:
		one.dry = one.dry + 1 if WaterBody.find(get_tree(), one.at) == null else 0
		if one.dry >= DRY_CHECKS:
			one.left = minf(one.left, MELT_SECONDS + _lead)
	var warm: float = clampf((one.left - _lead) / MELT_SECONDS, 0.0, 1.0)
	var wide: float = lerpf(0.2, 1.0, sqrt(warm))
	var shown: float = wide * lerpf(0.2, 1.0, smoothstep(0.0, 1.0, one.born / FORM_SECONDS))
	shown = maxf(shown * smoothstep(0.0, 1.0, one.left - _lead), 0.01)
	if not is_equal_approx(one.shape.radius, ICE_RADIUS * wide):
		one.shape.radius = ICE_RADIUS * wide
	if not is_equal_approx(one.view.scale.x, shown):
		one.view.scale = Vector3(shown, 1.0, shown)


func _size_now(row: Burnt) -> float:
	return row.crowd.get_instance_transform(row.index).basis.y.length()


func _regrow(row: Burnt, slow: bool) -> bool:
	var left: float = maxf(row.left - _lead, 0.0)
	if row.crowd == null:
		return left <= 0.0 and not _unlinked and _flora_ready()
	if row.held and not slow:
		return false
	var size: float = 0.0
	if left > GONE_SECONDS + GROW_SECONDS:
		size = (left - GONE_SECONDS - GROW_SECONDS) / BURN_SECONDS
	elif left < GROW_SECONDS:
		size = smoothstep(0.0, 1.0, 1.0 - left / GROW_SECONDS)
	if absf(size - row.shown) < 0.004 and left > 0.0:
		return false
	row.held = _size_now(row) < TUCKED
	if row.held:
		return false
	if row.shown <= 0.0 and size > 0.0 and left < GROW_SECONDS and _drop_under(row.pose.origin) > row.drop + 0.3:
		row.held = true
		size = 0.0
	row.shown = size
	flora.size_shade(row.pose.origin.x, row.pose.origin.z, size)
	if left <= 0.0 and not row.held:
		row.crowd.set_instance_transform(row.index, row.pose)
		flora.size_shade(row.pose.origin.x, row.pose.origin.z, 1.0)
		return true
	var pose := row.pose
	pose.basis = pose.basis * maxf(size, HIDDEN)
	if size < 0.02:
		pose.origin.y -= SINK
	row.crowd.set_instance_transform(row.index, pose)
	return false


func _drop_under(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN, BuildSystem.WORLD_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return 1.0 if hit.is_empty() else maxf(at.y - (hit["position"] as Vector3).y, 0.0)


func _add_ice(at: Vector3, left: float) -> Ice:
	if _ice_mesh == null:
		_ice_mesh = _make_ice()
		_ice_skin = SoftMaterials.new(false, 1.2).surface
	var one := Ice.new()
	one.at = at
	one.left = left
	one.body = StaticBody3D.new()
	one.body.name = "Ice"
	one.body.collision_layer = BuildSystem.WORLD_LAYER
	one.body.collision_mask = 0
	one.shape = CylinderShape3D.new()
	one.shape.radius = ICE_RADIUS
	one.shape.height = ICE_THICK
	var collider := CollisionShape3D.new()
	collider.shape = one.shape
	collider.position.y = ICE_LIFT - ICE_THICK * 0.5
	one.body.add_child(collider)
	one.view = MeshInstance3D.new()
	one.view.mesh = _ice_mesh
	one.view.material_override = _ice_skin
	one.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.view.visibility_range_end = 140.0
	one.view.rotation.y = at.x * 1.7 + at.z
	one.body.add_child(one.view)
	one.body.position = at
	add_child(one.body, true)
	_ice.append(one)
	return one


func _make_ice() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = [
		[0.0, ICE_LIFT, "eef7f8"], [0.55, ICE_LIFT, "e2f1f5"], [0.93, ICE_LIFT, "cfe6ee"],
		[1.0, ICE_LIFT - 0.05, "f6fbfb"], [0.94, ICE_LIFT - ICE_THICK, "a9cfdd"],
	]
	var sides: int = 28
	for ring: Array in rings:
		for i: int in sides + 1:
			var angle: float = float(i % sides) / sides * TAU
			var wobble: float = 1.0 + 0.025 * sin(angle * 5.0) + 0.02 * sin(angle * 8.0 + 1.0)
			var reach: float = float(ring[0]) * ICE_RADIUS * wobble
			tool.set_color(Color(str(ring[2])).srgb_to_linear())
			tool.add_vertex(Vector3(cos(angle) * reach, ring[1], sin(angle) * reach))
	for i: int in rings.size() - 1:
		for j: int in sides:
			var a: int = i * (sides + 1) + j
			var b: int = a + sides + 1
			for index: int in ([a + 1, b, b + 1] if i == 0 else [a, b, a + 1, a + 1, b, b + 1]):
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


func _light(at: Vector3, points: PackedVector3Array) -> void:
	if _flame == null:
		_flame = _make_flame()
	var fire := CPUParticles3D.new()
	fire.mesh = _flame
	fire.amount = clampi(points.size() * 4, 12, 48)
	fire.lifetime = 0.7
	fire.local_coords = true
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	fire.emission_points = points
	fire.direction = Vector3.UP
	fire.spread = 22.0
	fire.initial_velocity_min = 0.52
	fire.initial_velocity_max = 1.15
	fire.gravity = Vector3(0.0, 0.5, 0.0)
	fire.scale_amount_min = 0.7
	fire.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.72))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	fire.scale_amount_curve = shrink
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	tint.colors = PackedColorArray([Color(1.0, 1.0, 0.94, 0.96), Color(1.0, 0.9, 0.65, 0.86), Color(1.0, 0.56, 0.31, 0.0)])
	fire.color_ramp = tint
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = at
	var center := Vector3.ZERO
	for point: Vector3 in points:
		center += point
	var glow := OmniLight3D.new()
	glow.position = center / points.size() + Vector3.UP * 0.48
	glow.light_color = Color("ff942e")
	glow.light_energy = 0.0
	glow.omni_range = 3.6
	glow.shadow_enabled = false
	fire.add_child(glow)
	add_child(fire)
	_fires.append({"node": fire, "glow": glow, "left": BURN_SECONDS + fire.lifetime})


func _make_flame() -> QuadMesh:
	var image := Image.create(48, 80, false, Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		var rise := 1.0 - (y + 0.5) / image.get_height()
		var bend := sin(rise * 7.5) * rise * 0.29
		var width := 0.84 * sqrt(1.0 - rise) * smoothstep(0.0, 0.19, rise)
		for x: int in image.get_width():
			var edge := absf((x + 0.5) * 2.0 / image.get_width() - 1.0 - bend)
			var heat := edge / maxf(width, 0.01) + rise * 0.93
			var color := Color("fff7b0").lerp(Color("ffb336"), smoothstep(0.22, 0.72, heat))
			color = color.lerp(Color("fc5129"), smoothstep(0.72, 1.25, heat))
			color.a = (1.0 - smoothstep(width * 0.74, width + 0.12, edge)) * smoothstep(0.0, 0.16, rise) * (1.0 - smoothstep(0.65, 1.0, rise))
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = ImageTexture.create_from_image(image)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 1.36)
	quad.center_offset = Vector3.UP * 0.34
	quad.material = paint
	return quad
