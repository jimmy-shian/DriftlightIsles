extends SceneTree

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var intent := PlayerIntent.new()
	var tc := TouchControls.new()
	tc.intent = intent
	root.add_child(tc)
	await process_frame
	tc.set_process(false)

	_test_joystick(tc, intent)
	_test_joystick_and_camera_simultaneous(tc, intent)
	_test_tap_jump(tc, intent)
	_test_hold_takeoff_and_climb(tc, intent)
	_test_swipe_takeoff_and_climb_zero(tc, intent)
	_test_quick_flick_jumps(tc, intent)
	_test_closed_wing_climb(tc, intent)
	_test_open_wing_thrust_and_state_lock(tc, intent)
	_test_water_modes(tc, intent)
	_test_wing_button(tc, intent)
	_test_primary_drag_no_camera(tc, intent)
	_test_cancel_and_focus_loss(tc, intent)
	_test_hidden_hud_hotzones(tc, intent)
	_test_mirrored_and_no_idle_redraw(tc)
	await _test_desktop_no_clobber(intent)

	tc.queue_free()
	print("TEST_TOUCH PASSED" if failures == 0 else "TEST_TOUCH FAILED %d" % failures)
	quit(1 if failures > 0 else 0)


func _test_joystick(tc: TouchControls, intent: PlayerIntent) -> void:
	var start: Vector2 = tc.get_joystick_zone().get_center()
	_touch(tc, 0, start, true)
	_check(intent.move == Vector2.ZERO, "joystick starts zero")
	_drag(tc, 0, start + Vector2(0.0, -8.0))
	_check(intent.move == Vector2.ZERO, "joystick deadzone filters small drag")
	_drag(tc, 0, start + Vector2(0.0, -96.0))
	_check(intent.move.y > 0.99 and absf(intent.move.x) < 0.01, "joystick up outputs +y")
	_drag(tc, 0, start + Vector2(96.0, 0.0))
	_check(intent.move.x > 0.99 and absf(intent.move.y) < 0.01, "joystick right outputs +x")
	_drag(tc, 0, start + Vector2(180.0, 0.0))
	_check(absf(intent.move.length() - 1.0) < 0.01, "joystick clamped at unit length")
	_drag(tc, 0, start + Vector2(135.0, 0.0))
	_check(intent.move.x > 0.35 and intent.move.x < 0.55, "joystick origin follows beyond radius")
	_touch(tc, 0, start + Vector2(135.0, 0.0), false)
	_check(intent.move == Vector2.ZERO, "joystick resets on release")


func _test_joystick_and_camera_simultaneous(tc: TouchControls, intent: PlayerIntent) -> void:
	var joy_start: Vector2 = tc.get_joystick_zone().get_center()
	var cam_a := Vector2(800.0, 300.0)
	var cam_b := Vector2(700.0, 250.0)
	_touch(tc, 0, joy_start, true)
	_drag(tc, 0, joy_start + Vector2(0.0, -130.0))
	_touch(tc, 1, cam_a, true)
	_drag(tc, 1, cam_a + Vector2(100.0, -50.0))
	var look: Vector2 = intent.take_look()
	_check(intent.move.y > 0.99, "joystick stays active during camera drag")
	_check(look.x > 0.4 and look.y > 0.2, "camera drag outputs +x right and +y up")
	_touch(tc, 2, cam_b, true)
	_drag(tc, 2, cam_b + Vector2(-60.0, 0.0))
	var zoom_in: float = intent.take_zoom()
	_check(zoom_in < 0.0, "pinch spread zooms in (negative)")
	_check(intent.take_look() == Vector2.ZERO, "two-finger pinch does not rotate camera")
	_touch(tc, 2, cam_b + Vector2(-60.0, 0.0), false)
	_touch(tc, 1, cam_a + Vector2(100.0, -50.0), false)
	_touch(tc, 0, joy_start + Vector2(0.0, -130.0), false)
	_check(intent.move == Vector2.ZERO, "simultaneous release clears move")


func _test_tap_jump(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(false, false)
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	_check(not intent.take_jump(), "jump waits for release")
	tc._process(0.10)
	_check(not intent.take_takeoff(), "short hold does not trigger takeoff")
	_touch(tc, 0, primary, false)
	_check(intent.take_jump(), "tap primary triggers jump on release")
	_check(not intent.take_takeoff(), "tap primary does not trigger takeoff")


func _test_hold_takeoff_and_climb(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(false, false)
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	tc._process(0.50)
	_check(not intent.take_takeoff(), "takeoff waits until 0.55s")
	tc._process(0.06)
	_check(intent.take_takeoff(), "hold 0.55s triggers takeoff")
	tc._process(0.30)
	_check(not intent.take_takeoff(), "hold triggers takeoff only once")
	tc.set_flight(true, false)
	_check(is_equal_approx(intent.climb, 1.0), "same finger keeps rising after takeoff")
	_drag(tc, 0, primary + Vector2(0.0, -45.0))
	_check(is_equal_approx(intent.climb, 1.0), "sliding up keeps rising")
	_drag(tc, 0, primary + Vector2(0.0, 90.0))
	_check(absf(intent.climb + 1.0) < 0.01, "same finger drags climb down after takeoff")
	_check(tc.primary_icon() == "descend", "收翼下滑顯示下降箭頭")
	_touch(tc, 0, primary + Vector2(0.0, 90.0), false)
	_check(absf(intent.climb) < 0.001, "post-takeoff climb resets on release")
	_check(tc.primary_icon() == "climb", "放開後恢復上升提示")
	_check(not intent.take_jump(), "release after takeoff does not jump")


func _test_swipe_takeoff_and_climb_zero(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(false, false)
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	var takeoff_pt: Vector2 = primary + Vector2(0.0, -100.0)
	_drag(tc, 0, primary + Vector2(0.0, -60.0))
	tc._process(0.25)
	_check(not intent.take_takeoff(), "small upward drift does not take off")
	_drag(tc, 0, primary + Vector2(130.0, -100.0))
	_check(not intent.take_takeoff(), "sideways slide does not take off")
	_drag(tc, 0, takeoff_pt)
	_check(intent.take_takeoff(), "held upward swipe >96px triggers takeoff")
	tc.set_flight(true, false)
	_drag(tc, 0, takeoff_pt + Vector2(0.0, 36.0))
	_check(intent.climb < 0.0, "climb zero resets to takeoff finger position")
	_drag(tc, 0, takeoff_pt + Vector2(0.0, -45.0))
	_check(is_equal_approx(intent.climb, 1.0), "sliding back up rises again")
	_touch(tc, 0, takeoff_pt + Vector2(0.0, -45.0), false)
	_check(absf(intent.climb) < 0.001, "swipe climb resets on release")
	_check(not intent.take_jump(), "swipe takeoff release does not jump")


func _test_quick_flick_jumps(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(false, false)
	var primary: Vector2 = tc.get_primary_center()
	var end: Vector2 = primary + Vector2(0.0, -130.0)
	_touch(tc, 0, primary, true)
	tc._process(0.10)
	_drag(tc, 0, end)
	_check(not intent.take_takeoff(), "quick flick does not take off")
	_touch(tc, 0, end, false)
	_check(intent.take_jump() and not intent.take_takeoff(), "quick flick jumps on release")
	_touch(tc, 0, primary, true)
	_drag(tc, 0, end)
	tc._process(0.25)
	_check(intent.take_takeoff(), "swipe that stays held takes off early")
	_touch(tc, 0, end, false)
	intent.release_all()


func _test_closed_wing_climb(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(true, false)
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	_check(is_equal_approx(intent.climb, 1.0), "收翼按下立即上升")
	_drag(tc, 0, primary + Vector2(0.0, 28.0))
	_check(is_equal_approx(intent.climb, 1.0), "手指微移不會變成下降")
	_drag(tc, 0, primary + Vector2(0.0, 36.0))
	_check(intent.climb < -0.3 and intent.climb > -0.5, "往下滑開始緩降")
	_drag(tc, 0, primary + Vector2(0.0, 24.0))
	_check(intent.climb < 0.0, "門檻附近不會來回跳")
	_drag(tc, 0, primary + Vector2(0.0, 10.0))
	_check(is_equal_approx(intent.climb, 1.0), "滑回來恢復上升")
	_drag(tc, 0, primary + Vector2(0.0, 90.0))
	_check(is_equal_approx(intent.climb, -1.0), "滑到底全速下降")
	_touch(tc, 0, primary + Vector2(0.0, 90.0), false)
	_check(absf(intent.climb) < 0.001, "closed wing climb resets on release")


func _test_open_wing_thrust_and_state_lock(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(true, true)
	var count := tc.get_redraw_count()
	intent.thrust = true
	tc._process(0.016)
	tc._process(0.016)
	_check(tc.primary_icon() == "thrust" and tc.get_redraw_count() == count + 1, "鍵盤推進只重畫一次")
	intent.thrust = false
	tc._process(0.016)
	_check(tc.primary_icon() == "flap" and tc.get_redraw_count() == count + 2, "停止推進恢復拍翼圖示")
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	_check(intent.thrust, "展翼按下立即推進")
	tc._process(0.25)
	_check(intent.thrust, "open wing hold sets thrust true")
	_touch(tc, 0, primary, false)
	_check(not intent.thrust and not intent.take_flap(), "open wing release after hold sets thrust false without flap")
	_touch(tc, 0, primary, true)
	tc._process(0.05)
	_touch(tc, 0, primary, false)
	_check(intent.take_flap(), "open wing tap flaps")
	_touch(tc, 0, primary, true)
	tc._process(0.25)
	tc.set_flight(true, false)
	_check(not intent.thrust, "state change clears thrust immediately")
	_check(absf(intent.climb - 1.0) < 0.01, "held pointer remaps to climb after wing close")
	_touch(tc, 0, primary + Vector2(0.0, -80.0), false)
	_touch(tc, 0, primary, true)
	_touch(tc, 0, primary, false)
	_check(intent.take_flap(), "closed wing tap flaps")


func _test_water_modes(tc: TouchControls, intent: PlayerIntent) -> void:
	var primary: Vector2 = tc.get_primary_center()
	tc.set_water(true, false)
	_touch(tc, 0, primary, true)
	_touch(tc, 0, primary, false)
	_check(intent.take_jump(), "swim tap requests dive")
	_touch(tc, 0, primary, true)
	tc._process(0.60)
	_check(intent.take_takeoff(), "swim hold leaps")
	_touch(tc, 0, primary, false)
	_touch(tc, 0, primary, true)
	_drag(tc, 0, primary + Vector2(0.0, -100.0))
	tc._process(0.25)
	_check(intent.take_takeoff(), "swim swipe up leaps")
	tc.set_flight(true, false)
	tc.set_water(false, false)
	_drag(tc, 0, primary + Vector2(0.0, -160.0))
	_check(absf(intent.climb - 1.0) < 0.01, "same finger climbs after leaping")
	_touch(tc, 0, primary + Vector2(0.0, -120.0), false)
	tc.set_flight(false, false)
	tc.set_water(true, false)
	var side: Vector2 = tc.get_wing_center()
	_check(tc.has_side_button() and tc.side_icon() == "leap", "swim shows leap in the side slot")
	_touch(tc, 0, side, true)
	_touch(tc, 0, side, false)
	_check(intent.take_takeoff() and not intent.take_toggle_wing(), "side button leaps while swimming")
	_touch(tc, 0, side, true)
	tc.set_flight(true, false)
	_touch(tc, 0, side, false)
	_check(not intent.take_toggle_wing() and not intent.take_takeoff(), "side press is dropped when its action changes")
	tc.set_flight(false, false)
	tc.set_water(false, true)
	_check(not tc.has_side_button(), "no side button under water")
	_touch(tc, 0, primary, true)
	tc._process(0.25)
	_check(intent.climb > 0.9, "dive hold ascends")
	_touch(tc, 0, primary, false)
	_check(absf(intent.climb) < 0.001, "dive release stops ascending")
	_touch(tc, 0, primary, true)
	_drag(tc, 0, primary + Vector2(0.0, 80.0))
	tc._process(0.25)
	_check(intent.climb < -0.9, "dive swipe down descends")
	_touch(tc, 0, primary + Vector2(0.0, 80.0), false)
	tc.set_flight(true, false)
	tc.set_water(false, false)
	_check(tc.primary_icon() == "climb", "leaving water keeps flight mode")
	tc.set_flight(false, false)
	intent.release_all()


func _test_wing_button(tc: TouchControls, intent: PlayerIntent) -> void:
	var wing: Vector2 = tc.get_wing_center()
	tc.set_flight(false, false)
	_touch(tc, 0, wing, true)
	_touch(tc, 0, wing, false)
	_check(not intent.take_toggle_wing(), "wing button inactive on ground")
	tc.set_flight(true, false)
	wing = tc.get_wing_center()
	var primary: Vector2 = tc.get_primary_center()
	_check(wing.x > primary.x and wing.y < primary.y and tc.get_wing_rect().size.y > tc.get_wing_rect().size.x, "直式開關在飛行鍵右上方")
	tc._process(0.3)
	_touch(tc, 0, wing, true)
	_touch(tc, 0, wing, false)
	_check(intent.take_toggle_wing(), "wing button toggles in flight")
	_touch(tc, 0, wing, true)
	_touch(tc, 0, wing, false)
	_check(not intent.take_toggle_wing(), "連點只切換一次")
	tc._process(0.3)
	_touch(tc, 0, wing, true)
	_drag(tc, 0, wing + Vector2(0.0, 40.0))
	_touch(tc, 0, wing + Vector2(0.0, 40.0), false)
	_check(not intent.take_toggle_wing(), "收翼時往下滑維持收翼")
	_touch(tc, 0, wing, true)
	_drag(tc, 0, wing + Vector2(0.0, -30.0))
	_check(intent.take_toggle_wing(), "往上滑展翼")
	tc.set_flight(true, true)
	_drag(tc, 0, wing + Vector2(0.0, 40.0))
	_touch(tc, 0, wing, false)
	_check(not intent.take_toggle_wing(), "一次滑動只切換一次")
	tc._process(0.3)
	_touch(tc, 0, wing, true)
	_drag(tc, 0, wing + Vector2(0.0, 30.0))
	_touch(tc, 0, wing + Vector2(0.0, 30.0), false)
	_check(intent.take_toggle_wing(), "往下滑收翼")
	_touch(tc, 0, primary, true)
	_drag(tc, 0, wing)
	_touch(tc, 0, wing, false)
	_check(not intent.take_toggle_wing(), "從飛行鍵滑進開關不會切換")
	tc.set_flight(true, false)
	tc._process(0.3)


func _test_primary_drag_no_camera(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.set_flight(false, false)
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, primary, true)
	_drag(tc, 0, Vector2(700.0, 300.0))
	_check(intent.take_look() == Vector2.ZERO, "primary button drag never rotates camera")
	_touch(tc, 0, Vector2(700.0, 300.0), false)
	intent.release_all()


func _test_cancel_and_focus_loss(tc: TouchControls, intent: PlayerIntent) -> void:
	var joy_start: Vector2 = tc.get_joystick_zone().get_center()
	var primary: Vector2 = tc.get_primary_center()
	tc.set_flight(true, true)
	_touch(tc, 0, joy_start, true)
	_drag(tc, 0, joy_start + Vector2(0.0, -130.0))
	_touch(tc, 1, primary, true)
	_touch(tc, 2, Vector2(800.0, 300.0), true)
	_drag(tc, 2, Vector2(860.0, 280.0))
	_touch(tc, 1, primary, false, true)
	_check(intent.move == Vector2.ZERO and not intent.thrust and intent.look == Vector2.ZERO, "touch cancel releases all")

	_touch(tc, 0, joy_start, true)
	_drag(tc, 0, joy_start + Vector2(0.0, -130.0))
	_touch(tc, 1, primary, true)
	tc.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(intent.move == Vector2.ZERO and not intent.thrust, "focus out releases all")

	_touch(tc, 0, joy_start, true)
	_drag(tc, 0, joy_start + Vector2(0.0, -130.0))
	_touch(tc, 1, primary, true)
	tc.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(intent.move == Vector2.ZERO and not intent.thrust, "app paused releases all")


func _test_hidden_hud_hotzones(tc: TouchControls, intent: PlayerIntent) -> void:
	tc.hud_visible = false
	tc.set_flight(false, false)
	var joy_start: Vector2 = tc.get_joystick_zone().get_center()
	var primary: Vector2 = tc.get_primary_center()
	_touch(tc, 0, joy_start, true)
	_drag(tc, 0, joy_start + Vector2(0.0, -130.0))
	_check(intent.move.y > 0.99, "hidden hud joystick still works")
	_touch(tc, 0, joy_start + Vector2(0.0, -130.0), false)
	_touch(tc, 1, primary, true)
	_touch(tc, 1, primary, false)
	_check(intent.take_jump(), "hidden hud primary button still works")
	tc.set_flight(true, false)
	tc._process(0.3)
	var wing: Vector2 = tc.get_wing_center()
	_touch(tc, 1, wing, true)
	_touch(tc, 1, wing, false)
	_check(intent.take_toggle_wing(), "hidden hud wing button still works")
	tc.hud_visible = true


func _test_mirrored_and_no_idle_redraw(tc: TouchControls) -> void:
	var normal_primary_x: float = tc.get_primary_center().x
	tc.mirrored = true
	_check(tc.get_primary_center().x < normal_primary_x and tc.get_joystick_zone().position.x > 640.0, "mirrored swaps left and right zones")
	tc.mirrored = false
	tc._process(0.5)
	var before: int = tc.get_redraw_count()
	tc._process(0.016)
	tc._process(0.016)
	_check(tc.get_redraw_count() == before, "idle process does not trigger redraw")


func _test_desktop_no_clobber(intent: PlayerIntent) -> void:
	var dc := DesktopControls.new()
	dc.intent = intent
	root.add_child(dc)
	await process_frame
	dc.set_process(false)
	intent.move = Vector2(0.5, 0.5)
	intent.climb = 0.7
	intent.thrust = true
	dc._process(0.016)
	_check(intent.move == Vector2(0.5, 0.5) and absf(intent.climb - 0.7) < 0.001 and intent.thrust, "idle desktop controls do not overwrite touch intent")
	intent.release_all()
	dc.blocked = true
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	dc._input(wheel)
	_check(intent.zoom == 0.0, "desktop input waits behind a panel")
	dc.blocked = false
	dc._input(wheel)
	_check(intent.zoom < 0.0, "desktop input returns after closing")
	dc.queue_free()
	intent.release_all()


func _touch(tc: TouchControls, index: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	tc._input(ev)


func _drag(tc: TouchControls, index: int, pos: Vector2, rel: Vector2 = Vector2.ZERO) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = rel
	tc._input(ev)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)
	else:
		print("OK ", label)
