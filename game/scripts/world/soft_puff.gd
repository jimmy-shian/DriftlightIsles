class_name SoftPuff
extends Node3D

var _emitter: CPUParticles3D


func _ready() -> void:
	top_level = true
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.78), Color(1, 1, 1, 0.29), Color(1, 1, 1, 0.0)])
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 64
	dot.height = 64
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = dot
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	quad.material = paint
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1.0, 0.2))
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 1.0])
	tint.colors = PackedColorArray([Color(0.96, 0.91, 0.82, 0.8), Color(0.96, 0.91, 0.82, 0.0)])
	_emitter = CPUParticles3D.new()
	_emitter.mesh = quad
	_emitter.emitting = false
	_emitter.one_shot = true
	_emitter.amount = 18
	_emitter.lifetime = 0.8
	_emitter.explosiveness = 0.92
	_emitter.local_coords = false
	_emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_emitter.emission_sphere_radius = 0.3
	_emitter.direction = Vector3.UP
	_emitter.spread = 85.0
	_emitter.initial_velocity_min = 0.6
	_emitter.initial_velocity_max = 1.8
	_emitter.gravity = Vector3(0, -0.8, 0)
	_emitter.damping_min = 1.0
	_emitter.damping_max = 2.0
	_emitter.scale_amount_curve = shrink
	_emitter.color_ramp = tint
	_emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_emitter)


func burst(at: Vector3) -> void:
	global_position = at
	_emitter.restart()
	_emitter.emitting = true
