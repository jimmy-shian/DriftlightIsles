class_name Player
extends CharacterBody3D

signal state_changed(state: State)
signal water_splashed(point: Vector3, speed: float)
signal flapped
signal landed(speed: float)
signal wall_impact(speed: float)
signal stranded_changed(stage: Stranded)
signal stuck_changed(stuck: bool)
signal ledge_grabbed(point: Vector3)
signal sky_edge_changed(near: bool)

enum Stranded { NONE, CAUGHT, FLYING }
enum State { GROUND, JUMP, CLOSED_MOVE, CLOSED_HOVER, OPEN_WING, SWIM, DIVE }

@export var visual: Node3D
@export var walk_speed: float = 2.8
@export var run_speed: float = 5.4
@export var walk_input_threshold: float = 0.5
@export var ground_acceleration: float = 24.0
@export var ground_deceleration: float = 18.0
@export var air_acceleration: float = 5.0
@export var jump_height: float = 1.5
@export var gravity: float = 14.0
@export var max_fall_speed: float = 18.0
@export var void_fall_time: float = 1.2
@export var void_probe: float = 40.0
@export var void_drop: float = 8.0
@export var caught_input_delay: float = 1.5
@export var safe_record_interval: float = 0.4
@export var safe_edge_reach: float = 1.2
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var closed_speed: float = 4.5
@export var climb_speed: float = 5.5
@export var descend_speed: float = 4.0
@export var closed_acceleration: float = 12.0
@export var hover_deceleration_time: float = 0.5
@export var hover_spring: float = 16.0
@export var hover_damping: float = 8.0
@export var hover_return_speed: float = 3.0
@export var takeoff_speed: float = 2.5
@export var takeoff_acceleration: float = 12.0
@export var takeoff_protection_time: float = 0.25
@export var thrust_speed: float = 16.0
@export var flight_velocity_response: float = 9.0
@export var turn_radius: float = 7.5
@export var maximum_turn_rate: float = 2.1
@export var climb_pitch_limit_degrees: float = 40.0
@export var dive_pitch_limit_degrees: float = 65.0
@export var invert_pitch: bool = false
@export var thrust_acceleration: float = 16.0
@export var pitch_speed_change: float = 5.0
@export var coast_speed_per_second: float = 9.0
@export var coast_minimum_time: float = 0.35
@export var coast_maximum_time: float = 1.8
@export var drift_speed: float = 2.5
@export var steer_curve: float = 1.4
@export var flap_minimum_speed: float = 6.0
@export var wall_flight_speed: float = 5.0
@export var maximum_flight_speed: float = 20.0
@export var minimum_turn_rate: float = 1.2
@export var flap_speed: float = 2.0
@export var flap_lift: float = 3.0
@export var flap_duration: float = 0.68
@export var closed_flap_rise: float = 0.95
@export var closed_flap_duration: float = 0.5
@export var steep_landing_retention: float = 0.35
@export var maximum_brake_time: float = 0.7
@export var swim_speed: float = 3.5
@export var dive_speed: float = 4.5
@export var ascend_speed: float = 4.0
@export var water_acceleration: float = 9.0
@export var float_depth: float = 0.85
@export var swim_entry_depth: float = 1.1
@export var dive_minimum_depth: float = 1.5
@export var wade_depth: float = 0.8
@export var fast_entry_speed: float = 5.0
@export var leap_speed: float = 8.0
@export var water_lock_time: float = 0.25
@export var wade_speed_factor: float = 0.8
@export var pitch_response: float = 6.0
@export var landing_angle_degrees: float = 25.0
@export var landing_horizontal_retention: float = 0.85
@export var wall_deceleration: float = 8.0
@export var wall_alignment_response: float = 5.0
@export var soft_floor: float = -60.0
@export var soft_floor_clearance: float = 4.0
@export var rescue_speed: float = 4.5
@export var rescue_acceleration: float = 18.0
@export var world_radius: float = 520.0
@export var boundary_spring: float = 0.6
@export var boundary_damping: float = 2.0
@export var boundary_max_acceleration: float = 20.0
@export var boundary_buffer: float = 12.0
@export var sky_soft: float = 220.0
@export var sky_limit: float = 300.0
@export var sky_rise: float = 14.0
@export var sky_sink: float = 4.0
@export var sky_response: float = 12.0
@export var ledge_minimum: float = 1.4
@export var ledge_maximum: float = 2.6
@export var ledge_reach: float = 1.25
@export var ledge_flatness: float = 0.88
@export var ledge_support: float = 0.25
@export var ledge_speed: float = 5.0
@export var stuck_time: float = 1.5
@export var stuck_drift: float = 0.35
@export var stuck_probe: float = 0.6
@export var step_height: float = 0.35
@export var step_clearance: float = 0.01
@export var step_probe: float = 0.42
@export var snap_length: float = 0.35
@export var floor_angle_degrees: float = 48.0
@export var bank_angle_degrees: float = 56.0
@export var bank_grace_time: float = 3.0
@export var input_deadzone: float = 0.02
@export var visual_turn_response: float = 10.0
@export var visual_bank_degrees: float = 28.0
@export var hover_visual_amplitude: float = 0.045
@export var hover_visual_frequency: float = 0.35

var intent: PlayerIntent = PlayerIntent.new()
var state: State = State.GROUND
var camera_yaw: float = 0.0
var camera_pitch: float = 0.0
var water: WaterBody
var safe_point: Vector3 = Vector3.INF
var sky_open: bool = false
var is_stuck: bool = false
var at_sky_edge: bool = false

var _fall_elapsed: float = 0.0
var _bank_remaining: float = 0.0
var _safe_wait: float = 0.0
var stranded: Stranded = Stranded.NONE
var _caught_wait: float = 0.0

var _impact_delay := 0.0
var _coyote_remaining: float = 0.0
var _jump_buffer_remaining: float = 0.0
var _takeoff_remaining: float = 0.0
var _braking: bool = false
var _brake_elapsed: float = 0.0
var _brake_velocity: Vector3 = Vector3.ZERO
var _hover_anchor: Vector3 = Vector3.ZERO
var _hover_seen: Vector3 = Vector3.ZERO
var _flight_heading: float = 0.0
var _flight_pitch: float = 0.0
var _flight_speed: float = 0.0
var _coasting: bool = false
var _coast_elapsed: float = 0.0
var _coast_from: float = 0.0
var _holding: bool = false
var _boundary_time: float = 0.0
var _rescuing: bool = false
var _step_remaining: float = 0.0
var _visual_origin: Vector3 = Vector3.ZERO
var _visual_clock: float = 0.0
var _brake_duration: float = 0.5
var _flap_elapsed: float = -1.0
var _flap_base: float = 0.0
var _water_lock: float = 0.0
var _stroke: float = 0.0
var _sky_cap: float = INF
var _climbing: bool = false
var _climb_from: Vector3 = Vector3.ZERO
var _climb_to: Vector3 = Vector3.ZERO
var _climb_seen: Vector3 = Vector3.ZERO
var _climb_yaw: float = 0.0
var _climb_elapsed: float = 0.0
var _stuck_elapsed: float = 0.0
var _stuck_effort: float = 0.0
var _stuck_anchor: Vector3 = Vector3.INF


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	up_direction = Vector3.UP
	floor_snap_length = snap_length
	floor_max_angle = deg_to_rad(floor_angle_degrees)
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_block_on_wall = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if is_instance_valid(visual):
		_visual_origin = visual.position


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var move_input: Vector2 = intent.move.limit_length(1.0)
	if move_input.length() < input_deadzone:
		move_input = Vector2.ZERO
	var climb_input: float = clampf(intent.climb, -1.0, 1.0)
	if absf(climb_input) < input_deadzone:
		climb_input = 0.0
	var jump_requested: bool = intent.take_jump()
	var takeoff_requested: bool = intent.take_takeoff()
	var toggle_requested: bool = intent.take_toggle_wing()
	var flap_requested: bool = intent.take_flap()
	if stranded == Stranded.CAUGHT:
		_caught_wait = maxf(_caught_wait - delta, 0.0)
		var steering: bool = move_input != Vector2.ZERO or climb_input != 0.0 or intent.thrust
		if not steering:
			_caught_wait = 0.0
		if toggle_requested or flap_requested or (steering and _caught_wait <= 0.0):
			_set_stranded(Stranded.FLYING)
		else:
			move_input = Vector2.ZERO
			climb_input = 0.0
	_water_lock = maxf(_water_lock - delta, 0.0)
	_stroke = move_toward(_stroke, 0.0, delta * 4.0)
	_jump_buffer_remaining = maxf(_jump_buffer_remaining - delta, 0.0)
	_coyote_remaining = maxf(_coyote_remaining - delta, 0.0)
	_takeoff_remaining = maxf(_takeoff_remaining - delta, 0.0)
	if jump_requested:
		_jump_buffer_remaining = jump_buffer_time
	if state == State.GROUND and is_on_floor():
		_coyote_remaining = coyote_time
	if takeoff_requested and (state == State.GROUND or state == State.JUMP):
		_begin_takeoff()
	if flap_requested and is_flying() and _flap_elapsed < 0.0:
		_begin_flap()
	if _flap_elapsed >= 0.0:
		_flap_elapsed += delta
		if _flap_elapsed >= (flap_duration if state == State.OPEN_WING else closed_flap_duration) or not is_flying():
			_flap_elapsed = -1.0
	_update_water(move_input, jump_requested, takeoff_requested)
	_bank_remaining = bank_grace_time if in_water() or wading_depth() > 0.0 else maxf(_bank_remaining - delta, 0.0)
	floor_max_angle = deg_to_rad(bank_angle_degrees if _bank_remaining > 0.0 else floor_angle_degrees)
	if toggle_requested and is_flying():
		if state == State.OPEN_WING:
			_enter_closed()
		else:
			_enter_open()
	if global_position.y < soft_floor:
		if not _rescuing:
			if state == State.JUMP:
				_set_stranded(Stranded.CAUGHT)
			_enter_closed()
		_rescuing = true
	if _rescuing and global_position.y >= soft_floor + soft_floor_clearance:
		_rescuing = false
		_braking = false
	if _rescuing and state == State.OPEN_WING:
		_enter_closed()
	if (state == State.CLOSED_HOVER or _holding) and global_position.distance_to(_hover_seen) > 0.1:
		_hover_anchor = global_position
		_hover_seen = global_position
	if _climbing and global_position.distance_to(_climb_seen) > 0.5:
		velocity = Vector3.ZERO
		_climbing = false
	if state != State.JUMP:
		_climbing = false
	if not _climbing and not is_flying() and _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0:
		_grab_ledge(move_input)
	if _climbing:
		_update_climb(delta, move_input)
		_reset_stuck()
		_update_visual(delta, move_input)
		return
	match state:
		State.GROUND, State.JUMP:
			_update_ground(delta, move_input)
		State.CLOSED_MOVE, State.CLOSED_HOVER:
			_update_closed(delta, move_input, climb_input)
		State.OPEN_WING:
			_update_open(delta, move_input)
		State.SWIM:
			_update_swim(delta, move_input)
		State.DIVE:
			_update_dive(delta, move_input, climb_input)
	_apply_boundary(delta)
	_apply_ceiling(delta)
	if _rescuing:
		velocity.y = move_toward(velocity.y, rescue_speed, rescue_acceleration * delta)
	var incoming_velocity: Vector3 = velocity
	var incoming_state: State = state
	if state == State.GROUND and (is_on_floor() or _step_remaining > 0.0) and velocity.y <= 0.0:
		_try_step(delta)
	floor_snap_length = 0.0 if is_flying() else snap_length
	move_and_slide()
	_hover_seen = global_position
	_impact_delay = maxf(0.0, _impact_delay - delta)
	if is_on_wall() and _impact_delay == 0.0:
		var impact := -incoming_velocity.dot(get_wall_normal())
		if impact >= 7.5:
			wall_impact.emit(impact)
			_impact_delay = 0.25
	_resolve_contacts(delta, incoming_state, incoming_velocity, climb_input)
	if state == State.GROUND and incoming_state != State.GROUND and incoming_state != State.SWIM and incoming_state != State.DIVE:
		landed.emit(maxf(-incoming_velocity.y, 0.0))
	_watch_fall(delta)
	_watch_stuck(delta, move_input != Vector2.ZERO or climb_input != 0.0 or intent.thrust, jump_requested or takeoff_requested or flap_requested)
	_update_visual(delta, move_input)


func clear_stranded() -> void:
	_fall_elapsed = 0.0
	_climbing = false
	_reset_stuck()
	_set_stranded(Stranded.NONE)


func _set_stranded(stage: Stranded) -> void:
	if stranded == stage:
		return
	stranded = stage
	if stage == Stranded.CAUGHT:
		_caught_wait = caught_input_delay
	stranded_changed.emit(stage)


func _ground_below(from: Vector3, reach: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, collision_mask)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _near_floor() -> bool:
	var hit: Dictionary = _ground_below(global_position + Vector3.UP * 0.1, step_height + 0.1)
	return not hit.is_empty() and (hit["normal"] as Vector3).y >= cos(floor_max_angle)


func _is_safe_footing() -> bool:
	if get_floor_normal().y < 0.9 or WaterBody.find(get_tree(), global_position) != null:
		return false
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		if _ground_below(global_position + side * safe_edge_reach + Vector3.UP, 2.0).is_empty():
			return false
	return true


func _watch_fall(delta: float) -> void:
	if stranded != Stranded.NONE and (state == State.GROUND or in_water()):
		_set_stranded(Stranded.NONE)
	if state == State.GROUND:
		_fall_elapsed = 0.0
		_safe_wait -= delta
		if _safe_wait <= 0.0 and is_on_floor():
			_safe_wait = safe_record_interval
			if _is_safe_footing():
				safe_point = global_position
		return
	if state != State.JUMP or velocity.y >= 0.0:
		_fall_elapsed = 0.0
		return
	_fall_elapsed += delta
	var lost: bool = global_position.y < soft_floor
	if not lost:
		if _fall_elapsed < void_fall_time or (safe_point.is_finite() and safe_point.y - global_position.y < void_drop) or not _ground_below(global_position, void_probe).is_empty():
			return
	_fall_elapsed = 0.0
	_set_stranded(Stranded.CAUGHT)
	_enter_closed()


func _update_ground(delta: float, move_input: Vector2) -> void:
	var direction: Vector3 = _camera_direction(move_input)
	var amount: float = move_input.length()
	var desired_speed: float = _ground_input_speed(amount)
	if wading_depth() > 0.15:
		desired_speed *= wade_speed_factor
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var jumping: bool = _jump_buffer_remaining > 0.0 and _coyote_remaining > 0.0
	if state == State.GROUND and not (jumping and amount == 0.0):
		var acceleration: float = ground_acceleration if amount > 0.0 else ground_deceleration
		var current: Vector3 = water.wade_flow(global_position) if water != null else Vector3.ZERO
		horizontal = horizontal.move_toward(direction * desired_speed + current, acceleration * delta)
	elif amount > 0.0:
		horizontal = horizontal.move_toward(direction * desired_speed, air_acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if jumping:
		_step_remaining = 0.0
		velocity.y = sqrt(2.0 * maxf(gravity, 0.0) * maxf(jump_height, 0.0))
		_jump_buffer_remaining = 0.0
		_coyote_remaining = 0.0
		_set_state(State.JUMP)
	elif _step_remaining > 0.0 and horizontal.length() > 0.5:
		_step_remaining -= horizontal.length() * delta
		velocity.y = 0.0
	else:
		_step_remaining = 0.0
		velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)


func _update_closed(delta: float, move_input: Vector2, climb_input: float) -> void:
	if _rescuing:
		_set_state(State.CLOSED_MOVE)
		_braking = false
		var rescue_horizontal: Vector3 = _camera_direction(move_input) * closed_speed * move_input.length()
		velocity.x = move_toward(velocity.x, rescue_horizontal.x, closed_acceleration * delta)
		velocity.z = move_toward(velocity.z, rescue_horizontal.z, closed_acceleration * delta)
		return
	if _takeoff_remaining > 0.0:
		_set_state(State.CLOSED_MOVE)
		_braking = false
		var launch_horizontal: Vector3 = _camera_direction(move_input) * closed_speed * move_input.length()
		velocity.x = move_toward(velocity.x, launch_horizontal.x, closed_acceleration * delta)
		velocity.z = move_toward(velocity.z, launch_horizontal.z, closed_acceleration * delta)
		velocity.y = move_toward(velocity.y, maxf(takeoff_speed, climb_input * climb_speed), takeoff_acceleration * delta)
		return
	if move_input != Vector2.ZERO or climb_input != 0.0 or _flap_elapsed >= 0.0:
		_set_state(State.CLOSED_MOVE)
		_braking = false
		var target: Vector3 = _camera_direction(move_input) * closed_speed * move_input.length()
		target.y = climb_input * (climb_speed if climb_input > 0.0 else descend_speed)
		if _flap_elapsed >= 0.0 and climb_input >= 0.0:
			var peak: float = closed_flap_rise * PI / (2.0 * closed_flap_duration)
			var lift: float = peak * sin(PI * clampf(_flap_elapsed / closed_flap_duration, 0.0, 1.0))
			_flap_base = move_toward(_flap_base, target.y, closed_acceleration * 2.0 * delta)
			velocity.y = _flap_base + lift
			var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3(target.x, 0.0, target.z), closed_acceleration * delta)
			velocity.x = flat.x
			velocity.z = flat.z
			return
		velocity = velocity.move_toward(target, closed_acceleration * delta)
		return
	if state == State.CLOSED_HOVER:
		_hold_anchor(delta)
		return
	if not _braking:
		_braking = true
		_brake_elapsed = 0.0
		_brake_velocity = velocity
		_brake_duration = clampf(velocity.length() / 14.0, hover_deceleration_time, maximum_brake_time)
	_brake_elapsed += delta
	var duration: float = maxf(_brake_duration, 0.001)
	var fraction: float = clampf(_brake_elapsed / duration, 0.0, 1.0)
	var eased: float = fraction * fraction * (3.0 - 2.0 * fraction)
	velocity = _brake_velocity * (1.0 - eased)
	if fraction >= 1.0:
		velocity = Vector3.ZERO
		_hover_anchor = global_position
		_braking = false
		_set_state(State.CLOSED_HOVER)


func _hold_anchor(delta: float) -> void:
	var offset: Vector3 = _hover_anchor - global_position
	velocity += (offset * hover_spring - velocity * hover_damping) * delta
	velocity = velocity.limit_length(hover_return_speed)


func _steer(value: float) -> float:
	return signf(value) * pow(absf(value), steer_curve)


func _update_open(delta: float, move_input: Vector2) -> void:
	if intent.thrust:
		_update_thrust(delta, move_input)
	elif _flight_speed > drift_speed:
		_update_coast(delta, move_input)
	else:
		_update_drift(delta, move_input)


func _update_thrust(delta: float, move_input: Vector2) -> void:
	if _flight_speed <= drift_speed:
		_flight_heading = camera_yaw
	_coasting = false
	_holding = false
	var stick: float = _steer(-move_input.y if invert_pitch else move_input.y)
	_turn_pitch(delta, stick * deg_to_rad(climb_pitch_limit_degrees if stick > 0.0 else dive_pitch_limit_degrees))
	var target_speed: float = minf(thrust_speed - sin(_flight_pitch) * pitch_speed_change, maximum_flight_speed)
	_flight_speed = move_toward(_flight_speed, target_speed, thrust_acceleration * delta)
	_turn_heading(delta, move_input)
	_follow_heading(delta)


func _update_coast(delta: float, move_input: Vector2) -> void:
	_holding = false
	if not _coasting:
		_coasting = true
		_coast_elapsed = 0.0
		_coast_from = _flight_speed
	_coast_elapsed += delta
	var duration: float = clampf(_coast_from / maxf(coast_speed_per_second, 0.1), coast_minimum_time, coast_maximum_time)
	var remaining: float = 1.0 - clampf(_coast_elapsed / duration, 0.0, 1.0)
	_flight_speed = _coast_from * remaining * sqrt(remaining)
	_turn_pitch(delta, 0.0)
	_turn_heading(delta, move_input)
	_follow_heading(delta)


func _update_drift(delta: float, move_input: Vector2) -> void:
	_coasting = false
	_turn_pitch(delta, 0.0)
	if move_input == Vector2.ZERO and _flap_elapsed < 0.0:
		_flight_speed = 0.0
		if _holding:
			_hold_anchor(delta)
			return
		velocity = velocity.move_toward(Vector3.ZERO, closed_acceleration * delta)
		if velocity.length() < 0.02:
			velocity = Vector3.ZERO
			_holding = true
			_hover_anchor = global_position
		return
	_holding = false
	velocity = velocity.move_toward(_camera_direction(move_input) * drift_speed * move_input.length(), closed_acceleration * delta)
	_flight_speed = minf(horizontal_speed(), drift_speed)
	if horizontal_speed() > 0.1:
		_flight_heading = atan2(-velocity.x, -velocity.z)


func _turn_pitch(delta: float, desired: float) -> void:
	_flight_pitch = lerpf(_flight_pitch, desired, 1.0 - exp(-pitch_response * delta))


func _turn_heading(delta: float, move_input: Vector2) -> void:
	var rate: float = clampf(horizontal_speed() / maxf(turn_radius, 0.1), minimum_turn_rate, maximum_turn_rate)
	_flight_heading = wrapf(_flight_heading - _steer(move_input.x) * rate * delta, -PI, PI)


func _follow_heading(delta: float) -> void:
	var desired: Vector3 = Vector3(-sin(_flight_heading), 0.0, -cos(_flight_heading)) * cos(_flight_pitch) * _flight_speed
	desired.y = sin(_flight_pitch) * _flight_speed
	if _flap_elapsed >= 0.0:
		desired.y += flap_lift * sin(PI * clampf(_flap_elapsed / flap_duration, 0.0, 1.0))
	velocity = velocity.lerp(desired, 1.0 - exp(-flight_velocity_response * delta))


func flight_pitch() -> float:
	return _flight_pitch if state == State.OPEN_WING else 0.0


func is_open_hovering() -> bool:
	return state == State.OPEN_WING and not intent.thrust and _flight_speed <= drift_speed


func _begin_flap() -> void:
	_flap_elapsed = 0.0
	_flap_base = velocity.y
	if state == State.OPEN_WING:
		if _flight_speed <= drift_speed:
			_flight_heading = camera_yaw
		_flight_speed = clampf(_flight_speed + flap_speed, flap_minimum_speed, maximum_flight_speed)
		_coasting = false
	_braking = false
	flapped.emit()


func water_depth() -> float:
	if water == null:
		return 0.0
	return water.depth_at(global_position)


func immersion() -> float:
	if water == null:
		return 0.0
	return water.level_at(global_position) - global_position.y


func wading_depth() -> float:
	return maxf(immersion(), 0.0)


func in_water() -> bool:
	return state == State.SWIM or state == State.DIVE


func _update_water(move_input: Vector2, jump_requested: bool, takeoff_requested: bool) -> void:
	water = WaterBody.find(get_tree(), global_position)
	if water == null:
		if in_water():
			if _ground_below(global_position + Vector3.UP * 0.5, 1.7).is_empty():
				_enter_closed()
			else:
				_set_state(State.GROUND)
		return
	var sunk: float = immersion()
	var deep: float = water_depth()
	if not in_water():
		if _water_lock > 0.0 and velocity.y > 0.0:
			return
		var flying: bool = is_flying()
		var needed: float = 0.25 if flying else swim_entry_depth * 0.9
		if state == State.JUMP:
			needed = 0.6
		if sunk < needed or deep < swim_entry_depth or (flying and _takeoff_remaining > 0.0):
			return
		_enter_water(deep)
		return
	deep = maxf(deep, sunk)
	if takeoff_requested and state == State.SWIM:
		_leap()
		return
	if state == State.SWIM:
		if jump_requested and deep >= dive_minimum_depth:
			_set_state(State.DIVE)
			velocity.y = -dive_speed
			_jump_buffer_remaining = 0.0
	elif jump_requested:
		_stroke = 1.0
		_jump_buffer_remaining = 0.0
	if deep <= wade_depth or (deep < swim_entry_depth and is_on_floor()):
		velocity.y = 0.0
		_set_state(State.GROUND)


func _enter_water(deep: float) -> void:
	var speed: float = velocity.length()
	var fall: float = -velocity.y
	_flap_elapsed = -1.0
	_braking = false
	_takeoff_remaining = 0.0
	_rescuing = false
	_step_remaining = 0.0
	_jump_buffer_remaining = 0.0
	velocity.x *= 0.55
	velocity.z *= 0.55
	if speed > 1.5:
		water_splashed.emit(Vector3(global_position.x, water.level_at(global_position), global_position.z), speed)
	if (fall >= fast_entry_speed or immersion() >= dive_minimum_depth) and deep >= dive_minimum_depth:
		velocity.y = -clampf(fall * 0.45, 0.0, 6.0)
		_set_state(State.DIVE)
	else:
		velocity.y *= 0.3
		_set_state(State.SWIM)


func _leap() -> void:
	water_splashed.emit(Vector3(global_position.x, water.level_at(global_position), global_position.z), leap_speed)
	_water_lock = water_lock_time + 0.35
	_begin_takeoff()
	_takeoff_remaining = 0.45
	velocity.y = leap_speed


func _update_swim(delta: float, move_input: Vector2) -> void:
	var target: Vector3 = _camera_direction(move_input) * swim_speed * move_input.length() + water.flow_at(global_position)
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(target, water_acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	var rest: float = water.level_at(global_position) - float_depth
	var wanted: float = clampf((rest - global_position.y) * 4.0, -1.5, 2.0)
	velocity.y = move_toward(velocity.y, wanted, water_acceleration * delta)
	_push_shore(move_input)


func _update_dive(delta: float, move_input: Vector2, climb_input: float) -> void:
	var speed: float = dive_speed * (1.0 + _stroke * 0.5)
	var target: Vector3 = _camera_direction(move_input) * speed * move_input.length()
	var vertical: float = sin(camera_pitch) * move_input.y * speed
	if climb_input != 0.0:
		vertical = climb_input * (ascend_speed if climb_input > 0.0 else dive_speed)
	target += water.flow_at(global_position)
	target.y = vertical
	velocity = velocity.move_toward(target, water_acceleration * delta)
	var rest: float = water.level_at(global_position) - float_depth
	if global_position.y >= rest - 0.15 and velocity.y >= 0.0:
		_set_state(State.SWIM)


func _push_shore(move_input: Vector2) -> void:
	if move_input != Vector2.ZERO and is_on_wall() and water_depth() < swim_entry_depth + 1.2:
		velocity.y = maxf(velocity.y, 2.2)


func _apply_boundary(delta: float) -> void:
	_boundary_time += delta
	var radial: Vector3 = Vector3(global_position.x, 0.0, global_position.z)
	var distance: float = radial.length()
	if distance <= world_radius or distance <= 0.001:
		return
	var outward: Vector3 = radial / distance
	var outward_speed: float = maxf(velocity.dot(outward), 0.0)
	var acceleration: float = minf((distance - world_radius) * boundary_spring + outward_speed * boundary_damping, boundary_max_acceleration)
	velocity -= outward * acceleration * delta
	if distance > world_radius + boundary_buffer:
		velocity -= outward * maxf(velocity.dot(outward), 0.0)
		velocity -= outward * minf((distance - world_radius - boundary_buffer) * 2.0, 2.5) * delta
	if intent.move == Vector2.ZERO:
		var breeze := Vector3(sin(_boundary_time * 0.43 + global_position.z * 0.015), 0.0, cos(_boundary_time * 0.37 + global_position.x * 0.015)) * 0.32
		if distance >= world_radius + boundary_buffer * 0.5 and breeze.dot(outward) > 0.0:
			breeze -= outward * breeze.dot(outward)
		velocity.x = move_toward(velocity.x, breeze.x, delta * 12.0)
		velocity.z = move_toward(velocity.z, breeze.z, delta * 12.0)
	if state == State.CLOSED_HOVER:
		_set_state(State.CLOSED_MOVE)
		_braking = false
	_holding = false


func _apply_ceiling(delta: float) -> void:
	_mark_sky_edge()
	if sky_open or not is_flying() or global_position.y <= sky_soft:
		_sky_cap = INF
		return
	var span: float = maxf(sky_limit - sky_soft, 1.0)
	var cap: float = sky_rise * (1.0 - smoothstep(0.0, 1.0, (global_position.y - sky_soft) / span))
	if global_position.y > sky_limit:
		cap = -minf((global_position.y - sky_limit) * 0.25, sky_sink)
		if state == State.CLOSED_HOVER or _holding:
			_hover_anchor.y = minf(_hover_anchor.y, global_position.y)
	if _sky_cap == INF:
		_sky_cap = maxf(velocity.y, cap)
	_sky_cap = move_toward(_sky_cap, cap, sky_response * delta)
	velocity.y = minf(velocity.y, _sky_cap)


func _mark_sky_edge() -> void:
	var height: float = lerpf(sky_soft, sky_limit, 0.2 if at_sky_edge else 0.5)
	var near: bool = not sky_open and is_flying() and global_position.y > height
	if near != at_sky_edge:
		at_sky_edge = near
		sky_edge_changed.emit(near)


func is_climbing() -> bool:
	return _climbing


func can_grab_ledge() -> bool:
	if _climbing or state != State.GROUND:
		return false
	var toward: Vector3 = _ledge_heading(intent.move)
	return toward != Vector3.ZERO and _find_ledge(toward).is_finite()


func _ledge_heading(move_input: Vector2) -> Vector3:
	var toward: Vector3 = _camera_direction(move_input)
	if toward == Vector3.ZERO and is_instance_valid(visual):
		toward = Vector3(-visual.global_basis.z.x, 0.0, -visual.global_basis.z.z).normalized()
	return toward


func _grab_ledge(move_input: Vector2) -> void:
	var toward: Vector3 = _ledge_heading(move_input)
	if toward == Vector3.ZERO:
		return
	var point: Vector3 = _find_ledge(toward)
	if not point.is_finite():
		return
	_climbing = true
	_climb_from = global_position
	_climb_to = point
	_climb_seen = global_position
	_climb_yaw = camera_yaw
	_climb_elapsed = 0.0
	_step_remaining = 0.0
	_jump_buffer_remaining = 0.0
	_coyote_remaining = 0.0
	velocity = Vector3.UP * ledge_speed
	_set_state(State.JUMP)
	ledge_grabbed.emit(point)


func _find_ledge(toward: Vector3) -> Vector3:
	var distance: float = 0.6
	while distance <= ledge_reach + 0.001:
		var point: Vector3 = _ledge_at(toward, distance)
		if point.is_finite():
			return point
		distance += 0.13
	return Vector3.INF


func _ledge_at(toward: Vector3, distance: float) -> Vector3:
	var over: Vector3 = global_position + toward * distance + Vector3.UP * (ledge_maximum + 0.02)
	var top: Dictionary = _ground_below(over, ledge_maximum - ledge_minimum + 0.02)
	if top.is_empty() or (top["normal"] as Vector3).y < ledge_flatness:
		return Vector3.INF
	var point: Vector3 = top["position"]
	var side: Vector3 = toward.cross(Vector3.UP) * ledge_support
	for offset: Vector3 in [toward * ledge_support, -toward * ledge_support, side, -side]:
		if _ground_below(point + offset + Vector3.UP * 0.3, 0.6).is_empty():
			return Vector3.INF
	point.y += 0.06
	var rise := Vector3.UP * (point.y - global_position.y)
	if test_move(global_transform, rise):
		return Vector3.INF
	var raised: Transform3D = global_transform.translated(rise)
	if test_move(raised, point - raised.origin):
		return Vector3.INF
	return point


func _update_climb(delta: float, move_input: Vector2) -> void:
	var across := Vector3(_climb_to.x - _climb_from.x, 0.0, _climb_to.z - _climb_from.z)
	var pull: Vector3 = Vector3(move_input.x, 0.0, -move_input.y).rotated(Vector3.UP, _climb_yaw)
	if pull.dot(across.normalized()) < -0.5:
		_climbing = false
		velocity = Vector3.ZERO
		return
	var rise: float = _climb_to.y - _climb_from.y
	var length: float = rise + across.length()
	_climb_elapsed += delta
	var fraction: float = clampf(_climb_elapsed * ledge_speed / length, 0.0, 1.0)
	var travelled: float = length * fraction * (1.0 + fraction * (1.0 - fraction))
	var wanted: Vector3 = _climb_from + Vector3.UP * minf(travelled, rise) + across.normalized() * maxf(travelled - rise, 0.0)
	var before: Vector3 = global_position
	move_and_collide(wanted - before)
	velocity = (global_position - before) / delta
	_climb_seen = global_position
	if global_position.distance_to(wanted) > 0.08:
		_climbing = false
		velocity = Vector3.ZERO
	elif fraction >= 1.0:
		_climbing = false
		velocity = _camera_direction(move_input) * _ground_input_speed(move_input.length())
		velocity.y = -1.0


func _reset_stuck() -> void:
	_stuck_elapsed = 0.0
	_stuck_effort = 0.0
	_stuck_anchor = global_position
	_set_stuck(false)


func _set_stuck(value: bool) -> void:
	if is_stuck == value:
		return
	is_stuck = value
	stuck_changed.emit(value)


func _watch_stuck(delta: float, steady: bool, pressed: bool) -> void:
	if not _stuck_anchor.is_finite() or global_position.distance_to(_stuck_anchor) > stuck_drift:
		_reset_stuck()
	_stuck_effort = 0.7 if pressed else maxf(_stuck_effort - delta, 0.0)
	if not is_stuck and not steady and _stuck_effort <= 0.0:
		_stuck_elapsed = 0.0
		return
	_stuck_elapsed += delta
	if _stuck_elapsed < stuck_time:
		return
	_stuck_elapsed = maxf(stuck_time - 0.5, 0.0)
	_set_stuck(_is_boxed())


func _is_boxed() -> bool:
	if not test_move(global_transform, Vector3.UP * stuck_probe):
		return false
	if not test_move(global_transform, Vector3.DOWN * stuck_probe):
		return false
	var starts: Array[Transform3D] = [global_transform]
	if not test_move(global_transform, Vector3.UP * step_height):
		starts.append(global_transform.translated(Vector3.UP * step_height))
	for start: Transform3D in starts:
		for index: int in 8:
			if not test_move(start, Vector3.FORWARD.rotated(Vector3.UP, index * PI * 0.25) * stuck_probe):
				return false
	return true


func _resolve_contacts(delta: float, incoming_state: State, incoming_velocity: Vector3, climb_input: float) -> void:
	if incoming_state == State.SWIM or incoming_state == State.DIVE:
		return
	if incoming_state == State.GROUND or incoming_state == State.JUMP:
		var stepping: bool = _step_remaining > 0.0 and incoming_state == State.GROUND
		if (is_on_floor() or stepping) and incoming_velocity.y <= 0.0:
			_set_state(State.GROUND)
			_coyote_remaining = coyote_time
		elif not is_on_floor() and not (incoming_state == State.GROUND and incoming_velocity.y <= 0.0 and _near_floor()):
			_set_state(State.JUMP)
		return
	if _rescuing or _takeoff_remaining > 0.0:
		return
	if incoming_state == State.OPEN_WING:
		if is_on_floor() and incoming_velocity.y <= 0.0:
			var horizontal: float = Vector2(incoming_velocity.x, incoming_velocity.z).length()
			var approach_angle: float = atan2(absf(incoming_velocity.y), maxf(horizontal, 0.001))
			if approach_angle <= deg_to_rad(landing_angle_degrees):
				velocity.x = incoming_velocity.x * landing_horizontal_retention
				velocity.z = incoming_velocity.z * landing_horizontal_retention
				velocity.y = 0.0
				_set_state(State.GROUND)
				_coyote_remaining = coyote_time
			else:
				velocity.x = incoming_velocity.x * steep_landing_retention
				velocity.z = incoming_velocity.z * steep_landing_retention
				velocity.y = 0.0
				_set_state(State.GROUND)
				_coyote_remaining = coyote_time
		elif is_on_wall():
			_flight_speed = move_toward(_flight_speed, minf(_flight_speed, wall_flight_speed), wall_deceleration * delta)
			if horizontal_speed() > 0.1:
				var tangent_heading: float = atan2(-velocity.x, -velocity.z)
				_flight_heading = lerp_angle(_flight_heading, tangent_heading, 1.0 - exp(-wall_alignment_response * delta))
		return
	if is_on_floor() and incoming_velocity.y < 0.0 and climb_input <= 0.0:
		velocity.y = 0.0
		_braking = false
		_set_state(State.GROUND)
		_coyote_remaining = coyote_time


func _try_step(delta: float) -> void:
	var motion: Vector3 = Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length_squared() < 0.000001:
		return
	var forward_hit: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(global_transform, motion, forward_hit):
		return
	if forward_hit.get_normal().dot(Vector3.UP) >= cos(floor_max_angle):
		return
	var lift: float = step_height + step_clearance
	if test_move(global_transform, Vector3.UP * lift):
		return
	var raised: Transform3D = global_transform
	raised.origin.y += lift
	var probe: Vector3 = motion.normalized() * maxf(motion.length(), step_probe)
	if test_move(raised, probe):
		return
	raised.origin += probe
	var down_hit: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(raised, Vector3.DOWN * (lift + snap_length), down_hit):
		return
	if down_hit.get_normal().dot(Vector3.UP) < cos(floor_max_angle):
		return
	var landing: Vector3 = raised.origin + down_hit.get_travel()
	var rise: float = landing.y - global_position.y
	if rise <= step_clearance or rise > step_height + step_clearance:
		return
	global_position.y = landing.y + step_clearance
	velocity.y = 0.0
	_step_remaining = step_probe
	if is_instance_valid(visual):
		visual.position.y -= rise


func _begin_takeoff() -> void:
	_step_remaining = 0.0
	_set_state(State.CLOSED_MOVE)
	_takeoff_remaining = takeoff_protection_time
	_jump_buffer_remaining = 0.0
	_coyote_remaining = 0.0
	_braking = false


func _enter_closed() -> void:
	_flap_base = velocity.y
	_set_state(State.CLOSED_MOVE)
	_braking = false
	_takeoff_remaining = 0.0


func _enter_open() -> void:
	_set_state(State.OPEN_WING)
	_braking = false
	_takeoff_remaining = 0.0
	_flight_heading = camera_yaw
	if horizontal_speed() > 0.1:
		_flight_heading = atan2(-velocity.x, -velocity.z)
	_flight_pitch = clampf(atan2(velocity.y, maxf(horizontal_speed(), 0.001)), -deg_to_rad(dive_pitch_limit_degrees), deg_to_rad(climb_pitch_limit_degrees))
	_flight_speed = minf(velocity.length(), maximum_flight_speed)
	_coasting = false
	_holding = false


func _camera_direction(move_input: Vector2) -> Vector3:
	if move_input == Vector2.ZERO:
		return Vector3.ZERO
	return Vector3(move_input.x, 0.0, -move_input.y).normalized().rotated(Vector3.UP, camera_yaw)


func _ground_input_speed(amount: float) -> float:
	var threshold: float = clampf(walk_input_threshold, 0.01, 0.99)
	if amount <= threshold:
		return walk_speed * amount / threshold
	return lerpf(walk_speed, run_speed, (amount - threshold) / (1.0 - threshold))


func _update_visual(delta: float, move_input: Vector2) -> void:
	if not is_instance_valid(visual):
		return
	_visual_clock += delta
	var desired_yaw: float = visual.global_rotation.y
	var desired_pitch: float = 0.0
	var desired_roll: float = 0.0
	if state == State.OPEN_WING:
		desired_yaw = _flight_heading
		desired_pitch = _flight_pitch
		desired_roll = -_steer(move_input.x) * deg_to_rad(visual_bank_degrees) * clampf(_flight_speed / thrust_speed, 0.0, 1.0)
	elif state == State.DIVE:
		if velocity.length() > 0.3:
			desired_yaw = atan2(-velocity.x, -velocity.z) if horizontal_speed() > 0.2 else desired_yaw
			desired_pitch = clampf(atan2(velocity.y, maxf(horizontal_speed(), 0.001)), -1.2, 1.2) - 1.1
	elif horizontal_speed() > 0.05:
		desired_yaw = atan2(-velocity.x, -velocity.z)
	var weight: float = 1.0 - exp(-visual_turn_response * delta)
	var orientation: Vector3 = visual.global_rotation
	orientation.x = lerp_angle(orientation.x, desired_pitch, weight)
	orientation.y = lerp_angle(orientation.y, desired_yaw, weight)
	orientation.z = lerp_angle(orientation.z, desired_roll, weight)
	visual.global_rotation = orientation
	var target_position: Vector3 = _visual_origin
	if state == State.CLOSED_HOVER:
		target_position.y += sin(_visual_clock * TAU * hover_visual_frequency) * hover_visual_amplitude
	elif state == State.SWIM:
		target_position.y += sin(_visual_clock * TAU * 0.6) * 0.06
	visual.position = visual.position.lerp(target_position, weight)


func _set_state(next_state: State) -> void:
	if state == next_state:
		return
	state = next_state
	state_changed.emit(state)


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func is_flying() -> bool:
	return state == State.CLOSED_MOVE or state == State.CLOSED_HOVER or state == State.OPEN_WING
