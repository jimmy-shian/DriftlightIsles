class_name FishSchool
extends Node3D

const STEP: float = 1.0 / 15.0
const GROUP: StringName = &"fish_school"
const POND_HEIGHT: float = 0.14
const SKIN: float = 0.25

var player: Player
var count: int = 9
var reach: float = 7.0
var in_pond: bool = false
var belly: float = 0.25
var mesh_path: String = "res://assets/models/fishing/fish_0.glb"

var _swarm: MultiMesh
var _at: PackedVector3Array = PackedVector3Array()
var _velocity: PackedVector3Array = PackedVector3Array()
var _wait: float = 0.0
var _clock: float = 0.0
var _pool: WaterBody


static func paint() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fishing_fish.gdshader")
	material.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	ShaderFeed.watch(material)
	return material


func show_only(amount: int) -> void:
	if _swarm != null:
		_swarm.visible_instance_count = clampi(amount, 0, count)


func _ready() -> void:
	var meshes: Array[ArrayMesh] = SoftMaterials.new(false, 1.2).load_meshes(mesh_path, false)
	if meshes.is_empty():
		return
	add_to_group(GROUP)
	_swarm = MultiMesh.new()
	_swarm.transform_format = MultiMesh.TRANSFORM_3D
	_swarm.mesh = meshes[0]
	_swarm.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.multimesh = _swarm
	view.material_override = paint()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 70.0
	add_child(view)
	var random := RandomNumberGenerator.new()
	random.seed = mesh_path.hash() if in_pond else 7
	var height: float = POND_HEIGHT if in_pond else 0.8
	for i: int in count:
		_at.append(Vector3(random.randf_range(-reach, reach) * 0.6, random.randf_range(-height, height), random.randf_range(-reach, reach) * 0.6))
		_velocity.append(Vector3(random.randf_range(-1.0, 1.0), 0.0, random.randf_range(-1.0, 1.0)).normalized())
	_think(STEP)


func _keep_wet(at: Vector3, next: Vector3) -> Vector3:
	var spot: Vector3 = next
	for attempt: int in 4:
		var place: Vector3 = to_global(spot)
		var deep: float = _pool.depth_at(place)
		if deep > SKIN + belly:
			var top: float = _pool.level_at(place) - global_position.y - SKIN
			spot.y = clampf(spot.y, top + SKIN - deep + belly, top)
			return spot
		spot = [at, Vector3(at.x * 0.8, at.y, at.z * 0.8), Vector3.ZERO, Vector3.ZERO][attempt]
	return Vector3.ZERO


func presence(point: Vector3) -> float:
	var local: Vector3 = to_local(point)
	var density: float = 0.0
	for fish: Vector3 in _at:
		density += 1.0 - smoothstep(2.0, 10.0, fish.distance_to(local))
	return minf(density * 0.2, 1.0)


func _physics_process(delta: float) -> void:
	if _swarm == null:
		return
	_wait += delta
	_clock += delta
	if _wait < STEP:
		return
	_think(_wait)
	_wait = 0.0


func _think(delta: float) -> void:
	var center := Vector3.ZERO
	for point: Vector3 in _at:
		center += point
	center /= maxf(count, 1.0)
	if not in_pond and not is_instance_valid(_pool):
		_pool = WaterBody.find(get_tree(), global_position)
	var threat := Vector3(9999.0, 0.0, 0.0)
	var rush: bool = false
	if player != null:
		threat = player.global_position + Vector3.UP * 0.9 - global_position
		rush = player.velocity.length() > 3.0
	for i: int in count:
		var at: Vector3 = _at[i]
		var steer: Vector3 = (center - at) * 0.25
		steer += Vector3(-at.z, 0.0, at.x).normalized() * 0.5
		for j: int in count:
			var gap: Vector3 = at - _at[j]
			if j != i and gap.length_squared() < 0.8:
				steer += gap.normalized() * 0.9
		var away: Vector3 = at - threat
		if away.length() < 5.0:
			if rush:
				steer += away.normalized() * 6.0
			elif away.length() < 1.4:
				steer += away.normalized() * 2.0
			else:
				steer += (-away).normalized() * 0.35
		if Vector2(at.x, at.z).length() > reach:
			steer -= Vector3(at.x, 0.0, at.z).normalized() * 2.0
		steer.y -= at.y * 0.8
		var velocity: Vector3 = (_velocity[i] + steer * delta).limit_length(3.0 if rush else 1.3)
		var next: Vector3 = at + velocity * delta
		if in_pond:
			var flat := Vector3(next.x, 0.0, next.z)
			if flat.length() > reach:
				var inward: Vector3 = -flat.normalized()
				velocity = velocity.bounce(inward)
				next = -inward * reach + Vector3.UP * next.y
			if absf(next.y) > POND_HEIGHT:
				next.y = clampf(next.y, -POND_HEIGHT, POND_HEIGHT)
				velocity.y *= -0.5
		elif is_instance_valid(_pool):
			var held: Vector3 = _keep_wet(at, next)
			if not held.is_equal_approx(next):
				velocity = (held - at) / maxf(delta, 0.001)
				velocity = velocity.limit_length(1.0) - Vector3(at.x, 0.0, at.z).normalized() * 0.3
				next = held
		_velocity[i] = velocity
		_at[i] = next
		var heading: float = atan2(-velocity.x, -velocity.z) + sin(_clock * 7.0 + i * 2.39) * 0.043
		var slope: float = atan2(velocity.y, Vector2(velocity.x, velocity.z).length())
		var aim := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, clampf(slope, -0.38, 0.38))
		var size: float = 0.95 + 0.08 * (i % 4) if in_pond else 0.8 + 0.06 * (i % 4)
		_swarm.set_instance_transform(i, Transform3D(aim.scaled(Vector3.ONE * size), _at[i]))
