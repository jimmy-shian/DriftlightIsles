class_name LeafFall
extends Node3D

const SPOTS: String = "res://assets/models/motion/leaf_spots.json"
const COUNT: int = 72
const REACH: float = 42.0
const REST: float = 4.0
const GREENS: Array[Color] = [Color("9ba57e"), Color("c5c591"), Color("cec189"), Color("8c997a")]
const PINKS: Array[Color] = [Color("e8bec2"), Color("f8d6dc"), Color("dfadb0")]

var wind: float = 0.75

var _spots: Array[Array] = []
var _near: Array[int] = []
var _leaves: MultiMesh
var _at: PackedVector3Array = PackedVector3Array()
var _floor: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _drop: PackedFloat32Array = PackedFloat32Array()
var _landed: PackedFloat32Array = PackedFloat32Array()
var _alive: PackedByteArray = PackedByteArray()
var _search: float = 0.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 31
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPOTS))
	if not data is Dictionary:
		push_error("missing leaf spots")
		set_physics_process(false)
		return
	for spot: Array in data["spots"]:
		_spots.append(spot)
	_leaves = SoftMaterials.crowd(leaf_mesh(), COUNT)
	for i: int in COUNT:
		_at.append(Vector3.ZERO)
		_floor.append(0.0)
		_age.append(_random.randf() * 10.0)
		_drop.append(0.0)
		_landed.append(0.0)
		_alive.append(0)
		_leaves.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
		_leaves.set_instance_color(i, Color.WHITE)
		_leaves.set_instance_custom_data(i, GREENS[0])
	var view := MultiMeshInstance3D.new()
	view.multimesh = _leaves
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.custom_aabb = AABB(Vector3.ONE * -900.0, Vector3.ONE * 1800.0)
	add_child(view)


func falling_count() -> int:
	return _alive.count(1)


func _physics_process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	_search -= delta
	if _search <= 0.0:
		_search = 0.7
		_near.clear()
		for i: int in _spots.size():
			var spot: Array = _spots[i]
			if camera.global_position.distance_to(Vector3(spot[0], spot[1], spot[2])) < REACH:
				_near.append(i)
	var quota: int = mini(COUNT, _near.size() * 7)
	for i: int in COUNT:
		if _alive[i] == 0:
			if i < quota and _random.randf() < delta * 0.5 * wind:
				_release(i)
			continue
		_age[i] += delta
		var size: float = 1.0
		var at: Vector3 = _at[i]
		if at.y > _floor[i]:
			var t: float = _age[i]
			at.x += (0.55 * wind + sin(t * 1.9 + i) * 0.55) * delta
			at.z += (0.32 * wind + cos(t * 1.5 + i * 1.7) * 0.45) * delta
			var fallen: float = at.y - _drop[i] * (0.75 + 0.45 * sin(t * 2.6 + i)) * delta
			if fallen <= _floor[i] or (Engine.get_physics_frames() + i) % 30 == 0:
				_measure(i, at)
			at.y = maxf(fallen, minf(_floor[i], at.y + 0.5))
			_at[i] = at
			_leaves.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(sin(t * 2.1 + i) * 0.9, t * 0.9 + i, cos(t * 1.7 + i) * 0.7)), at))
			continue
		_landed[i] += delta
		if _landed[i] >= REST:
			_alive[i] = 0
			size = 0.001
		elif _landed[i] > REST - 1.0:
			size = REST - _landed[i]
		_leaves.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * maxf(size, 0.001)), at))


func _measure(i: int, at: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 20.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_floor[i] = at.y
		_landed[i] = REST - 1.0
	else:
		_floor[i] = (hit["position"] as Vector3).y + 0.05


func _release(i: int) -> void:
	var spot: Array = _spots[_near[_random.randi() % _near.size()]]
	var turn: float = _random.randf() * TAU
	var out: float = float(spot[3]) * _random.randf_range(0.35, 1.0)
	_at[i] = Vector3(float(spot[0]) + cos(turn) * out, float(spot[1]) - 0.3, float(spot[2]) + sin(turn) * out)
	_floor[i] = float(spot[4]) + 0.05
	var query := PhysicsRayQueryParameters3D.create(_at[i] + Vector3(1.4, 0.0, 0.8) * wind, _at[i] + Vector3(1.4, -14.0, 0.8) * wind, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_floor[i] = (hit["position"] as Vector3).y + 0.05
	_age[i] = _random.randf() * 10.0
	_drop[i] = _random.randf_range(0.55, 0.95)
	_landed[i] = 0.0
	_alive[i] = 1
	# 重用的葉片從新枝頭開始，避免由前次落點飛回。
	_leaves.set_instance_transform(i, Transform3D(Basis.IDENTITY, _at[i]))
	_leaves.reset_instance_physics_interpolation(i)
	var tones: Array[Color] = PINKS if bool(spot[5]) else GREENS
	_leaves.set_instance_custom_data(i, tones[_random.randi() % tones.size()])


static func leaf_mesh(tone: Color = Color.TRANSPARENT) -> ArrayMesh:
	var rim: Array[Vector3] = [Vector3(0.0, 0.0, -0.10), Vector3(0.045, 0.012, -0.05), Vector3(0.055, 0.016, 0.01), Vector3(0.032, 0.01, 0.065), Vector3(0.0, 0.0, 0.09), Vector3(-0.032, 0.01, 0.065), Vector3(-0.055, 0.016, 0.01), Vector3(-0.045, 0.012, -0.05)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rim.size():
		for corner: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % rim.size()]]:
			tool.set_normal(Vector3.UP.rotated(Vector3.RIGHT, 1.08) if tone.a > 0.0 else Vector3.UP)
			tool.set_uv(Vector2(corner.x / 0.11 + 0.5, corner.z / 0.20 + 0.5))
			tool.add_vertex(corner.rotated(Vector3.RIGHT, 1.08) * 1.3 if tone.a > 0.0 else corner)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/leaf.gdshader")
	material.set_shader_parameter("leaf_tone", tone)
	material.set_shader_parameter("paper", preload("res://assets/textures/paint_wash.png"))
	ShaderFeed.watch(material)
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, material)
	return mesh
