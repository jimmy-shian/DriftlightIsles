class_name TouchControls
extends CanvasLayer

signal layout_changed
signal hud_visibility_changed

enum _Owner {
	NONE,
	JOYSTICK,
	PRIMARY,
	WING,
	CAMERA,
	IGNORED,
}

enum _PrimaryMode {
	NONE,
	GROUND_HOLD,
	CLIMB,
	THRUST,
	LOCKED,
	SWIM_HOLD,
	DIVE_HOLD,
}

const MOUSE_POINTER: int = 1000
const BASE_WIDTH: float = 1280.0
const BASE_HEIGHT: float = 720.0
const JOY_RADIUS_BASE: float = 96.0
const JOY_DEADZONE: float = 0.125
const TRAIL_SEC: float = 0.28
const TRAIL_STEP: float = 5.0
const SWITCH_CENTER := Vector2(82.0, -160.0)
const SWITCH_HIT := Vector2(96.0, 128.0)
const SWITCH_TRACK := Vector2(64.0, 116.0)
const SWITCH_SLIDE: float = 24.0
const SWITCH_REST: float = 0.25
const SWITCH_TOP: float = 224.0
const DESCEND_ENTER: float = 32.0
const DESCEND_LEAVE: float = 16.0
const DESCEND_FULL: float = 88.0
const PRIMARY_RADIUS_BASE: float = 92.0
const PRIMARY_REACH: float = 97.0
const ARC_REACH: float = 200.0
const ARC_MIDDLE: float = 145.0
const TOP_ARC := Vector2(52.0, 131.5)
const SIDE_ARC := Vector2(131.5, 200.0)
const TOP_ANGLE: float = 93.0
const SIDE_ANGLE: float = 164.5
const TOP_BODY := Rect2(-118.0, -190.0, 220.0, 128.0)
const SIDE_BODY := Rect2(-190.0, -136.0, 120.0, 200.0)
const PRIMARY_BODY := Rect2(-92.0, -92.0, 184.0, 204.0)
const ARC_SLACK: float = 24.0
const SYSTEM_TILE := Vector2(96.0, 96.0)
const SYSTEM_GAP: float = 16.0
const SYSTEM_SLOTS: int = 3
const TAKEOFF_SWIPE_BASE: float = 96.0
const CLIMB_RANGE_BASE: float = 80.0
const CLIMB_DEADZONE_BASE: float = 10.0
const TAP_SEC: float = 0.2
const GROUP: StringName = &"touch_controls"
const MIN_TOUCH: float = 96.0
const EDGE: float = 24.0
# 依標示的紅圈定位整組飛行鍵。主鈕與直式開關合併後的中心距操作側約 270、距底約 200。
const PRIMARY_INSET := Vector2(288.0, 136.0)
const TRAVELER_SPAN := Vector2(0.2, 0.4)
const TOP_BAND: float = 296.0

const ORB_RADIUS: float = 41.0

var intent: PlayerIntent = null

@export var look_sensitivity: float = 0.0042
@export var zoom_sensitivity: float = 0.015

@export var mirrored: bool = false:
	set(value):
		if mirrored == value:
			return
		mirrored = value
		_update_layout()
		_mark_dirty()

var safe_margins: Vector4 = Vector4.ZERO:
	set(value):
		safe_margins = value
		_update_layout()
		_mark_dirty()

var hud_visible: bool = true:
	set(value):
		if hud_visible == value:
			return
		hud_visible = value
		_mark_dirty()
		hud_visibility_changed.emit()

var context_guide: bool = false:
	set(value):
		if context_guide != value:
			context_guide = value
			_mark_dirty()

var button_scale: float = 1.0:
	set(value):
		button_scale = clampf(value, 0.7, 1.4)
		_update_layout()
		_mark_dirty()

var _swimming: bool = false
var _diving: bool = false

var _primary_dragged: bool = false

var _canvas: Control = null
var _flying: bool = false
var _open_wing: bool = false

var _safe_rect: Rect2 = Rect2(0.0, 0.0, BASE_WIDTH, BASE_HEIGHT)
var _ui_scale: float = 1.0
var _canvas_size: Vector2 = Vector2.ZERO
var _joy_zone: Rect2 = Rect2(0.0, 180.0, 512.0, 540.0)
var _joy_radius: float = JOY_RADIUS_BASE
var _primary_center: Vector2 = Vector2(BASE_WIDTH, BASE_HEIGHT) - PRIMARY_INSET
var _primary_radius: float = PRIMARY_RADIUS_BASE

var _owners: Dictionary[int, int] = {}
var _pointer_positions: Dictionary[int, Vector2] = {}
var _camera_ids: Array[int] = []

var _joy_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _trail: Array[Vector3] = []
var _clock: float = 0.0

var _primary_id: int = -1
var _primary_mode: int = _PrimaryMode.NONE
var _primary_start_pos: Vector2 = Vector2.ZERO
var _primary_pos: Vector2 = Vector2.ZERO
var _takeoff_pos: Vector2 = Vector2.ZERO
var _primary_hold_time: float = 0.0
var _primary_takeoff_sent: bool = false
var _climb_zero_y: float = 0.0
var _descending: bool = false

var _wing_id: int = -1
var _wing_valid: bool = false
var _wing_start: Vector2 = Vector2.ZERO
var _wing_wait: float = 0.0

var _redraw_requests: int = 0
var _thrust_icon := false
var ledge_near: bool = false:
	set(value):
		if ledge_near != value:
			ledge_near = value
			_mark_dirty()


func _ready() -> void:
	add_to_group(GROUP)
	_canvas = Control.new()
	_canvas.name = "TouchHudCanvas"
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_canvas_draw)
	_canvas.resized.connect(_on_viewport_size_changed)
	add_child(_canvas)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_update_layout()
	_mark_dirty()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE:
			release_all()


func _process(delta: float) -> void:
	_clock += delta
	_wing_wait = maxf(_wing_wait - delta, 0.0)
	if not _trail.is_empty():
		while not _trail.is_empty() and _clock - _trail[0].z > TRAIL_SEC:
			_trail.pop_front()
		_mark_dirty()
	if _primary_id == -1:
		var active := _open_wing and intent != null and intent.thrust
		if active != _thrust_icon:
			_thrust_icon = active
			_mark_dirty()
		return
	_primary_hold_time += delta
	if _primary_mode in [_PrimaryMode.GROUND_HOLD, _PrimaryMode.SWIM_HOLD] and _primary_hold_time - delta < PlayerIntent.TAKEOFF_HOLD_SEC:
		_mark_dirty()
	match _primary_mode:
		_PrimaryMode.GROUND_HOLD, _PrimaryMode.SWIM_HOLD:
			if _wants_takeoff():
				_trigger_takeoff()
		_PrimaryMode.DIVE_HOLD:
			if _primary_hold_time >= TAP_SEC and not _primary_dragged and intent != null and intent.climb != 1.0:
				intent.climb = 1.0
				_mark_dirty()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and _owners.has(MOUSE_POINTER):
		if event is InputEventMouseMotion:
			var motion := event as InputEventMouseMotion
			if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_move_pointer(MOUSE_POINTER, motion.position, motion.relative)
			else:
				_release_pointer(MOUSE_POINTER, motion.position, false)
		elif event is InputEventMouseButton:
			var click := event as InputEventMouseButton
			if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
				_release_pointer(MOUSE_POINTER, click.position, not click.canceled)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.device == InputEvent.DEVICE_ID_EMULATION or not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		_press_pointer(MOUSE_POINTER, click.position)


func set_flight(flying: bool, open_wing: bool) -> void:
	_set_mode(flying, open_wing if flying else false, false, false)


func set_water(swimming: bool, diving: bool) -> void:
	if swimming or diving:
		_set_mode(false, false, swimming, diving)
	else:
		_set_mode(_flying, _open_wing, false, false)


func _set_mode(flying: bool, open_wing: bool, swimming: bool, diving: bool) -> void:
	if flying == _flying and open_wing == _open_wing and swimming == _swimming and diving == _diving:
		return
	var was_flying: bool = _flying
	var was_open: bool = _open_wing
	var was_side: String = _side_action()
	_flying = flying
	_open_wing = open_wing
	_swimming = swimming
	_diving = diving
	if _primary_id != -1:
		if not was_flying and flying and not open_wing and (_primary_mode == _PrimaryMode.GROUND_HOLD or _primary_mode == _PrimaryMode.SWIM_HOLD) and _primary_takeoff_sent:
			_primary_mode = _PrimaryMode.CLIMB
			_climb_zero_y = _takeoff_pos.y
			_primary_dragged = true
		elif was_flying and flying and was_open != open_wing:
			_primary_mode = _PrimaryMode.THRUST if open_wing else _PrimaryMode.CLIMB
			_climb_zero_y = _primary_pos.y
			_primary_hold_time = 0.0
			_primary_dragged = true
		else:
			_primary_mode = _PrimaryMode.LOCKED
		if intent != null:
			intent.climb = 0.0
			intent.thrust = false
		_descending = false
		_push_primary()
	if _wing_id != -1 and _side_action() != was_side:
		_wing_valid = false
	_mark_dirty()


func release_all() -> void:
	var had_visual: bool = _joy_id != -1 or _primary_id != -1 or _wing_id != -1
	_owners.clear()
	_pointer_positions.clear()
	_camera_ids.clear()
	_joy_id = -1
	_end_primary()
	_wing_id = -1
	_wing_valid = false
	_descending = false
	_trail.clear()
	if intent != null:
		intent.release_all()
	if had_visual:
		_mark_dirty()


func _end_primary() -> void:
	_primary_id = -1
	_primary_mode = _PrimaryMode.NONE
	_primary_hold_time = 0.0
	_primary_takeoff_sent = false


func get_joystick_zone() -> Rect2:
	return _joy_zone


func get_primary_center() -> Vector2:
	return _primary_center


func get_wing_center() -> Vector2:
	return _switch_rect().get_center() if _flying else _arc_point(TOP_ANGLE)


func primary_radius() -> float:
	return _primary_radius


func get_safe_rect() -> Rect2:
	return _safe_rect


func get_wing_rect() -> Rect2:
	return _switch_rect() if _flying else _body_rect(TOP_BODY)


func _switch_rect() -> Rect2:
	return _body_rect(Rect2(SWITCH_CENTER - SWITCH_HIT * 0.5, SWITCH_HIT))


func get_context_center() -> Vector2:
	return _arc_point(SIDE_ANGLE)


func get_context_rect() -> Rect2:
	return _body_rect(SIDE_BODY)


func get_ui_scale() -> float:
	return _ui_scale


func on_primary(point: Vector2) -> bool:
	return _polar(point).x <= PRIMARY_REACH


func on_wing(point: Vector2, slack: float = 0.0) -> bool:
	return _switch_rect().grow(slack).has_point(point) if _flying else _on_arc(point, TOP_ARC, slack)


func on_context(point: Vector2, slack: float = 0.0) -> bool:
	return _on_arc(point, SIDE_ARC, slack)


func system_scale() -> float:
	return clampf(button_scale, MIN_TOUCH / SYSTEM_TILE.y, 1.12)


func arc_outer() -> float:
	return maxf(ARC_REACH, PRIMARY_REACH + MIN_TOUCH / _ui_scale)


func _polar(point: Vector2) -> Vector2:
	var away: Vector2 = (point - _primary_center) / _ui_scale
	if mirrored:
		away.x = -away.x
	return Vector2(away.length(), fposmod(rad_to_deg(atan2(-away.y, away.x)), 360.0))


func _on_arc(point: Vector2, span: Vector2, slack: float) -> bool:
	var at: Vector2 = _polar(point)
	var extra: float = rad_to_deg(slack / maxf(at.x, 1.0))
	return at.x > PRIMARY_REACH - slack and at.x <= arc_outer() + slack and at.y >= span.x - extra and at.y < span.y + extra


func _arc_point(angle: float) -> Vector2:
	var way := Vector2(cos(deg_to_rad(angle)), -sin(deg_to_rad(angle)))
	if mirrored:
		way.x = -way.x
	return _primary_center + way * ARC_MIDDLE * _ui_scale


func _body_rect(body: Rect2) -> Rect2:
	if mirrored:
		body.position.x = -body.end.x
	return Rect2(_primary_center + body.position * _ui_scale, body.size * _ui_scale)


func has_side_button() -> bool:
	return _side_action() != ""


func traveler_zone() -> Rect2:
	var canvas_size: Vector2 = _get_canvas_size()
	var span: Vector2 = Vector2(canvas_size.y * 16.0 / 9.0, canvas_size.y) * TRAVELER_SPAN
	return Rect2((canvas_size - span) * 0.5, span)


func _side_action() -> String:
	if _flying:
		return "wing"
	return "leap" if _swimming else ""


func is_on_button(point: Vector2) -> bool:
	return on_primary(point) or (has_side_button() and on_wing(point))


func get_redraw_count() -> int:
	return _redraw_requests


func _on_viewport_size_changed() -> void:
	if _canvas_size != _get_canvas_size():
		_canvas_size = _get_canvas_size()
		release_all()
	_update_layout()
	_mark_dirty()


func _update_layout() -> void:
	var canvas_size: Vector2 = _get_canvas_size()
	_safe_rect = _compute_safe_rect(canvas_size)
	if safe_margins != Vector4.ZERO:
		_safe_rect = Rect2(safe_margins.x, safe_margins.y, canvas_size.x - safe_margins.x - safe_margins.z, canvas_size.y - safe_margins.y - safe_margins.w)
	_ui_scale = minf(canvas_size.x / BASE_WIDTH, canvas_size.y / BASE_HEIGHT) * button_scale
	_ui_scale = minf(_ui_scale, (_safe_rect.size.y - TOP_BAND) / (PRIMARY_INSET.y + SWITCH_TOP))
	_joy_radius = JOY_RADIUS_BASE * _ui_scale
	_primary_radius = PRIMARY_RADIUS_BASE * _ui_scale
	var joy_w: float = _safe_rect.size.x * 0.48
	var joy_h: float = _safe_rect.size.y
	var joy_y: float = _safe_rect.position.y
	var side: float = -1.0 if mirrored else 1.0
	var edge: float = _safe_rect.position.x if mirrored else _safe_rect.end.x
	_joy_zone = Rect2(_safe_rect.end.x - joy_w if mirrored else _safe_rect.position.x, joy_y, joy_w, joy_h)
	_primary_center = Vector2(edge - side * PRIMARY_INSET.x, _safe_rect.end.y - PRIMARY_INSET.y * _ui_scale)
	_primary_center = _clamp_circle_in_rect(_primary_center, _primary_radius, _safe_rect)
	layout_changed.emit()


func _get_canvas_size() -> Vector2:
	if _canvas != null and _canvas.size.x > 0.0 and _canvas.size.y > 0.0:
		return _canvas.size
	var vp: Viewport = get_viewport()
	if vp != null:
		var vp_size: Vector2 = vp.get_visible_rect().size
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			return vp_size
	return Vector2(BASE_WIDTH, BASE_HEIGHT)


func _compute_safe_rect(canvas_size: Vector2) -> Rect2:
	var full := Rect2(Vector2.ZERO, canvas_size)
	var win_size := Vector2(DisplayServer.window_get_size())
	var safe_screen := Rect2(DisplayServer.get_display_safe_area())
	if win_size.x <= 0.0 or win_size.y <= 0.0 or safe_screen.size.x <= 0.0 or safe_screen.size.y <= 0.0:
		return full
	var win_pos := Vector2(DisplayServer.window_get_position())
	var win_rect := Rect2(win_pos, win_size)
	var clipped: Rect2 = win_rect.intersection(safe_screen)
	if clipped.size.x <= 0.0 or clipped.size.y <= 0.0:
		return full
	var local_pos: Vector2 = clipped.position - win_pos
	var local_end: Vector2 = clipped.end - win_pos
	var vp: Viewport = get_viewport()
	var safe_pos: Vector2
	var safe_end: Vector2
	var xform: Transform2D = vp.get_final_transform() if vp != null else Transform2D.IDENTITY
	var det: float = xform.x.x * xform.y.y - xform.x.y * xform.y.x
	if vp != null and not is_zero_approx(det):
		var inv: Transform2D = xform.affine_inverse()
		safe_pos = inv * local_pos
		safe_end = inv * local_end
	else:
		var ratio := Vector2(canvas_size.x / win_size.x, canvas_size.y / win_size.y)
		safe_pos = local_pos * ratio
		safe_end = local_end * ratio
	var mapped: Rect2 = Rect2(safe_pos, safe_end - safe_pos).intersection(full)
	if mapped.size.x < 100.0 or mapped.size.y < 100.0:
		return full
	return mapped


func _clamp_circle_in_rect(center: Vector2, radius: float, rect: Rect2) -> Vector2:
	var min_x: float = rect.position.x + radius
	var max_x: float = rect.end.x - radius
	var min_y: float = rect.position.y + radius
	var max_y: float = rect.end.y - radius
	var cx: float = clampf(center.x, min_x, max_x) if min_x <= max_x else rect.get_center().x
	var cy: float = clampf(center.y, min_y, max_y) if min_y <= max_y else rect.get_center().y
	return Vector2(cx, cy)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.canceled:
		release_all()
		return
	var index: int = event.index
	var pos: Vector2 = event.position
	if event.pressed:
		_press_pointer(index, pos)
	else:
		_release_pointer(index, pos, true)


func _press_pointer(index: int, pos: Vector2) -> void:
	if _owners.has(index):
		_release_pointer(index, pos, false)
	var owner: int = _claim_owner(index, pos)
	_owners[index] = owner
	_pointer_positions[index] = pos


func _handle_drag(event: InputEventScreenDrag) -> void:
	_move_pointer(event.index, event.position, event.relative)


func _move_pointer(index: int, pos: Vector2, relative: Vector2) -> void:
	if not _owners.has(index):
		return
	var owner: int = _owners[index]
	var prev_pos: Vector2 = _pointer_positions.get(index, pos)
	var delta: Vector2 = pos - prev_pos
	if delta.is_zero_approx() and not relative.is_zero_approx():
		delta = relative
	match owner:
		_Owner.JOYSTICK:
			_pointer_positions[index] = pos
			_update_joystick(pos)
		_Owner.PRIMARY:
			_pointer_positions[index] = pos
			_update_primary_drag(pos)
		_Owner.WING:
			_pointer_positions[index] = pos
			_slide_switch(pos)
		_Owner.CAMERA:
			_update_camera_drag(index, pos, delta)
		_:
			_pointer_positions[index] = pos


func _claim_owner(index: int, pos: Vector2) -> int:
	if on_primary(pos):
		if _primary_id != -1:
			return _Owner.IGNORED
		_primary_id = index
		_primary_start_pos = pos
		_primary_pos = pos
		_primary_hold_time = 0.0
		_primary_takeoff_sent = false
		_primary_dragged = false
		_climb_zero_y = pos.y
		_descending = false
		if _diving:
			_primary_mode = _PrimaryMode.DIVE_HOLD
		elif _swimming:
			_primary_mode = _PrimaryMode.SWIM_HOLD
		elif not _flying:
			_primary_mode = _PrimaryMode.GROUND_HOLD
		elif not _open_wing:
			_primary_mode = _PrimaryMode.CLIMB
		else:
			_primary_mode = _PrimaryMode.THRUST
		_push_primary()
		_mark_dirty()
		return _Owner.PRIMARY
	if has_side_button() and on_wing(pos):
		if _wing_id != -1:
			return _Owner.IGNORED
		_wing_id = index
		_wing_valid = true
		_wing_start = pos
		_mark_dirty()
		return _Owner.WING
	if _joy_zone.has_point(pos):
		if _joy_id != -1:
			return _Owner.IGNORED
		_joy_id = index
		_joy_origin = pos
		_joy_knob = pos
		_trail.clear()
		_trail.append(Vector3(pos.x, pos.y, _clock))
		if intent != null:
			intent.move = Vector2.ZERO
		_mark_dirty()
		return _Owner.JOYSTICK
	if _is_in_camera_side(pos):
		if not _camera_ids.has(index):
			_camera_ids.append(index)
		return _Owner.CAMERA
	return _Owner.IGNORED


func _is_in_camera_side(pos: Vector2) -> bool:
	if mirrored:
		return pos.x <= _joy_zone.position.x
	return pos.x >= _joy_zone.end.x


func _release_pointer(index: int, pos: Vector2, allow_tap: bool) -> void:
	if not _owners.has(index):
		return
	var owner: int = _owners[index]
	_owners.erase(index)
	_pointer_positions.erase(index)
	match owner:
		_Owner.JOYSTICK:
			if _joy_id == index:
				_joy_id = -1
				if intent != null:
					intent.move = Vector2.ZERO
				_mark_dirty()
		_Owner.PRIMARY:
			if _primary_id == index:
				var quick: bool = allow_tap and not _primary_takeoff_sent and _primary_hold_time < TAP_SEC and not _primary_dragged
				if intent != null:
					match _primary_mode:
						_PrimaryMode.GROUND_HOLD:
							if allow_tap and not _primary_takeoff_sent:
								intent.request_jump()
						_PrimaryMode.SWIM_HOLD:
							if allow_tap and not _primary_takeoff_sent:
								intent.request_jump()
						_PrimaryMode.CLIMB:
							intent.climb = 0.0
							if quick:
								intent.request_flap()
						_PrimaryMode.THRUST:
							intent.thrust = false
							if quick:
								intent.request_flap()
						_PrimaryMode.DIVE_HOLD:
							intent.climb = 0.0
							if quick:
								intent.request_jump()
				_end_primary()
				_mark_dirty()
		_Owner.WING:
			if _wing_id == index:
				if allow_tap and _wing_valid and intent != null and on_wing(pos, ARC_SLACK):
					if _side_action() == "wing":
						_flip_wing()
					elif _side_action() == "leap":
						intent.request_takeoff()
				_wing_id = -1
				_wing_valid = false
				_mark_dirty()
		_Owner.CAMERA:
			_camera_ids.erase(index)


func _update_joystick(pos: Vector2) -> void:
	var offset: Vector2 = pos - _joy_origin
	var dist: float = offset.length()
	if dist > _joy_radius and dist > 0.0:
		var dir: Vector2 = offset / dist
		_joy_origin = pos - dir * _joy_radius
		offset = dir * _joy_radius
		dist = _joy_radius
	_joy_knob = pos
	if _trail.is_empty() or pos.distance_to(Vector2(_trail[-1].x, _trail[-1].y)) >= TRAIL_STEP * _ui_scale:
		_trail.append(Vector3(pos.x, pos.y, _clock))
	var norm: float = clampf(dist / _joy_radius, 0.0, 1.0) if _joy_radius > 0.0 else 0.0
	if intent != null:
		if norm <= JOY_DEADZONE or dist <= 0.0:
			intent.move = Vector2.ZERO
		else:
			var scaled: float = (norm - JOY_DEADZONE) / (1.0 - JOY_DEADZONE)
			var dir: Vector2 = offset / dist
			intent.move = Vector2(dir.x, -dir.y) * scaled
	_mark_dirty()


func _update_primary_drag(pos: Vector2) -> void:
	_primary_pos = pos
	match _primary_mode:
		_PrimaryMode.GROUND_HOLD, _PrimaryMode.SWIM_HOLD:
			if _wants_takeoff():
				_trigger_takeoff()
		_PrimaryMode.CLIMB:
			_update_lift(pos.y)
			_mark_dirty()
		_PrimaryMode.DIVE_HOLD:
			if absf(pos.y - _climb_zero_y) > CLIMB_DEADZONE_BASE * _ui_scale:
				_primary_dragged = true
			_update_climb(pos.y)
			_mark_dirty()


func _wants_takeoff() -> bool:
	if _primary_takeoff_sent:
		return false
	if _primary_hold_time >= PlayerIntent.TAKEOFF_HOLD_SEC:
		return true
	var moved: Vector2 = _primary_pos - _primary_start_pos
	return _primary_hold_time >= TAP_SEC and -moved.y > maxf(TAKEOFF_SWIPE_BASE * _ui_scale, absf(moved.x))


func _trigger_takeoff() -> void:
	_primary_takeoff_sent = true
	_takeoff_pos = _primary_pos
	if intent != null:
		intent.request_takeoff()
	_mark_dirty()


func _push_primary() -> void:
	if intent == null:
		return
	if _primary_mode == _PrimaryMode.THRUST:
		intent.thrust = true
	elif _primary_mode == _PrimaryMode.CLIMB:
		_update_lift(_primary_pos.y)


func _update_lift(pos_y: float) -> void:
	if intent == null:
		return
	var down: float = (pos_y - _climb_zero_y) / _ui_scale
	if down > DESCEND_ENTER:
		_descending = true
		_primary_dragged = true
	elif down < DESCEND_LEAVE:
		_descending = false
	intent.climb = -clampf(remap(down, DESCEND_ENTER, DESCEND_FULL, 0.35, 1.0), 0.35, 1.0) if _descending else 1.0


func _slide_switch(pos: Vector2) -> void:
	if not _wing_valid or _side_action() != "wing":
		return
	var moved: float = pos.y - _wing_start.y
	if absf(moved) < SWITCH_SLIDE * _ui_scale:
		return
	_wing_valid = false
	if (moved < 0.0) != _open_wing:
		_flip_wing()


func _flip_wing() -> void:
	if _wing_wait > 0.0 or intent == null:
		return
	_wing_wait = SWITCH_REST
	intent.request_toggle_wing()


func _update_climb(pos_y: float) -> void:
	if intent == null:
		return
	var dy: float = _climb_zero_y - pos_y
	var deadzone: float = CLIMB_DEADZONE_BASE * _ui_scale
	var full_range: float = CLIMB_RANGE_BASE * _ui_scale
	var abs_dy: float = absf(dy)
	if abs_dy <= deadzone or full_range <= deadzone:
		intent.climb = 0.0
		return
	var mag: float = clampf((abs_dy - deadzone) / (full_range - deadzone), 0.0, 1.0)
	intent.climb = mag if dy > 0.0 else -mag


func _update_camera_drag(index: int, pos: Vector2, delta: Vector2) -> void:
	if _camera_ids.size() >= 2:
		var id_a: int = _camera_ids[0]
		var id_b: int = _camera_ids[1]
		var old_a: Vector2 = _pointer_positions.get(id_a, Vector2.ZERO)
		var old_b: Vector2 = _pointer_positions.get(id_b, Vector2.ZERO)
		var old_dist: float = old_a.distance_to(old_b)
		_pointer_positions[index] = pos
		if index == id_a or index == id_b:
			var new_a: Vector2 = _pointer_positions.get(id_a, Vector2.ZERO)
			var new_b: Vector2 = _pointer_positions.get(id_b, Vector2.ZERO)
			var new_dist: float = new_a.distance_to(new_b)
			if intent != null:
				intent.zoom -= (new_dist - old_dist) * zoom_sensitivity
	else:
		_pointer_positions[index] = pos
		if intent != null:
			intent.look += Vector2(delta.x, -delta.y) * look_sensitivity


func _mark_dirty() -> void:
	if _canvas == null:
		return
	_redraw_requests += 1
	_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	if not hud_visible or _canvas == null:
		return
	_draw_trail()
	_draw_guides()
	if has_side_button():
		_draw_wing_button()
	_draw_primary_button()


static func pencil_line(canvas: CanvasItem, points: PackedVector2Array, strength: float = 1.0) -> void:
	canvas.draw_polyline(points, Color(SoftTheme.PAPER, 0.44 * strength), 2.5, true)
	canvas.draw_polyline(points, Color(SoftTheme.INK, 0.62 * strength), 1.1, true)


static func gold_bead(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_circle(at, 3.1, Color(SoftTheme.INK, 0.38), true, -1.0, true)
	canvas.draw_circle(at, 2.5, SoftTheme.GOLD, true, -1.0, true)
	canvas.draw_circle(at + Vector2(-0.65, -0.8), 1.0, SoftTheme.PAPER, true, -1.0, true)


static func gold_arc(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	var arc := PackedVector2Array()
	for i: int in 17:
		arc.append(center + Vector2.from_angle(0.92 + i * 0.081) * radius)
	canvas.draw_polyline(arc, Color(SoftTheme.GOLD, 0.90), 2.1, true)
	gold_bead(canvas, arc[0])


func _guide_arc(start: Vector2, end: Vector2, bend: Vector2) -> void:
	var control := start.lerp(end, 0.5) + bend
	var points := PackedVector2Array()
	for i: int in 21:
		var t := i / 20.0
		points.append(start.lerp(control, t).lerp(control.lerp(end, t), t))
	for i: int in range(0, 20, 3):
		pencil_line(_canvas, points.slice(i, i + 3), 0.78)
		if i == 9:
			gold_bead(_canvas, points[i])
	gold_bead(_canvas, start)
	gold_bead(_canvas, end)


func _draw_guides() -> void:
	var side := -1.0 if mirrored else 1.0
	var unit := Vector2(side, 1.0) * _ui_scale
	var wing := get_wing_center()
	if context_guide:
		var start := get_context_center() + Vector2(0.36 * side, -0.933) * ORB_RADIUS
		if _flying:
			_guide_arc(start, wing - Vector2(SWITCH_TRACK.x * 0.5, 0.0) * unit, Vector2(-42, -48) * unit)
		elif _swimming:
			_guide_arc(start, wing + Vector2(-40, 21) * unit, Vector2(-16, -21) * unit)
		else:
			_guide_arc(start, _primary_center + Vector2(-45, -69) * unit, Vector2(-6, -37) * unit)
	if has_side_button():
		var offset := Vector2(0.0, SWITCH_TRACK.y * 0.5) if _flying else Vector2(37, 26)
		_guide_arc(wing + offset * unit, _primary_center + Vector2(60, -56) * unit, Vector2(14, 2) * unit)


func _draw_trail() -> void:
	for i: int in range(1, _trail.size()):
		var life: float = clampf(1.0 - (_clock - _trail[i].z) / TRAIL_SEC, 0.0, 1.0)
		var from := Vector2(_trail[i - 1].x, _trail[i - 1].y)
		var to := Vector2(_trail[i].x, _trail[i].y)
		_canvas.draw_line(from, to, Color(SoftTheme.SAGE, 0.52 * life), (6.0 * life + 2.0) * _ui_scale, true)
		_canvas.draw_line(from, to, Color(SoftTheme.PAPER, 0.87 * life), (3.0 * life + 1.0) * _ui_scale, true)
	if _joy_id == -1:
		return
	var way: Vector2 = _joy_knob - _joy_origin
	if way.length() > 1.0:
		var side: Vector2 = way.normalized().orthogonal() * 6.0 * _ui_scale
		_canvas.draw_polygon(PackedVector2Array([_joy_origin, _joy_knob + side, _joy_knob - side]), PackedColorArray([Color(SoftTheme.PAPER, 0.08), Color(SoftTheme.PAPER, 0.74), Color(SoftTheme.GOLD, 0.80)]))
	_canvas.draw_circle(_joy_origin, 3.0 * _ui_scale, Color(SoftTheme.PAPER, 0.84), true, -1.0, true)
	var size := Vector2.ONE * 41.0 * _ui_scale
	_canvas.draw_texture_rect(SoftTheme.glyph("trail_tip", true), Rect2(_joy_knob - size * 0.5, size), false)


func _stamp(plate: String, body: Rect2, tone: Color = Color.WHITE) -> void:
	var area: Rect2 = body.grow(SoftTheme.PAD * _ui_scale)
	if mirrored:
		area.size.x = -area.size.x
	_canvas.draw_texture_rect(SoftTheme.slab(plate), area, false, tone)


func primary_icon() -> String:
	if _diving:
		return "surface"
	if _swimming:
		return "dive"
	if not _flying:
		return "ledge" if ledge_near else "jump"
	if not _open_wing:
		return "descend" if _primary_id != -1 and _descending else "climb"
	if intent != null and intent.thrust:
		return "thrust"
	return "flap"


func side_icon() -> String:
	if _swimming:
		return "leap"
	return "wing_close" if _open_wing else "wing_open"


func _draw_button(plate: String, body: Rect2, center: Vector2, side: float, pressed: bool, icon: String) -> void:
	_stamp(plate + ("_on" if pressed else ""), body, Color(Color.WHITE, 0.98 if pressed else 0.85))
	if pressed:
		center.y += SoftTheme.sink(SoftTheme.SHAPE_DEPTH[plate]) * _ui_scale
	var reach: Vector2 = Vector2.ONE * side * _ui_scale
	_canvas.draw_texture_rect(SoftTheme.glyph(icon, pressed), Rect2(center - reach * 0.5, reach), false)


func _draw_primary_button() -> void:
	_draw_button("disc", _body_rect(PRIMARY_BODY), _primary_center, 98.0, _primary_id != -1, primary_icon())
	if _primary_id < 0 or intent == null:
		return
	var center: Vector2 = _primary_center + Vector2.DOWN * SoftTheme.sink(SoftTheme.SHAPE_DEPTH["disc"]) * _ui_scale
	if _primary_mode == _PrimaryMode.CLIMB or _primary_mode == _PrimaryMode.DIVE_HOLD:
		var edge: Vector2 = center + Vector2.RIGHT * (-1.0 if mirrored else 1.0) * _primary_radius * 0.73
		var span: Vector2 = Vector2.DOWN * _primary_radius * 0.41
		pencil_line(_canvas, PackedVector2Array([edge - span, edge + span]))
		gold_bead(_canvas, edge - span * intent.climb)
	elif _primary_mode in [_PrimaryMode.GROUND_HOLD, _PrimaryMode.SWIM_HOLD]:
		var t: float = minf(_primary_hold_time / PlayerIntent.TAKEOFF_HOLD_SEC, 1.0)
		if t > 0.0 and t < 1.0:
			_canvas.draw_arc(center, _primary_radius * 0.84, -PI * 0.5, TAU * t - PI * 0.5, 48, SoftTheme.GOLD, 2.5 * _ui_scale, true)


func _draw_wing_button() -> void:
	if _flying:
		_draw_switch()
		return
	_draw_button("arc_top", _body_rect(TOP_BODY), get_wing_center() + Vector2.DOWN * 2.0 * _ui_scale, 78.0, _wing_id != -1, side_icon())


func _draw_switch() -> void:
	var center: Vector2 = _switch_rect().get_center()
	var size: Vector2 = SWITCH_TRACK * _ui_scale
	_canvas.draw_texture_rect(SoftTheme.slab("wing_track_on" if _open_wing else "wing_track"), Rect2(center - size * 0.5, size), false)
	var travel: float = (SWITCH_TRACK.y - SWITCH_TRACK.x) * 0.5 * _ui_scale
	var at: Vector2 = center + Vector2.DOWN * (-travel if _open_wing else travel)
	SoftTheme.knob(_canvas.get_canvas_item(), at, 76.0 * _ui_scale, Color(SoftTheme.SAGE, 0.86))
	gold_arc(_canvas, at, 25.0 * _ui_scale)
	gold_arc(_canvas, at, 30.0 * _ui_scale)
	# 上端代表展開，下端代表收攏，拇指所選的一端有亮色襯底。
	for opened: bool in [false, true]:
		var selected: bool = opened == _open_wing
		var tip := center + Vector2.DOWN * (-travel if opened else travel)
		var reach := Vector2.ONE * (49.0 if selected else 40.0) * _ui_scale
		var tint := Color.WHITE if selected else Color(Color.WHITE, 0.72)
		_canvas.draw_texture_rect(SoftTheme.glyph("wing_open" if opened else "wing_close", selected), Rect2(tip - reach * 0.5, reach), false, tint)
