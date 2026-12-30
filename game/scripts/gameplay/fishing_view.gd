class_name FishingView
extends Node3D

const DIR: String = "res://assets/models/fishing/"
const ROD_GRIP := Vector3(0.34, 0.82, -0.18)
const ROD_TIP := Vector3(0.0, 0.0, -1.6)
const LINE_SEGMENTS: int = 14
const LINE_WIDTH: float = 0.008
const RETURN_TIME: float = 0.48

var fishing: FishingSystem
var player: Player

var _materials: SoftMaterials
var _rod: Node3D
var _bobber: Node3D
var _fish: MeshInstance3D
var _fish_paint: ShaderMaterial
var _fish_meshes: Dictionary[String, ArrayMesh] = {}
var _line: MeshInstance3D
var _line_mesh := ImmediateMesh.new()
var _ripple: MeshInstance3D
var _wash := ShaderMaterial.new()
var _spray: CPUParticles3D
var _wave: float = 0.0
var _strength: float = 0.0
var _returning: bool = false
var _return_from: Vector3
var _return_scale: float = 1.0
var _spray_delay: float = 0.0
var _age: float = 0.0
var _lift: float = 0.35
var _wiggle: float = 0.08
var _clock: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_materials = SoftMaterials.new(false, 1.2)
	_rod = _model("rod")
	_bobber = _model("bobber")
	_fish = MeshInstance3D.new()
	_fish_paint = FishSchool.paint()
	_fish.material_override = _fish_paint
	_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fish)
	var thread := StandardMaterial3D.new()
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	thread.albedo_color = Color("e7dcc3")
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.material_override = thread
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_ripple = MeshInstance3D.new()
	_ripple.mesh = PlaneMesh.new()
	_wash.shader = preload("res://shaders/fishing_ripple.gdshader")
	_wash.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
	_wash.render_priority = 1
	ShaderFeed.watch(_wash)
	_ripple.material_override = _wash
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ripple)
	_make_spray()
	fishing.phase_changed.connect(_on_phase_changed)
	fishing.released.connect(_on_released)
	_on_phase_changed(fishing.phase)


func _make_spray() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.027
	drop.height = 0.082
	drop.radial_segments = 6
	drop.rings = 3
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color("fff5d7")
	drop.material = foam
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.one_shot = true
	_spray.amount = 9
	_spray.mesh = drop
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray.lifetime = 0.48
	_spray.explosiveness = 0.93
	_spray.direction = Vector3.UP
	_spray.spread = 38.0
	_spray.gravity = Vector3.DOWN * 10.0
	_spray.particle_flag_align_y = true
	_spray.scale_amount_min = 0.55
	add_child(_spray)


func _splash(point: Vector3, speed: float) -> void:
	_spray.global_position = point
	_spray.initial_velocity_min = speed * 0.65
	_spray.initial_velocity_max = speed
	_spray.restart()
	_wave = 0.0
	_strength = 1.0


func _model(id: String) -> Node3D:
	var holder := Node3D.new()
	for mesh: ArrayMesh in _materials.load_meshes(DIR + id + ".glb", false):
		var view := MeshInstance3D.new()
		view.mesh = mesh
		if id == "rod":
			var wood := FishSchool.paint()
			wood.set_shader_parameter("rod", true)
			view.material_override = wood
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(view)
	add_child(holder)
	return holder


func _on_phase_changed(phase: FishingSystem.Phase) -> void:
	_age = 0.0
	_returning = false
	var out: bool = phase != FishingSystem.Phase.IDLE
	var game := get_parent() as Gameplay
	if game != null and game.follow != null:
		game.follow.fishing_active = out
	_spray_delay = 0.52
	_bobber.visible = out and phase != FishingSystem.Phase.CAUGHT
	_rod.visible = _bobber.visible
	_line.visible = _bobber.visible
	_ripple.visible = false
	_fish.visible = phase in [FishingSystem.Phase.BITE, FishingSystem.Phase.REELING, FishingSystem.Phase.CAUGHT]
	if _fish.visible and fishing.species.has("id"):
		var id: String = fishing.species["id"]
		if not _fish_meshes.has(id):
			var meshes: Array[ArrayMesh] = _materials.load_meshes(DIR + id + ".glb", false)
			if not meshes.is_empty():
				_fish_meshes[id] = meshes[0]
		_fish.mesh = _fish_meshes.get(id)
	match phase:
		FishingSystem.Phase.CASTING:
			_lift = 1.35
		FishingSystem.Phase.WAITING:
			_splash(fishing.bobber_target, 1.6)
		FishingSystem.Phase.BITE:
			_splash(fishing.bobber_target, 2.5)
		FishingSystem.Phase.CAUGHT:
			_splash(fishing.reel_target, 2.1)


func _on_released() -> void:
	# 轉場或換島時只保留放生結果，不讓魚跨島追趕玩家。
	if player.global_position.distance_to(fishing.bobber_target) > 8.0:
		return
	_returning = true
	_return_from = _fish.global_position
	_return_scale = _fish.global_basis.x.length()
	_fish.visible = true


func _process(delta: float) -> void:
	if fishing.phase == FishingSystem.Phase.IDLE and not _returning:
		return
	_clock += delta
	_age += delta
	if _returning:
		_release_fish(delta)
		return
	var toward: Vector3 = fishing.bobber_target - player.global_position
	var yaw: float = atan2(-toward.x, -toward.z)
	var turn := Basis(Vector3.UP, yaw)
	if fishing.phase == FishingSystem.Phase.CAUGHT:
		_show_catch(turn)
		return
	var grip: Vector3 = player.global_position + turn * ROD_GRIP
	var lift: float = 0.35 + sin(_clock * 2.2) * 0.015
	if fishing.phase == FishingSystem.Phase.CASTING:
		lift = lerpf(1.35, 0.28, smoothstep(0.0, 0.4, fishing.phase_time()))
	elif fishing.phase == FishingSystem.Phase.BITE:
		lift = 0.24 + sin(_age * 16.0) * 0.055
	elif fishing.phase == FishingSystem.Phase.REELING:
		lift = (0.68 if fishing.reeling else 0.42) - fishing.tension * 0.31
	_lift = lerpf(_lift, lift, 1.0 - exp(-delta * 14.0))
	var rod_basis: Basis = turn * Basis(Vector3.RIGHT, _lift)
	_rod.global_transform = Transform3D(rod_basis, grip)
	var tip: Vector3 = grip + rod_basis * ROD_TIP
	var float_at: Vector3 = fishing.bobber_target
	match fishing.phase:
		FishingSystem.Phase.CASTING:
			var amount: float = clampf(fishing.phase_time() / FishingSystem.CAST_TIME, 0.0, 1.0)
			float_at = tip.lerp(fishing.bobber_target, amount) + Vector3.UP * sin(amount * PI) * 1.4
		FishingSystem.Phase.WAITING:
			float_at.y += sin(_clock * 2.2) * 0.025
		FishingSystem.Phase.BITE:
			float_at.y -= 0.05 + sin(_age * 16.0) * 0.045
		FishingSystem.Phase.REELING:
			float_at = fishing.bobber_target.lerp(fishing.reel_target, smoothstep(0.25, 1.0, fishing.progress))
			_wiggle = lerpf(_wiggle, 0.24 if fishing.surging() else 0.08, 1.0 - exp(-delta * 6.0))
			float_at += turn * Vector3(sin(_clock * 7.0) * _wiggle, -0.018, 0.0)
	var tilt: float = -0.18 - 0.72 * fishing.tension if fishing.phase == FishingSystem.Phase.REELING else 0.0
	_bobber.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, tilt), float_at)
	_draw_line(tip, float_at + _bobber.global_basis.y * 0.14)
	if fishing.phase != FishingSystem.Phase.CASTING:
		_draw_ripples(float_at, delta)
	if _fish.visible:
		var splashing: bool = fishing.phase == FishingSystem.Phase.BITE or fishing.surging()
		var kick: float = sin(_clock * 9.0)
		var depth: float = 0.09 + 0.045 * kick if splashing else 0.14
		var at: Vector3 = float_at + turn * Vector3(0.19, -depth, -0.17)
		at.y = fishing.bobber_target.y - depth
		_spray_delay -= delta
		if splashing and _spray_delay <= 0.0 and kick < -0.55:
			_splash(Vector3(at.x, fishing.bobber_target.y, at.z), 1.45)
			_spray_delay = 0.58
		var swim := turn * Basis(Vector3.UP, 2.4 + kick * 0.25) * Basis(Vector3.RIGHT, kick * 0.35)
		_fish.global_transform = Transform3D(swim, at)
		_fish_paint.set_shader_parameter("effort", 1.0 if splashing else 0.3)


func _show_catch(turn: Basis) -> void:
	# 入鏡時先離水，再轉側面讓玩家看清魚鰭和花色。
	var t: float = smoothstep(0.0, 0.4, _age)
	var held := player.global_position + Vector3.UP * 1.72
	var display_scale := 1.45
	var eye: Camera3D = get_viewport().get_camera_3d()
	var facing: Basis = eye.global_basis if eye != null else turn
	var pose := facing * Basis(Vector3.UP, 1.45 + sin(_age * 1.6) * 0.45) * Basis(Vector3.RIGHT, 0.12)
	if eye != null and _fish.mesh != null:
		var screen := get_viewport().get_visible_rect().size
		var depth := clampf(eye.global_position.distance_to(player.global_position) * 0.64, 1.15, 3.25)
		var center := screen * Vector2(0.5, 0.39 + 0.012 * sin(_age * 2.0))
		var span := eye.project_position(center, depth).distance_to(eye.project_position(center + Vector2.RIGHT * minf(screen.x * 0.36, screen.y * 0.48), depth))
		var bounds := _fish.mesh.get_aabb()
		display_scale = span / maxf(bounds.size.length(), 0.01)
		held = eye.project_position(center, depth) - pose * bounds.get_center() * display_scale
	var at := fishing.reel_target.lerp(held, t) + Vector3.UP * sin(t * PI) * 0.22
	_fish.global_transform = Transform3D(pose.scaled(Vector3.ONE * lerpf(1.0, display_scale, t)), at)
	_fish_paint.set_shader_parameter("effort", 1.0 - t)


func _release_fish(delta: float) -> void:
	var t: float = clampf(_age / RETURN_TIME, 0.0, 1.0)
	var end: Vector3 = fishing.bobber_target
	if t < 1.0:
		var at: Vector3 = _return_from.lerp(end, t) + Vector3.UP * sin(PI * t) * 0.75
		var direction: Vector3 = end - _return_from + Vector3.UP * cos(PI * t) * PI * 0.75
		var pose := _fish.global_basis.orthonormalized()
		if Vector2(direction.x, direction.z).length_squared() > 0.0001:
			pose = Basis.looking_at(direction.normalized(), Vector3.UP)
		_fish.global_transform = Transform3D(pose.scaled(Vector3.ONE * lerpf(_return_scale, 1.0, t)), at)
		return
	if _fish.visible:
		_fish.visible = false
		_splash(end, 2.2)
	var fade: float = 1.0 - smoothstep(RETURN_TIME, RETURN_TIME + 0.8, _age)
	_draw_ripples(end, delta, fade)
	_returning = fade > 0.0
	_ripple.visible = _returning


func _draw_line(from: Vector3, to: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var sag: float = minf(0.47, from.distance_to(to) * 0.17)
	if fishing.phase == FishingSystem.Phase.REELING:
		sag *= lerpf(0.91, 0.035, smoothstep(0.0, 0.96, fishing.tension))
	sag = minf(sag, maxf(0.0, from.y - to.y) * 0.25)
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var direction: Vector3 = (to - from).normalized()
	for i: int in LINE_SEGMENTS + 1:
		var amount: float = float(i) / LINE_SEGMENTS
		var at: Vector3 = from.lerp(to, amount) + Vector3.DOWN * (4.0 * amount * (1.0 - amount) * sag)
		var side: Vector3 = direction.cross(camera.global_position - at).normalized() * LINE_WIDTH
		_line_mesh.surface_add_vertex(at + side)
		_line_mesh.surface_add_vertex(at - side)
	_line_mesh.surface_end()


func _draw_ripples(center: Vector3, delta: float, fade: float = 1.0) -> void:
	var strong: bool = fishing.phase == FishingSystem.Phase.BITE or fishing.surging()
	_strength = move_toward(_strength, 1.0 if strong else 0.0, delta * 3.0)
	_wave += delta * lerpf(1.25, 3.6, _strength)
	_wash.set_shader_parameter("phase", _wave)
	_wash.set_shader_parameter("strength", _strength)
	_wash.set_shader_parameter("fade", fade)
	var radius: float = lerpf(0.73, 1.18, _strength)
	_ripple.visible = true
	_ripple.scale = Vector3(radius, 1.0, radius)
	_ripple.global_position = Vector3(center.x, fishing.bobber_target.y + 0.035, center.z)
