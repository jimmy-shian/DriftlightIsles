class_name DesktopControls
extends Node

enum _SpaceMode {
	NONE,
	GROUND_HOLD,
	CLIMB,
	THRUST,
	LOCKED,
}

const GROUP: StringName = &"desktop_controls"
const TAP_SEC: float = 0.2
const SLOW_WALK_SCALE: float = 0.45

var intent: PlayerIntent = null

@export var look_sensitivity: float = 0.0042
@export var zoom_step: float = 0.5

var _flying: bool = false
var _open_wing: bool = false
var _swimming: bool = false
var _diving: bool = false

var _rmb_down: bool = false
var _wait_space: bool = false
var _wait_toggle: bool = false
var _space_down: bool = false
var _space_mode: int = _SpaceMode.NONE
var _space_hold_time: float = 0.0
var _space_takeoff_sent: bool = false
var _f_down: bool = false
var _space_hit: bool = false
var _f_hit: bool = false
var blocked: bool = false:
	set(value):
		if blocked == value:
			return
		blocked = value
		release_all()

var _had_move: bool = false
var _had_climb: bool = false
var _had_thrust: bool = false


func _ready() -> void:
	add_to_group(GROUP)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE:
			release_all()


func set_flight(flying: bool, open_wing: bool) -> void:
	var next_open: bool = open_wing if flying else false
	if flying == _flying and next_open == _open_wing:
		return
	var was_flying: bool = _flying
	_flying = flying
	_open_wing = next_open
	if _space_down:
		if not was_flying and _flying and not _open_wing and _space_mode == _SpaceMode.GROUND_HOLD and _space_takeoff_sent:
			_space_mode = _SpaceMode.CLIMB
		elif was_flying and _flying:
			_space_mode = _SpaceMode.THRUST if _open_wing else _SpaceMode.CLIMB
			_space_hold_time = 0.0
		else:
			_space_mode = _SpaceMode.LOCKED
	if intent != null:
		if _had_climb:
			intent.climb = 0.0
			_had_climb = false
		if _had_thrust:
			intent.thrust = false
			_had_thrust = false


func set_water(swimming: bool, diving: bool) -> void:
	if swimming == _swimming and diving == _diving:
		return
	_swimming = swimming
	_diving = diving
	if _space_down and not _flying:
		_space_mode = _SpaceMode.LOCKED
	if intent != null and _had_climb:
		intent.climb = 0.0
		_had_climb = false


func release_all() -> void:
	_wait_space = Input.is_physical_key_pressed(KEY_SPACE)
	_wait_toggle = Input.is_physical_key_pressed(KEY_F)
	_rmb_down = false
	_end_space()
	_f_down = false
	_space_hit = false
	_f_hit = false
	_had_move = false
	_had_climb = false
	_had_thrust = false
	if intent != null:
		intent.release_all()


func _end_space() -> void:
	_space_down = false
	_space_mode = _SpaceMode.NONE
	_space_hold_time = 0.0
	_space_takeoff_sent = false


func _input(event: InputEvent) -> void:
	if intent == null or blocked:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			_space_hit = _space_hit or event.physical_keycode == KEY_SPACE
			_f_hit = _f_hit or event.physical_keycode == KEY_F
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_down = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			intent.zoom -= zoom_step
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			intent.zoom += zoom_step
	elif event is InputEventMouseMotion:
		if _rmb_down:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			intent.look += Vector2(mm.relative.x, -mm.relative.y) * look_sensitivity


func _process(delta: float) -> void:
	if intent == null or blocked:
		return
	var move_x: float = (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
	var move_y: float = (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	var move_vec := Vector2(move_x, move_y)
	if move_vec.length_squared() > 0.0:
		move_vec = move_vec.normalized()
		if Input.is_physical_key_pressed(KEY_ALT):
			move_vec *= SLOW_WALK_SCALE
	var has_move: bool = not move_vec.is_zero_approx()
	if has_move or _had_move:
		intent.move = move_vec
	_had_move = has_move

	var space_now: bool = _space_hit or Input.is_physical_key_pressed(KEY_SPACE)
	_space_hit = false
	if _wait_space:
		_wait_space = space_now
		space_now = false
	if space_now and not _space_down:
		_space_down = true
		_space_hold_time = 0.0
		_space_takeoff_sent = false
		if not _flying:
			_space_mode = _SpaceMode.GROUND_HOLD
		elif not _open_wing:
			_space_mode = _SpaceMode.CLIMB
		else:
			_space_mode = _SpaceMode.THRUST
		if _swimming:
			_space_mode = _SpaceMode.GROUND_HOLD
		elif _diving:
			_space_mode = _SpaceMode.CLIMB
	elif space_now and _space_down:
		_space_hold_time += delta
		if _space_mode == _SpaceMode.GROUND_HOLD and not _space_takeoff_sent:
			if _space_hold_time >= PlayerIntent.TAKEOFF_HOLD_SEC:
				_space_takeoff_sent = true
				intent.request_takeoff()
	elif not space_now and _space_down:
		if _space_mode == _SpaceMode.GROUND_HOLD and not _space_takeoff_sent:
			intent.request_jump()
		elif _flying and _space_hold_time < TAP_SEC and (_space_mode == _SpaceMode.CLIMB or _space_mode == _SpaceMode.THRUST):
			intent.request_flap()
		elif _diving and _space_hold_time < TAP_SEC:
			intent.request_jump()
		_end_space()

	var climb_val: float = 0.0
	var thrust_val: bool = false
	if (_flying and not _open_wing) or _diving:
		var up: bool = _space_down and _space_mode == _SpaceMode.CLIMB
		var down: bool = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
		climb_val = (1.0 if up else 0.0) - (1.0 if down else 0.0)
	elif _flying and _open_wing:
		thrust_val = _space_down and _space_mode == _SpaceMode.THRUST

	var has_climb: bool = not is_zero_approx(climb_val)
	if has_climb or _had_climb:
		intent.climb = climb_val
	_had_climb = has_climb

	var has_thrust: bool = thrust_val
	if has_thrust or _had_thrust:
		intent.thrust = thrust_val
	_had_thrust = has_thrust

	var f_now: bool = _f_hit or Input.is_physical_key_pressed(KEY_F)
	_f_hit = false
	if _wait_toggle:
		_wait_toggle = f_now
		f_now = false
	if f_now and not _f_down and _flying:
		intent.request_toggle_wing()
	_f_down = f_now
