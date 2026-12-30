extends SceneTree

var _failures: int = 0
var _checks: int = 0
var _scene: MilestoneOne
var _player: Player
var _touch: TouchControls
var _hud: GameHud


func _initialize() -> void:
	_run()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _frames(20)
	_player = _scene.player
	_touch = _scene.touch
	_hud = _scene.gameplay.hud
	await _mouse_movement()
	await _mouse_flight()
	await _mouse_camera()
	await _keys()
	await _context_after_instrument()
	await _build_tap()
	print("PLAY checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _check(good: bool, label: String, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * 60.0))


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	_send(event)


func _move(at: Vector2, mask: int) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = mask
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	_send(event)


func _click(at: Vector2) -> void:
	_move(at, 0)
	_mouse(at, true)
	await _frames(3)
	_mouse(at, false)
	await _frames(6)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		_send(event)
		await _frames(3)


func _ground(at: Vector3 = Vector3.INF) -> void:
	_touch.release_all()
	_player.global_position = at if at.is_finite() else _scene.world.point("spawn")
	_player.velocity = Vector3.ZERO
	_player._enter_closed()
	_player._set_state(Player.State.GROUND)
	_player.reset_physics_interpolation()
	await _seconds(0.8)


func _mouse_movement() -> void:
	await _ground()
	var start: Vector3 = _player.global_position
	var at := Vector2(220.0, 500.0)
	_move(at, 0)
	_mouse(at, true)
	_move(at + Vector2(0.0, -130.0), MOUSE_BUTTON_MASK_LEFT)
	await _seconds(0.6)
	_check(_player.global_position.distance_to(start) > 1.0, "mouse joystick walks", _player.global_position)
	_mouse(at + Vector2(0.0, -130.0), false)
	await _frames(3)
	_check(_player.intent.move == Vector2.ZERO, "mouse release stops walking", _player.intent.move)
	await _ground()
	await _click(_touch.get_primary_center())
	_check(_player.state == Player.State.JUMP, "mouse click jumps", _player.state)
	await _ground()
	_mouse(_touch.get_primary_center(), true)
	await _seconds(0.35)
	_mouse(_touch.get_primary_center(), false)
	await _frames(6)
	_check(_player.state == Player.State.JUMP, "slow mouse press still jumps", _player.state)


func _mouse_flight() -> void:
	await _ground()
	var primary: Vector2 = _touch.get_primary_center()
	_move(primary, 0)
	_mouse(primary, true)
	await _seconds(1.0)
	_mouse(primary, false)
	await _seconds(0.5)
	_check(_player.is_flying(), "mouse hold takes off", _player.state)
	await _click(_touch.get_wing_center())
	_check(_player.state == Player.State.OPEN_WING, "mouse opens wing", _player.state)
	await create_timer(TouchControls.SWITCH_REST + 0.1).timeout
	await _click(_touch.get_wing_center())
	_check(_player.state != Player.State.OPEN_WING and _player.is_flying(), "mouse closes wing", _player.state)


func _mouse_camera() -> void:
	await _ground()
	var yaw: float = _scene.follow.yaw
	var at := Vector2(900.0, 300.0)
	_move(at, 0)
	_mouse(at, true)
	_move(at + Vector2(-200.0, 0.0), MOUSE_BUTTON_MASK_LEFT)
	await _frames(4)
	_mouse(at + Vector2(-200.0, 0.0), false)
	await _frames(3)
	_check(absf(angle_difference(yaw, _scene.follow.yaw)) > 0.3, "mouse drag turns camera", _scene.follow.yaw)
	_check(_touch._owners.is_empty(), "no pointer left behind", _touch._owners)


func _keys() -> void:
	await _ground()
	await _key(KEY_I)
	_check(_hud._bag_panel.visible, "I opens bag")
	await _key(KEY_I)
	_check(not _hud._bag_panel.visible, "I closes bag")
	await _key(KEY_O)
	_check(_hud.overlay_open(), "O opens settings")
	var at: Vector2 = _touch.get_primary_center()
	await _click(Vector2(40.0, at.y))
	_check(_touch._owners.is_empty(), "panel blocks joystick", _touch._owners)
	await _key(KEY_O)
	_check(not _hud.overlay_open(), "O closes settings")


func _context_after_instrument() -> void:
	_scene.gameplay.inventory.hold("sky_lyre")
	await _ground(_hud.instrument_point + Vector3(1.5, 0.5, 0.0))
	var context: Button = _hud._context
	var presses: Array[int] = [0]
	context.button_down.connect(func() -> void: presses[0] += 1)
	await _click(context.get_global_rect().get_center())
	_check(_hud.instrument().visible, "mouse opens instrument")
	await _click(_hud.instrument().close_button.get_global_rect().get_center())
	_check(not _hud.instrument().visible, "mouse closes instrument")
	await _click(context.get_global_rect().get_center())
	_check(presses[0] == 2 and _hud.instrument().visible, "context button answers the next click", presses[0])
	await _click(_hud.instrument().close_button.get_global_rect().get_center())


func _build_tap() -> void:
	_scene.gameplay.inventory.hold("")
	await _ground()
	await _key(KEY_B)
	_hud.build.begin(BuildCatalog.ORDER[0])
	await _frames(4)
	await _click(_touch.get_primary_center())
	_check(not _hud.build._fixed, "jump button does not aim the build")
	await _seconds(1.0)
	var forward: Vector3 = -_player.get_viewport().get_camera_3d().global_basis.z
	var floor_at: Vector3 = _player.global_position + Vector3(forward.x, 0.0, forward.z).normalized() * 3.0
	await _click(_player.get_viewport().get_camera_3d().unproject_position(floor_at))
	_check(_hud.build._fixed, "mouse tap on ground aims the build")
	await _key(KEY_B)
