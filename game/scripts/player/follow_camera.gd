class_name FollowCamera
extends Node3D

@export var player: Player
@export var comfort: bool = false
@export var sensitivity: float = 1.0
@export var distance: float = 5.5
@export var minimum_distance: float = 3.0
@export var maximum_distance: float = 9.0
@export var pitch: float = -0.2617994
@export var minimum_pitch_degrees: float = -65.0
@export var maximum_pitch_degrees: float = 50.0
@export var target_height: float = 1.2
@export var follow_response: float = 14.0
@export var distance_response: float = 5.0
@export var automatic_turn_delay: float = 0.35
@export var automatic_turn_response: float = 4.5
@export var comfort_turn_response: float = 2.5
@export var automatic_turn_speed: float = 3.5
@export var pitch_follow: float = 0.45
@export var pitch_follow_response: float = 3.0
@export var speed_distance_extension: float = 2.5
@export var base_fov: float = 70.0
@export var speed_fov_extension: float = 6.0
@export var fov_response: float = 4.0
@export var lead_time: float = 0.2
@export var lead_limit: float = 1.6
@export var lead_response: float = 3.5
@export var trauma_decay: float = 1.8
@export var shake_degrees: float = 1.1
@export var shake_speed: float = 17.0
@export var collision_radius: float = 0.25
@export var collision_margin: float = 0.04
@export var hide_visual_distance: float = 1.2
@export var distance_scale: float = 1.0
@export var follow_strength: float = 1.0
@export var fade_blockers: bool = true

var fishing_active: bool = false
var yaw: float = 0.0

var _camera: Camera3D
var _sphere: SphereShape3D
var _manual_idle: float = 0.0
var _pitch_offset: float = 0.0
var _actual_distance: float = 5.5
var _speed_extension: float = 0.0
var _initialized: bool = false
var _snap_tick: int = -1
var _lead: Vector3 = Vector3.ZERO
var _trauma: float = 0.0
var _shake_clock: float = 0.0
var _noise := FastNoiseLite.new()
var _hidden_visual: Node3D
var _visual_was_visible: bool = true
var _veil: ViewVeil
var _last_permitted: float = 0.0


func _ready() -> void:
	process_physics_priority = -10
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sphere = SphereShape3D.new()
	_sphere.radius = maxf(collision_radius, 0.01)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.near = 0.05
	_camera.fov = base_fov
	add_child(_camera)
	_camera.make_current()
	_veil = ViewVeil.new()
	_veil.name = "ViewVeil"
	add_child(_veil)
	_noise.frequency = 1.0
	if is_instance_valid(player):
		player.landed.connect(_on_landed)
		player.wall_impact.connect(_on_landed)
		player.water_splashed.connect(_on_splashed)
		snap()


func _check_veil(target: Vector3, wanted: Vector3) -> void:
	if fade_blockers:
		_veil.check(target, wanted, _safe_distance(target, wanted, false), player.get_rid())
	else:
		_veil.release()


func add_trauma(amount: float) -> void:
	if not comfort:
		_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _on_landed(speed: float) -> void:
	add_trauma(clampf(inverse_lerp(7.5, 16.0, speed), 0.0, 1.0) * 0.45 + (0.25 if speed >= 7.5 else 0.0))


func _on_splashed(_point: Vector3, speed: float) -> void:
	add_trauma(clampf(inverse_lerp(6.0, 16.0, speed), 0.0, 1.0) * 0.5)


func _update_lead(delta: float) -> void:
	var ahead := Vector3.ZERO
	if not comfort:
		ahead = (Vector3(player.velocity.x, player.velocity.y * 0.35, player.velocity.z) * lead_time).limit_length(lead_limit)
	_lead = _lead.lerp(ahead, 1.0 - exp(-lead_response * delta))


func _shake(delta: float) -> Vector3:
	_trauma = 0.0 if comfort else maxf(_trauma - trauma_decay * delta, 0.0)
	if _trauma <= 0.0:
		return Vector3.ZERO
	_shake_clock += delta * shake_speed
	var amount: float = _trauma * _trauma * deg_to_rad(shake_degrees)
	return Vector3(_noise.get_noise_2d(_shake_clock, 0.0), _noise.get_noise_2d(_shake_clock, 40.0), _noise.get_noise_2d(_shake_clock, 80.0) * 0.6) * amount


func _physics_process(_delta: float) -> void:
	if is_instance_valid(player):
		player.camera_yaw = yaw
		player.camera_pitch = pitch


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(_camera):
		_restore_visual()
		return
	if not _initialized:
		snap()
	var look: Vector2 = player.intent.take_look()
	var zoom: float = player.intent.take_zoom()
	look *= sensitivity
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch + look.y, deg_to_rad(minimum_pitch_degrees), deg_to_rad(maximum_pitch_degrees))
	distance = clampf(distance + zoom, minimum_distance, maximum_distance)
	if look.length_squared() > 0.0:
		_manual_idle = 0.0
	else:
		_manual_idle += delta
	if player.state == Player.State.OPEN_WING and _manual_idle >= automatic_turn_delay and player.horizontal_speed() > automatic_turn_speed:
		var desired_yaw: float = atan2(-player.velocity.x, -player.velocity.z)
		yaw = lerp_angle(yaw, desired_yaw, 1.0 - exp(-(comfort_turn_response if comfort else automatic_turn_response) * maxf(follow_strength, 0.0) * delta))
	var followed: float = 0.0 if comfort or player.is_open_hovering() else player.flight_pitch() * pitch_follow * clampf(follow_strength, 0.0, 1.0)
	_pitch_offset = lerpf(_pitch_offset, followed, 1.0 - exp(-pitch_follow_response * delta))
	var interpolated: Transform3D = player.get_global_transform_interpolated()
	var target: Vector3 = (player.global_position if _snap_tick == Engine.get_physics_frames() else interpolated.origin) + Vector3.UP * target_height
	_update_lead(delta)
	global_position = global_position.lerp(target + _lead, 1.0 - exp(-follow_response * delta))
	var speed_factor: float = 0.0
	if not comfort and player.state == Player.State.OPEN_WING:
		speed_factor = clampf(player.horizontal_speed() / maxf(player.thrust_speed, 0.1), 0.0, 1.0)
	var desired_extension: float = speed_factor * clampf(speed_distance_extension, 0.0, 2.5)
	if comfort:
		_speed_extension = 0.0
		_camera.fov = base_fov
	else:
		_speed_extension = lerpf(_speed_extension, desired_extension, 1.0 - exp(-distance_response * delta))
		var desired_fov: float = base_fov + speed_factor * clampf(speed_fov_extension, 0.0, 6.0)
		_camera.fov = lerpf(_camera.fov, desired_fov, 1.0 - exp(-fov_response * delta))
	var offset_direction: Vector3 = _orbit_direction()
	var desired_distance: float = distance * distance_scale + _speed_extension
	var desired_position: Vector3 = global_position + offset_direction * desired_distance
	var due: bool = _veil.due(delta)
	if due:
		_check_veil(target, desired_position)
	var permitted: float = _safe_distance(target, desired_position)
	if not due and fade_blockers and permitted < _last_permitted - 0.2:
		_check_veil(target, desired_position)
		permitted = _safe_distance(target, desired_position)
	_last_permitted = permitted
	if fishing_active:
		var left := Vector3.LEFT.rotated(Vector3.UP, yaw) * minf(0.64, permitted * 0.18)
		var flank := desired_position + left
		var fraction := _safe_distance(target, flank) / maxf(0.001, target.distance_to(flank))
		permitted = minf(permitted, fraction * target.distance_to(desired_position))
	var desired_ray: Vector3 = desired_position - target
	var ray_length: float = desired_ray.length()
	var ray_direction: Vector3 = offset_direction
	if ray_length > 0.0001:
		ray_direction = desired_ray / ray_length
	if permitted < _actual_distance:
		_actual_distance = permitted
	else:
		_actual_distance = lerpf(_actual_distance, permitted, 1.0 - exp(-distance_response * delta))
	_actual_distance = clampf(_actual_distance, 0.0, permitted)
	_camera.global_position = target + ray_direction * _actual_distance
	_camera.global_rotation = Vector3(_view_pitch(), yaw, 0.0) + _shake(delta)
	_update_visibility(_actual_distance)


func snap() -> void:
	if not is_instance_valid(player) or not is_instance_valid(_camera):
		return
	distance = clampf(distance, minimum_distance, maximum_distance)
	pitch = clampf(pitch, deg_to_rad(minimum_pitch_degrees), deg_to_rad(maximum_pitch_degrees))
	yaw = player.global_rotation.y
	if is_instance_valid(player.visual):
		yaw = player.visual.global_rotation.y
	if player.horizontal_speed() > 0.1:
		yaw = atan2(-player.velocity.x, -player.velocity.z)
	player.camera_yaw = yaw
	_manual_idle = 0.0
	_speed_extension = 0.0
	_pitch_offset = 0.0
	_lead = Vector3.ZERO
	_trauma = 0.0
	_snap_tick = Engine.get_physics_frames()
	player.get_global_transform_interpolated()
	var target: Vector3 = player.global_position + Vector3.UP * target_height
	global_position = target
	var direction: Vector3 = _orbit_direction()
	_actual_distance = _safe_distance(target, target + direction * distance * distance_scale)
	_camera.global_position = target + direction * _actual_distance
	_camera.global_rotation = Vector3(pitch, yaw, 0.0)
	_camera.fov = base_fov
	_initialized = true
	_update_visibility(_actual_distance)


func _orbit_direction() -> Vector3:
	return Vector3.BACK.rotated(Vector3.RIGHT, _view_pitch()).rotated(Vector3.UP, yaw)


func _view_pitch() -> float:
	return clampf(pitch + _pitch_offset, deg_to_rad(minimum_pitch_degrees), deg_to_rad(maximum_pitch_degrees))


func _safe_distance(origin: Vector3, destination: Vector3, see_through: bool = true) -> float:
	var motion: Vector3 = destination - origin
	var length: float = motion.length()
	if length <= 0.0001:
		return 0.0
	_sphere.radius = maxf(collision_radius, 0.01)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = maxf(collision_margin, 0.0)
	var excluded: Array[RID] = [player.get_rid()]
	if see_through:
		excluded.append_array(_veil.passed)
	query.exclude = excluded
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return 0.0
	query.motion = motion
	var fractions: PackedFloat32Array = space.cast_motion(query)
	var safe: float = length
	if fractions.size() >= 2:
		safe = length * clampf(fractions[0], 0.0, 1.0)
	if safe < length:
		safe = maxf(safe - collision_margin, 0.0)
	return safe


func _update_visibility(camera_distance: float) -> void:
	if not is_instance_valid(player.visual):
		_restore_visual()
		return
	if camera_distance < hide_visual_distance:
		if _hidden_visual != player.visual:
			_restore_visual()
			_hidden_visual = player.visual
			_visual_was_visible = _hidden_visual.visible
		_hidden_visual.visible = false
	else:
		_restore_visual()


func _restore_visual() -> void:
	if is_instance_valid(_hidden_visual):
		_hidden_visual.visible = _visual_was_visible
	_hidden_visual = null


func _exit_tree() -> void:
	_restore_visual()
