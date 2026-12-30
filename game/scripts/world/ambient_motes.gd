class_name AmbientMotes
extends Node3D
var _warm: float = 0.0

const _TEXTURE_SIZE: int = 64
const _PETAL_AMOUNT: int = 24
const _MOTE_AMOUNT: int = 24

var target: Node3D = null

var _petals: CPUParticles3D = null
var _motes: CPUParticles3D = null
var _soft_texture: ImageTexture = null


func _ready() -> void:
	_ensure_emitters()
	_sync_target()


func _process(delta: float) -> void:
	_sync_target()
	var game := get_parent() as Gameplay
	if game == null or game.sky == null:
		return
	var sky := game.sky
	_petals.visible = not sky.underwater and not sky.is_roofed()
	var bright := sky.phase() in ["dusk", "night"] and not sky.underwater
	_warm = move_toward(_warm, 1.0 if bright else 0.0, delta * 0.45)
	_motes.color = Color(1.0, 1.0, 1.0, lerpf(0.23, 0.96, _warm) * (0.48 if sky.weather == "rain" else 1.0))


func _sync_target() -> void:
	if target != null and is_instance_valid(target) and is_inside_tree() and target.is_inside_tree():
		global_position = target.global_position


func _ensure_emitters() -> void:
	if _petals != null:
		return
	_soft_texture = _create_soft_circle_texture()
	_petals = _build_petal_emitter(_soft_texture)
	_motes = _build_mote_emitter(_soft_texture)
	add_child(_petals)
	add_child(_motes)


func _create_soft_circle_image() -> Image:
	var img: Image = Image.create_empty(_TEXTURE_SIZE, _TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var center: float = float(_TEXTURE_SIZE - 1) * 0.5
	var radius: float = center - 1.0
	for y: int in range(_TEXTURE_SIZE):
		var dy: float = (float(y) - center) / radius
		for x: int in range(_TEXTURE_SIZE):
			var dx: float = (float(x) - center) / radius
			var dist: float = sqrt(dx * dx + dy * dy)
			var alpha: float = 0.0
			if dist < 1.0:
				var t: float = clampf(1.0 - dist, 0.0, 1.0)
				var smooth: float = t * t * (3.0 - 2.0 * t)
				alpha = pow(smooth, 1.4)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return img


func _create_soft_circle_texture() -> ImageTexture:
	return ImageTexture.create_from_image(_create_soft_circle_image())


func _build_material(tex: ImageTexture) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _build_gradient(peak: Color) -> Gradient:
	var grad: Gradient = Gradient.new()
	var fade: Color = Color(peak.r, peak.g, peak.b, 0.0)
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
	grad.colors = PackedColorArray([fade, peak, peak, fade])
	return grad


func _build_petal_emitter(tex: ImageTexture) -> CPUParticles3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.20, 0.14)
	quad.material = _build_material(tex)

	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = "AmbientPetals"
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	p.amount = _PETAL_AMOUNT
	p.lifetime = 6.5
	p.preprocess = 2.0
	p.randomness = 0.45
	p.local_coords = false
	p.mesh = quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(10.0, 4.5, 10.0)
	p.direction = Vector3(0.45, -0.35, 0.20)
	p.spread = 45.0
	p.gravity = Vector3(0.0, -0.16, 0.0)
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.62
	p.damping_min = 0.08
	p.damping_max = 0.22
	p.scale_amount_min = 0.75
	p.scale_amount_max = 1.35
	p.color_ramp = _build_gradient(Color(0.976, 0.816, 0.776, 0.74))
	return p


func _build_mote_emitter(tex: ImageTexture) -> CPUParticles3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.21, 0.21)
	quad.material = _build_material(tex)

	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = "AmbientLightMotes"
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	p.amount = _MOTE_AMOUNT
	p.lifetime = 5.5
	p.preprocess = 2.0
	p.randomness = 0.40
	p.local_coords = false
	p.mesh = quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9.0, 4.0, 9.0)
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 180.0
	p.gravity = Vector3(0.0, 0.05, 0.0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.28
	p.damping_min = 0.10
	p.damping_max = 0.25
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.25
	p.color_ramp = _build_gradient(Color(1.0, 0.88, 0.62, 0.94))
	return p
