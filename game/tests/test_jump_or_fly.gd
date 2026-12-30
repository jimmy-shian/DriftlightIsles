extends SceneTree

const TAPS: Array[float] = [0.08, 0.2, 0.35, 0.45]
const TILT: float = 24.0

var _failures: int = 0
var _checks: int = 0
var _scene: MilestoneOne
var _player: Player
var _touch: TouchControls


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _steps(60)
	_player = _scene.player
	_touch = _scene.touch
	await _running_taps()
	await _flicks()
	await _keyboard()
	await _long_press()
	await _clear_swipe()
	print("TEST_JUMP_OR_FLY checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _check(good: bool, label: String, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	_touch._input(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	_touch._input(event)


func _stand(yaw: float) -> void:
	_touch.release_all()
	_player.global_position = _scene.world.point("spawn")
	_player.velocity = Vector3.ZERO
	_player._enter_closed()
	_player._set_state(Player.State.GROUND)
	_player.clear_stranded()
	_player.reset_physics_interpolation()
	_scene.follow.yaw = yaw
	await _steps(30)


func _run_ahead() -> void:
	var joy: Vector2 = _touch.get_joystick_zone().get_center()
	_finger(0, joy, true)
	_drag(0, joy + Vector2(0.0, -140.0))


func _running_taps() -> void:
	var fastest: float = 0.0
	var jumps: int = 0
	var slopes: float = 1.0
	var steps: Array[float] = []
	for turn: int in 8:
		await _stand(TAU * turn / 8.0)
		_run_ahead()
		await _steps(24)
		var flew: Array[float] = []
		for hold: float in TAPS:
			var primary: Vector2 = _touch.get_primary_center()
			var from: float = _player.global_position.y
			_finger(1, primary, true)
			var frames: int = roundi(hold * 60.0)
			for i: int in frames:
				_drag(1, primary + Vector2(0.0, -TILT * (i + 1) / frames))
				await _steps(1)
				if _player.is_flying():
					flew.append(hold)
					break
			_finger(1, primary + Vector2(0.0, -TILT), false)
			var jumped: bool = false
			for i: int in 60:
				await _steps(1)
				jumped = jumped or _player.state == Player.State.JUMP
				if _player.is_flying() and not flew.has(hold) and _player.stranded == Player.Stranded.NONE:
					flew.append(hold)
				if _player.is_on_floor():
					slopes = minf(slopes, _player.get_floor_normal().y)
					fastest = maxf(fastest, _player.horizontal_speed())
			jumps += 1 if jumped else 0
			steps.append(_player.global_position.y - from)
		_check(flew.is_empty(), "往前跑點跳不會飛 方向 %d" % turn, flew)
	_check(jumps >= TAPS.size() * 6, "點跳會跳起來", jumps)
	_check(fastest > 5.0 and fastest <= 5.45, "奔跑速度維持 5.4", fastest)
	print("RUN fastest ", snappedf(fastest, 0.01), " steepest ", snappedf(rad_to_deg(acos(clampf(slopes, -1.0, 1.0))), 0.1), " height ", snappedf(steps.min(), 0.01), " ", snappedf(steps.max(), 0.01), " jumps ", jumps)


func _flicks() -> void:
	for lift: float in [40.0, 60.0, 130.0]:
		await _stand(0.0)
		_run_ahead()
		await _steps(12)
		var primary: Vector2 = _touch.get_primary_center()
		_finger(1, primary, true)
		await _steps(3)
		_drag(1, primary + Vector2(0.0, -lift))
		await _steps(3)
		_finger(1, primary + Vector2(0.0, -lift), false)
		var jumped: bool = false
		for i: int in 20:
			await _steps(1)
			jumped = jumped or _player.state == Player.State.JUMP
		_check(jumped and not _player.is_flying(), "快速點一下帶滑動仍是跳 %.0f" % lift, _player.state)


func _space(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.keycode = KEY_SPACE
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _keyboard() -> void:
	for hold: float in TAPS:
		await _stand(0.0)
		_run_ahead()
		await _steps(12)
		_space(true)
		await _steps(roundi(hold * 60.0))
		_space(false)
		var jumped: bool = false
		for i: int in 20:
			await _steps(1)
			jumped = jumped or _player.state == Player.State.JUMP
		_check(jumped and not _player.is_flying(), "空白鍵點 %.2f 秒是跳" % hold, _player.state)


func _long_press() -> void:
	await _stand(0.0)
	var primary: Vector2 = _touch.get_primary_center()
	_finger(1, primary, true)
	await _steps(45)
	_check(_player.is_flying(), "長按 0.75 秒起飛", _player.state)
	_finger(1, primary, false)
	await _stand(0.0)
	_space(true)
	await _steps(45)
	_check(_player.is_flying(), "空白鍵長按 0.75 秒起飛", _player.state)
	_space(false)
	await _steps(2)


func _clear_swipe() -> void:
	await _stand(0.0)
	var primary: Vector2 = _touch.get_primary_center()
	_finger(1, primary, true)
	_drag(1, primary + Vector2(0.0, -130.0))
	await _steps(20)
	_check(_player.is_flying(), "按住並明確上滑可提早起飛", _player.state)
	_finger(1, primary + Vector2(0.0, -130.0), false)
