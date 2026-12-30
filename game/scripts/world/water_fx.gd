class_name WaterFx
extends Node3D

var follow: Node3D

var _sprays: Array[CPUParticles3D] = []
var _spray_index := 0
var _bubbles: CPUParticles3D
var _rings: Array[MeshInstance3D] = []
var _ring_age: PackedFloat32Array = PackedFloat32Array([9.0, 9.0, 9.0, 9.0])
var _ring_delay: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _next: int = 0
var _wake: float = 0.0


func _ready() -> void:
	for i in 3:
		var _drops := _particles(18, 0.06, Color(0.94, 0.93, 0.87, 0.83))
		_drops.one_shot = true
		_drops.explosiveness = 0.9
		_drops.lifetime = 0.65
		_drops.direction = Vector3.UP
		_drops.spread = 42.0
		_drops.gravity = Vector3(0.0, -12.0, 0.0)
		_sprays.append(_drops)
	_bubbles = _particles(20, 0.045, Color(0.85, 0.96, 1.0, 0.55))
	_bubbles.lifetime = 1.6
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 20.0
	_bubbles.gravity = Vector3(0.0, 0.5, 0.0)
	_bubbles.initial_velocity_min = 0.2
	_bubbles.initial_velocity_max = 0.7
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 0.45
	for i: int in 4:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		torus.rings = 40
		torus.ring_segments = 6
		ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.94, 0.91, 0.87, 0.0)
		ring.material_override = material
		ring.visible = false
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)


func _particles(amount: int, size: float, color: Color) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	mesh.material = material
	particles.mesh = mesh
	particles.amount = amount
	particles.local_coords = false
	particles.emitting = false
	add_child(particles)
	return particles


func splash(point: Vector3, speed: float) -> void:
	var _drops := _sprays[_spray_index]
	_spray_index = (_spray_index + 1) % _sprays.size()
	_drops.global_position = point
	_drops.initial_velocity_min = clampf(speed * 0.2, 1.0, 3.0)
	_drops.initial_velocity_max = clampf(speed * 0.45, 2.0, 5.5)
	_drops.restart()
	_ring(point, 0.0)
	_ring(point, 0.18)


func ripple(point: Vector3) -> void:
	_ring(point, 0.0)


func _ring(point: Vector3, delay: float) -> void:
	var ring: MeshInstance3D = _rings[_next]
	ring.global_position = point + Vector3.UP * 0.07
	_ring_age[_next] = 0.0
	_ring_delay[_next] = delay
	_next = (_next + 1) % _rings.size()


func _process(delta: float) -> void:
	for i: int in _rings.size():
		if _ring_delay[i] > 0.0:
			_ring_delay[i] -= delta
			continue
		_ring_age[i] += delta
		var t: float = _ring_age[i] / 1.1
		var ring: MeshInstance3D = _rings[i]
		ring.visible = t < 1.0
		if ring.visible:
			ring.scale = Vector3(1.0, 0.25, 1.0) * lerpf(0.4, 2.2, 1.0 - (1.0 - t) * (1.0 - t))
			(ring.material_override as StandardMaterial3D).albedo_color.a = 0.72 * (1.0 - smoothstep(0.04, 1.0, t))
	var player := follow as Player
	if player == null:
		return
	_bubbles.global_position = player.global_position + Vector3.UP * 0.9
	_bubbles.emitting = player.state == Player.State.DIVE
	if player.state == Player.State.SWIM and player.horizontal_speed() > 0.8 and player.water != null:
		_wake -= delta
		if _wake <= 0.0:
			_wake = 0.38
			ripple(Vector3(player.global_position.x, player.water.level_at(player.global_position), player.global_position.z))
