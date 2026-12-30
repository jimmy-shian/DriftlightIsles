extends SceneTree

const FIXED_DELTA: float = 1.0 / 60.0
const MAXIMUM_WALL_SECONDS: float = 150.0

var _world: Node3D
var _player: Player
var _failed: bool = false
var _started_usec: int = 0
var _old_physics_ticks: int = 60
var _old_time_scale: float = 1.0
var _old_max_fps: int = 0


func _initialize() -> void:
	_old_physics_ticks = Engine.physics_ticks_per_second
	_old_time_scale = Engine.time_scale
	_old_max_fps = Engine.max_fps
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	_started_usec = Time.get_ticks_usec()
	call_deferred("_run")


func _run() -> void:
	_world = Node3D.new()
	_world.name = "TestWorld"
	root.add_child(_world)
	_add_box(Vector3(0.0, -0.5, 0.0), Vector3(160.0, 1.0, 160.0), Vector3.ZERO)
	_add_box(Vector3(25.0, 8.0, 0.0), Vector3(1.0, 16.0, 50.0), Vector3.ZERO)
	_add_box(Vector3(-30.0, 0.4, -25.0), Vector3(8.0, 0.5, 8.0), Vector3(deg_to_rad(20.0), 0.0, 0.0))
	_add_box(Vector3(-10.0, 0.15, -4.0), Vector3(4.0, 0.3, 3.0), Vector3.ZERO)
	await _test_ground_speeds()
	await _test_jump()
	await _test_coyote()
	await _test_takeoff_hover()
	await _test_hover_return()
	await _test_open_flight()
	await _test_pitch_and_flap()
	await _test_release_hover()
	await _test_closed_vertical()
	await _test_water()
	await _test_camera_independence()
	await _test_closed_landing()
	await _test_wall_slide()
	await _test_soft_floor()
	await _test_step()
	_finish()


func _add_box(position_value: Vector3, size_value: Vector3, rotation_value: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 2
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size_value
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	_world.add_child(body)
	body.global_position = position_value
	body.rotation = rotation_value


func _spawn(position_value: Vector3) -> void:
	if is_instance_valid(_player):
		_player.free()
	_player = Player.new()
	_player.name = "Player"
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.85
	_player.add_child(collision)
	var visual: Node3D = Node3D.new()
	visual.name = "Visual"
	_player.add_child(visual)
	_player.visual = visual
	_world.add_child(_player)
	_player.global_position = position_value
	_player.set_physics_process(false)
	_player.reset_physics_interpolation()


func _step(count: int) -> void:
	for index: int in range(count):
		await physics_frame
		if _wall_seconds() >= MAXIMUM_WALL_SECONDS:
			print("FAIL 測試超過時間限制")
			_restore_engine()
			quit(1)
			return
		_player._physics_process(FIXED_DELTA)


func _wall_seconds() -> float:
	return float(Time.get_ticks_usec() - _started_usec) / 1000000.0


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	print("FAIL " + message)


func _expect_range(value: float, minimum: float, maximum: float, message: String) -> void:
	_expect(value >= minimum and value <= maximum, "%s：%.5f，預期 %.5f～%.5f" % [message, value, minimum, maximum])


func _test_ground_speeds() -> void:
	_spawn(Vector3(0.0, 0.05, 10.0))
	await _step(15)
	_expect(_player.is_on_floor(), "地板碰撞未建立")
	_player.intent.move = Vector2(0.0, 0.5)
	await _step(45)
	_expect_range(_player.horizontal_speed(), 2.65, 2.95, "慢走速度")
	_player.intent.move = Vector2(0.0, 1.0)
	await _step(45)
	_expect_range(_player.horizontal_speed(), 5.2, 5.6, "奔跑速度")
	_player.intent.release_all()
	await _step(25)
	_expect(_player.horizontal_speed() < 0.05, "地面放開輸入後未停止")


func _test_jump() -> void:
	_spawn(Vector3(0.0, 0.05, 10.0))
	await _step(15)
	var baseline: float = _player.global_position.y
	var maximum_height: float = baseline
	_player.intent.request_jump()
	for index: int in range(75):
		await _step(1)
		maximum_height = maxf(maximum_height, _player.global_position.y)
	_expect_range(maximum_height - baseline, 1.2, 1.8, "跳躍高度")
	_expect(_player.state == Player.State.GROUND, "跳躍後未回到地面")
	_player.intent.move = Vector2(0.0, 1.0)
	await _step(25)
	var previous_speed: float = _player.horizontal_speed()
	_player.intent.move = Vector2.ZERO
	_player.intent.request_jump()
	await _step(1)
	_expect(_player.state == Player.State.JUMP, "移動跳躍未進入 JUMP")
	_expect_range(_player.horizontal_speed(), previous_speed - 0.1, previous_speed + 0.1, "跳躍未保留水平動量")


func _test_coyote() -> void:
	_spawn(Vector3(79.0, 0.05, 10.0))
	await _step(15)
	_player.global_position.x = 80.8
	_player.reset_physics_interpolation()
	await _step(3)
	_expect(not _player.is_on_floor(), "coyote 測試尚未離開地板")
	_expect(_player.state == Player.State.JUMP, "離開懸崖未進入 JUMP")
	_player.intent.request_jump()
	await _step(1)
	_expect(_player.velocity.y > 4.0, "coyote 時間內無法跳躍")
	_spawn(Vector3(79.0, 0.05, 10.0))
	await _step(15)
	_player.global_position.x = 80.8
	_player.reset_physics_interpolation()
	await _step(12)
	_player.intent.request_jump()
	await _step(1)
	_expect(_player.velocity.y < 0.0, "coyote 到期後仍能空中跳躍")


func _test_takeoff_hover() -> void:
	_spawn(Vector3(0.0, 0.05, 10.0))
	await _step(15)
	_player.intent.request_takeoff()
	await _step(1)
	_expect(_player.state == Player.State.CLOSED_MOVE, "起飛預設不是閉翼")
	await _step(8)
	_expect(_player.is_flying(), "起飛後過早判定落地")
	_expect(_player.global_position.y > 0.03, "起飛未平順上升")
	_player.intent.move = Vector2(0.0, 1.0)
	_player.intent.climb = 1.0
	await _step(50)
	_player.intent.release_all()
	var stopping_ticks: int = 0
	for index: int in range(45):
		await _step(1)
		if _player.state == Player.State.CLOSED_HOVER:
			stopping_ticks = index + 1
			break
	_expect(stopping_ticks > 0, "放開輸入後未進入懸停")
	_expect_range(float(stopping_ticks) * FIXED_DELTA, 0.3, 0.7, "閉翼停止時間")
	var anchor: Vector3 = _player.global_position
	var maximum_drift: float = 0.0
	for index: int in range(600):
		await _step(1)
		maximum_drift = maxf(maximum_drift, _player.global_position.distance_to(anchor))
	_expect(maximum_drift < 0.01, "懸停十秒漂移達到一公分")
	_expect(_player.state == Player.State.CLOSED_HOVER, "懸停期間狀態改變")


func _test_hover_return() -> void:
	var anchor: Vector3 = _player.global_position
	_player.velocity = Vector3(2.0, 0.5, 0.0)
	await _step(1)
	var displacement: float = _player.global_position.distance_to(anchor)
	_expect(displacement > 0.001 and displacement < 0.1, "外力後未平順位移")
	await _step(120)
	_expect(_player.global_position.distance_to(anchor) < 0.01, "外力後未回到懸停錨點")


func _test_open_flight() -> void:
	_spawn(Vector3(0.0, 20.0, 30.0))
	_player.intent.request_takeoff()
	await _step(1)
	_player.intent.request_toggle_wing()
	await _step(180)
	_expect(_player.state == Player.State.OPEN_WING, "未進入開翼")
	_expect(_player.velocity.length() < 0.05, "開翼沒按飛行鍵卻自動前飛")
	_player.intent.thrust = true
	await _step(120)
	_expect_range(_player.horizontal_speed(), 12.0, 18.0, "開翼推進速度")
	var previous_velocity: Vector3 = _player.velocity
	_player.intent.thrust = false
	_player.intent.request_toggle_wing()
	await _step(1)
	_expect(_player.state == Player.State.CLOSED_MOVE, "開翼切閉翼狀態錯誤")
	_expect(_player.velocity.length() > previous_velocity.length() * 0.8, "開翼切閉翼瞬間停止")
	await _step(75)
	_expect(_player.state == Player.State.CLOSED_HOVER, "切閉翼後未受控停止")


func _flight_sample(change_camera: bool) -> PackedVector3Array:
	_spawn(Vector3(0.0, 20.0, 30.0))
	_player.intent.request_takeoff()
	await _step(1)
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	await _step(150)
	if change_camera:
		_player.camera_yaw = PI * 0.75
	await _step(45)
	var result: PackedVector3Array = PackedVector3Array()
	result.append(_player.global_position)
	result.append(_player.velocity)
	return result


func _test_camera_independence() -> void:
	var baseline: PackedVector3Array = await _flight_sample(false)
	var rotated: PackedVector3Array = await _flight_sample(true)
	_expect(baseline[0].distance_to(rotated[0]) < 0.001, "轉鏡頭改變開翼飛行位置")
	_expect(baseline[1].distance_to(rotated[1]) < 0.001, "轉鏡頭改變開翼飛行速度或高度")


func _test_closed_landing() -> void:
	_spawn(Vector3(0.0, 4.0, 10.0))
	_player.intent.request_takeoff()
	await _step(20)
	_player.intent.climb = -1.0
	await _step(140)
	_expect(_player.state == Player.State.GROUND, "閉翼下降未落地")
	_expect(_player.is_on_floor(), "閉翼落地沒有地面接觸")
	_expect_range(_player.global_position.y, -0.02, 0.05, "閉翼落地高度")


func _test_wall_slide() -> void:
	_spawn(Vector3(17.0, 8.0, 15.0))
	_player.camera_yaw = -1.2
	_player.intent.request_takeoff()
	await _step(1)
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	var touched_wall: bool = false
	var first_contact_z: float = 0.0
	for index: int in range(240):
		await _step(1)
		if _player.is_on_wall() and not touched_wall:
			touched_wall = true
			first_contact_z = _player.global_position.z
	_expect(touched_wall, "撞牆測試沒有接觸牆面")
	_expect(_player.global_position.x < 24.2, "角色穿過牆面")
	_expect(_player.state == Player.State.OPEN_WING, "撞牆後意外離開開翼")
	if touched_wall:
		_expect(absf(_player.global_position.z - first_contact_z) > 1.0, "撞牆後沒有沿牆滑開")
	_expect(_player.horizontal_speed() > 1.0, "撞牆後卡死")


func _test_soft_floor() -> void:
	_spawn(Vector3(120.0, -62.0, 0.0))
	_player.velocity = Vector3(0.0, -8.0, 0.0)
	var previous_y: float = _player.global_position.y
	var largest_step: float = 0.0
	var reached_clearance: bool = false
	for index: int in range(240):
		await _step(1)
		var current_y: float = _player.global_position.y
		largest_step = maxf(largest_step, absf(current_y - previous_y))
		previous_y = current_y
		if current_y >= _player.soft_floor + _player.soft_floor_clearance:
			reached_clearance = true
	_expect(_player.is_flying(), "低於 soft_floor 後未自動閉翼")
	_expect(reached_clearance, "soft_floor 未推回安全高度")
	_expect(largest_step < 0.2, "soft_floor 回推出現瞬間位置跳躍")


func _test_step() -> void:
	_spawn(Vector3(-10.0, 0.05, -1.0))
	await _step(15)
	_player.intent.move = Vector2(0.0, 0.5)
	var maximum_y: float = _player.global_position.y
	for index: int in range(60):
		await _step(1)
		maximum_y = maxf(maximum_y, _player.global_position.y)
	_expect(maximum_y > 0.25, "無法跨上 0.3 公尺臺階")
	_expect(_player.global_position.z < -2.8, "跨臺階後未繼續移動")


func _test_pitch_and_flap() -> void:
	_spawn(Vector3(0.0, 60.0, 30.0))
	_player.intent.request_takeoff()
	await _step(1)
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	await _step(90)
	var height: float = _player.global_position.y
	_player.intent.move = Vector2(0.0, 1.0)
	await _step(60)
	print("climb ", _player.global_position.y - height, " ", _player.velocity, " ", _player.state)
	_expect(_player.global_position.y > height + 2.0, "上推沒有爬升")
	var slow: float = _player.velocity.length()
	_player.intent.move = Vector2(0.0, -1.0)
	await _step(60)
	print("dive ", slow, " ", _player.velocity.length(), " ", _player.global_position, " ", _player.state)
	_expect(_player.velocity.length() > slow + 3.0, "俯衝沒有加速")
	_player.intent.move = Vector2.ZERO
	_player.intent.thrust = false
	await _step(180)
	var fastest: float = 0.0
	_player.intent.request_flap()
	for index: int in range(60):
		await _step(1)
		fastest = maxf(fastest, _player.horizontal_speed())
	_expect(fastest > 2.0, "開翼拍翅沒有推進")
	_player.intent.request_toggle_wing()
	await _step(120)
	height = _player.global_position.y
	_player.intent.request_flap()
	await _step(90)
	_expect_range(_player.global_position.y - height, 0.7, 1.2, "閉翼拍翅上升高度")
	_expect(_player.state == Player.State.CLOSED_HOVER, "拍翅後沒有回到懸停")


func _test_release_hover() -> void:
	_spawn(Vector3(0.0, 60.0, 70.0))
	_player.intent.request_takeoff()
	await _step(1)
	_player.intent.request_toggle_wing()
	await _step(60)
	_player.camera_yaw = PI * 0.5
	_player.intent.thrust = true
	await _step(18)
	print("0.3 秒推力 ", _player.horizontal_speed())
	_expect(_player.horizontal_speed() > 2.5, "按下 0.3 秒內沒有明顯推力")
	_expect(_player.velocity.x < 0.0 and absf(_player.velocity.z) < 0.1, "起步方向沒有朝鏡頭前方")
	_player.camera_yaw = 0.0
	await _step(102)
	_expect_range(_player.horizontal_speed(), 15.0, 17.0, "展翼推進速度")
	var from: Vector3 = _player.global_position
	_player.intent.thrust = false
	var ticks: int = 0
	while _player.velocity.length() > 0.1 and ticks < 300:
		await _step(1)
		ticks += 1
	print("展翼滑停 ", ticks * FIXED_DELTA, " 秒 ", _player.global_position.distance_to(from), " 公尺")
	_expect_range(ticks * FIXED_DELTA, 1.2, 2.2, "展翼滑停時間")
	_expect_range(_player.global_position.distance_to(from), 8.0, 14.0, "展翼滑停距離")
	await _step(30)
	var anchor: Vector3 = _player.global_position
	await _step(600)
	_expect(_player.global_position.distance_to(anchor) < 0.01, "展翼懸停十秒漂移")
	_expect(_player.state == Player.State.OPEN_WING and _player.is_open_hovering(), "展翼懸停不應收翼")
	_player.intent.move = Vector2(1.0, 0.0)
	await _step(60)
	_expect_range(_player.velocity.x, 2.3, 2.6, "展翼懸停時左手微調")
	_expect(absf(_player.global_position.y - anchor.y) < 0.05, "微調位置不應改變高度")
	_player.intent.move = Vector2.ZERO
	await _step(60)
	_expect(_player.velocity.length() < 0.05, "微調放開後沒有停住")
	_player.camera_yaw = _player._flight_heading
	_player.intent.thrust = true
	_player.intent.move = Vector2(1.0, 0.0)
	await _step(90)
	var heading: float = _player._flight_heading
	await _step(30)
	print("轉向每秒 ", rad_to_deg(absf(wrapf(_player._flight_heading - heading, -PI, PI))) * 2.0, " 度")
	_expect_range(absf(wrapf(_player._flight_heading - heading, -PI, PI)) * 2.0, 1.8, 2.3, "展翼轉向率")
	_player.intent.move = Vector2(0.0, -1.0)
	await _step(90)
	_player.intent.release_all()
	var top: float = _player.global_position.y
	await _step(180)
	print("俯衝放開後下沉 ", top - _player.global_position.y)
	_expect(_player.velocity.length() < 0.05 and top - _player.global_position.y < 9.0, "俯衝放開後沒有拉平懸停")


func _test_closed_vertical() -> void:
	_spawn(Vector3(0.0, 40.0, 30.0))
	_player.intent.request_takeoff()
	await _step(40)
	_player.intent.climb = 1.0
	await _step(60)
	_expect_range(_player.velocity.y, 5.3, 5.7, "收翼長按上升速度")
	_expect(_player.horizontal_speed() < 0.05, "收翼長按只應往上")
	_player.intent.climb = -1.0
	await _step(90)
	_expect_range(_player.velocity.y, -4.2, -3.8, "收翼下降速度")
	_player.intent.climb = 0.0
	await _step(45)
	_expect(_player.state == Player.State.CLOSED_HOVER, "收翼放開沒有懸停")


func _test_water() -> void:
	var pool := WaterBody.new()
	pool.position = Vector3(300.0, 20.0, 0.0)
	_world.add_child(pool)
	_spawn(Vector3(300.0, 30.0, 0.0))
	await _step(150)
	_expect(_player.state == Player.State.DIVE or _player.state == Player.State.SWIM, "落水沒有進入水中狀態")
	await _step(240)
	_player.intent.climb = 1.0
	await _step(120)
	_player.intent.climb = 0.0
	await _step(60)
	_expect(_player.state == Player.State.SWIM, "上浮沒有回到水面")
	_expect_range(_player.global_position.y, 18.7, 19.3, "水面漂浮高度")
	_player.intent.request_jump()
	await _step(45)
	_expect(_player.state == Player.State.DIVE, "水面點按沒有下潛")
	_player.intent.climb = 1.0
	await _step(120)
	_player.intent.climb = 0.0
	await _step(30)
	_player.intent.request_takeoff()
	await _step(60)
	_expect(_player.is_flying() and _player.global_position.y > 21.0, "水面躍出起飛失敗")
	_spawn(Vector3(300.0, 19.0, 0.0))
	await _step(30)
	_player.camera_yaw = -PI * 0.5
	_player.intent.move = Vector2(0.0, 1.0)
	for index: int in range(720):
		await _step(1)
		if _player.state == Player.State.GROUND:
			break
	print("shore ", _player.global_position, " ", _player.state)
	_expect(_player.state == Player.State.GROUND, "游到岸邊沒有上岸")
	_player.intent.release_all()
	pool.queue_free()
	await _step(2)


func _restore_engine() -> void:
	Engine.physics_ticks_per_second = _old_physics_ticks
	Engine.time_scale = _old_time_scale
	Engine.max_fps = _old_max_fps


func _finish() -> void:
	_restore_engine()
	if _failed:
		quit(1)
		return
	print("TEST_PLAYER PASSED")
	quit(0)
