extends SceneTree

const TICK: float = 1.0 / 60.0

var _world: Node3D
var _player: Player
var _follow: FollowCamera
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(good: bool, label: String, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _run() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))
	await _sky()
	await _ledges()
	await _pieces()
	await _stuck()
	await _camera()
	await _knobs()
	print("TEST_CLIMB_CAMERA ", "FAILED" if _failures > 0 else "PASSED", " checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _box(at: Vector3, size: Vector3, drawn: bool = false, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	if drawn:
		var view := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = StandardMaterial3D.new()
		view.mesh = mesh
		body.add_child(view)
	body.position = at
	_world.add_child(body)
	return body


func _spawn(at: Vector3) -> void:
	if is_instance_valid(_player):
		_player.free()
	_player = Player.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.85
	_player.add_child(collision)
	var visual := Node3D.new()
	_player.add_child(visual)
	_player.visual = visual
	_player.position = at
	_world.add_child(_player)
	_player.set_physics_process(false)


func _steps(count: int) -> void:
	for index: int in count:
		await physics_frame
		_player._physics_process(TICK)


func _fly(at: Vector3) -> void:
	_spawn(at)
	_player.intent.request_takeoff()
	await _steps(20)


func _sky() -> void:
	await _fly(Vector3(0.0, 180.0, 0.0))
	_player.intent.climb = 1.0
	await _steps(60)
	_check(absf(_player.velocity.y - 5.5) < 0.05, "邊界下方上升速度不變", _player.velocity.y)
	var last: float = _player.velocity.y
	var jolt: float = 0.0
	for index: int in 3000:
		await _steps(1)
		jolt = maxf(jolt, absf(_player.velocity.y - last))
		last = _player.velocity.y
	print("closed top ", _player.global_position.y, " jolt ", jolt)
	_check(_player.global_position.y > _player.sky_soft and _player.global_position.y <= _player.sky_limit + 0.5, "收翼上升停在邊界", _player.global_position.y)
	_check(jolt < 0.3, "上升速度平滑變化", jolt)
	_check(_player.at_sky_edge, "到高空邊界有回饋")
	for index: int in 20:
		_player.intent.request_flap()
		await _steps(35)
	_check(_player.global_position.y <= _player.sky_limit + 0.5, "收翼拍動不穿過邊界", _player.global_position.y)
	_player.sky_open = true
	var before: float = _player.global_position.y
	await _steps(120)
	_check(not _player.at_sky_edge, "解除上限後不提示邊界")
	_check(_player.global_position.y > before + 8.0 and _player.global_position.y > _player.sky_limit, "sky_open 不受限", _player.global_position.y)
	await _fly(Vector3(0.0, 285.0, 0.0))
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	_player.intent.move = Vector2(0.4, 1.0)
	var highest: float = 0.0
	for index: int in 900:
		if index % 60 == 0:
			_player.intent.request_flap()
		await _steps(1)
		highest = maxf(highest, _player.global_position.y)
	_check(highest <= _player.sky_limit + 0.5, "展翼爬升、推進與拍翼停在邊界", highest)
	_check(_player.horizontal_speed() > 8.0, "邊界不鎖水平移動", _player.horizontal_speed())
	await _fly(Vector3(0.0, 320.0, 0.0))
	_player.intent.release_all()
	var fall: float = 0.0
	var step: float = 0.0
	last = _player.velocity.y
	var from: float = _player.global_position.y
	for index: int in 600:
		await _steps(1)
		fall = minf(fall, _player.velocity.y)
		step = maxf(step, absf(_player.velocity.y - last))
		last = _player.velocity.y
	print("push down ", from - _player.global_position.y, " speed ", fall, " step ", step)
	_check(_player.global_position.y < from - 10.0 and _player.global_position.y >= _player.sky_limit - 0.5, "超過上限時輕柔下推", _player.global_position.y)
	_check(fall >= -_player.sky_sink - 0.05 and step < 0.4, "下推不瞬移", [fall, step])
	_check(_player.is_flying(), "下推後仍在飛行", _player.state)


func _climb(at: Vector3, move: Vector2 = Vector2(0.0, 1.0)) -> bool:
	_spawn(at)
	await _steps(15)
	_player.intent.move = move
	await _steps(20)
	var hinted: bool = _player.can_grab_ledge()
	_player.intent.request_jump()
	await _steps(1)
	_check(hinted == _player.is_climbing(), "跳躍鍵的攀爬提示符合實際結果", at)
	return _player.is_climbing()


func _ledges() -> void:
	_box(Vector3(0.0, 1.0, -10.0), Vector3(4.0, 2.0, 4.0))
	_box(Vector3(10.0, 1.25, -10.0), Vector3(4.0, 2.5, 4.0), false, 5)
	_box(Vector3(20.0, 1.6, -10.0), Vector3(4.0, 3.2, 4.0))
	_box(Vector3(30.0, 1.1, -8.12), Vector3(4.0, 2.2, 0.24))
	_box(Vector3(40.0, 1.0, -10.0), Vector3(4.0, 2.0, 4.0))
	_box(Vector3(40.0, 3.2, -10.0), Vector3(4.0, 0.4, 4.0))
	_box(Vector3(50.0, 0.5, -10.0), Vector3(4.0, 1.0, 4.0))
	for spot: Array in [[0.0, 2.0], [10.0, 2.5]]:
		_check(await _climb(Vector3(spot[0], 0.02, -7.3)), "抓住邊緣 %.1f" % spot[1])
		var last: Vector3 = _player.global_position
		var jump: float = 0.0
		var peak: float = 0.0
		for index: int in 90:
			await _steps(1)
			jump = maxf(jump, last.distance_to(_player.global_position))
			last = _player.global_position
			peak = maxf(peak, last.y)
			if index == 45:
				_player.intent.move = Vector2.ZERO
		_check(_player.state == Player.State.GROUND and _player.is_on_floor() and absf(_player.global_position.y - float(spot[1])) < 0.06, "翻上頂面 %.1f" % spot[1], [_player.global_position, _player.state])
		_check(jump < 0.2 and peak < float(spot[1]) + 0.2, "攀爬平滑", [jump, peak])
	_check(not await _climb(Vector3(20.0, 0.02, -7.3)), "過高的牆不攀爬")
	_check(_player.velocity.y > 4.0, "過高的牆維持一般跳躍", _player.velocity)
	_check(not await _climb(Vector3(30.0, 0.02, -7.3)), "太薄的牆頂不攀爬")
	_check(not await _climb(Vector3(40.0, 0.02, -7.3)), "頂面淨空不足不攀爬")
	_check(not await _climb(Vector3(50.0, 0.02, -7.3)), "矮臺維持一般跳躍")
	_check(not await _climb(Vector3(0.0, 0.02, -7.3), Vector2(0.0, -1.0)), "背對邊緣不攀爬")
	await _climb(Vector3(0.0, 0.02, -7.3))
	await _steps(8)
	_player.intent.request_takeoff()
	await _steps(15)
	_check(not _player.is_climbing() and _player.is_flying(), "攀爬可被起飛中斷", _player.state)
	await _climb(Vector3(0.0, 0.02, -7.3))
	await _steps(8)
	_player.intent.move = Vector2(0.0, -1.0)
	await _steps(90)
	_check(_player.is_on_floor() and _player.global_position.y < 0.1 and _player.global_position.z > -7.5, "往回推取消攀爬", _player.global_position)
	await _climb(Vector3(0.0, 0.02, -7.3))
	await _steps(5)
	_player.global_position = Vector3(5.0, 0.1, 20.0)
	_player.intent.release_all()
	await _steps(30)
	_check(not _player.is_climbing() and _player.global_position.distance_to(Vector3(5.0, 0.0, 20.0)) < 0.5, "傳送會結束攀爬", _player.global_position)


func _pieces() -> void:
	var build := BuildSystem.new()
	_world.add_child(build)
	var rows: Array = []
	for x: int in 2:
		for z: int in 2:
			rows.append({"id": "floor_stone", "x": 60.0 + x * 2.0, "y": 2.2, "z": -12.0 + z * 2.0, "turn": 0, "group": 1})
			rows.append({"id": "wall_stone", "x": 60.0 + x * 2.0, "y": 0.0, "z": -9.0 - z * 4.0, "turn": 0, "group": 1})
	build.import_state(rows)
	await _wait(3)
	_check(await _climb(Vector3(60.0, 0.02, -8.3)), "建材二樓邊緣可抓", _player.global_position)
	await _steps(60)
	_player.intent.release_all()
	await _steps(20)
	_check(_player.is_on_floor() and absf(_player.global_position.y - 2.4) < 0.08, "翻上建材二樓", _player.global_position)
	build.queue_free()
	await _wait(2)


func _stuck() -> void:
	var heard: Array[bool] = []
	var walls: Array[StaticBody3D] = []
	_spawn(Vector3(-30.0, 0.02, 0.0))
	_player.stuck_changed.connect(func(value: bool) -> void: heard.append(value))
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		walls.append(_box(Vector3(-30.0, 1.5, 0.0) + side * 0.98, Vector3(1.0 if side.x != 0.0 else 3.0, 3.0, 1.0 if side.z != 0.0 else 3.0)))
	walls.append(_box(Vector3(-30.0, 2.4, 0.0), Vector3(3.0, 1.0, 3.0)))
	await _steps(200)
	_check(not _player.is_stuck, "站著不算卡住")
	_player.intent.move = Vector2(0.0, 1.0)
	await _steps(60)
	_check(not _player.is_stuck, "剛開始推不立刻成立")
	await _steps(100)
	_check(_player.is_stuck and heard == [true], "被包住會發出卡住", heard)
	_player.intent.release_all()
	await _steps(120)
	_check(_player.is_stuck, "停手後提示仍保留")
	_player.clear_stranded()
	_check(not _player.is_stuck and heard == [true, false], "clear_stranded 解除", heard)
	for index: int in 12:
		_player.intent.request_jump()
		await _steps(20)
	_check(_player.is_stuck, "只按跳躍也能偵測")
	_player.global_position = Vector3(-30.0, 0.02, 20.0)
	await _steps(2)
	_check(not _player.is_stuck, "傳送後解除")
	_player.global_position = Vector3(-30.0, 0.02, 0.0)
	_player.intent.move = Vector2(1.0, 0.0)
	await _steps(150)
	_check(_player.is_stuck, "再次卡住")
	walls[4].free()
	await _steps(45)
	_check(not _player.is_stuck, "上方打開後解除")
	for wall: StaticBody3D in walls.slice(0, 4):
		wall.free()
	_box(Vector3(-50.0, 5.0, -2.0), Vector3(20.0, 10.0, 1.0))
	_box(Vector3(-60.0, 5.0, 0.0), Vector3(1.0, 10.0, 20.0))
	heard.clear()
	_player.global_position = Vector3(-50.0, 0.02, -1.0)
	_player.intent.move = Vector2(0.0, 1.0)
	await _steps(300)
	_player.global_position = Vector3(-59.0, 0.02, -1.0)
	_player.intent.move = Vector2(-1.0, 1.0)
	await _steps(300)
	_player.intent.release_all()
	_player.intent.request_takeoff()
	await _steps(200)
	_check(_player.state == Player.State.CLOSED_HOVER and heard.is_empty(), "推牆、推牆角與懸停不誤報", [heard, _player.state])


func _wait(count: int) -> void:
	for index: int in count:
		await physics_frame
		await process_frame


func _camera() -> void:
	_spawn(Vector3(60.0, 0.02, 60.0))
	_follow = FollowCamera.new()
	_follow.player = _player
	_world.add_child(_follow)
	var camera: Camera3D = _follow.get_node("Camera3D")
	await _wait(60)
	_check(_follow._veil.count() == 0, "沒有遮擋時不淡化")
	var open: float = camera.global_position.distance_to(_player.global_position + Vector3.UP * 1.2)
	var wall: StaticBody3D = _box(Vector3(60.0, 2.0, 61.4), Vector3(4.0, 4.0, 0.3), true)
	var view: MeshInstance3D = wall.get_child(1)
	var original: Material = view.get_active_material(0)
	await _wait(90)
	var reach: float = camera.global_position.distance_to(_player.global_position + Vector3.UP * 1.2)
	_check(reach > open - 0.3, "近牆淡化後鏡頭保持距離", [open, reach])
	_check(_follow._veil.count() == 1 and view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "近牆被淡化")
	var cover: ViewVeil.Cover = _follow._veil._covers.values()[0] if _follow._veil.count() > 0 else null
	_check(cover != null and is_equal_approx((cover.parts[0].skins[0] as StandardMaterial3D).albedo_color.a, _follow._veil.least_alpha), "淡化到設定透明度")
	_check(view.get_active_material(0) == original and (original as StandardMaterial3D).albedo_color.a == 1.0, "共用材質未改動")
	wall.position.z = 90.0
	await _wait(40)
	_check(_follow._veil.count() == 0 and _follow._veil.passed.is_empty() and view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and _follow._veil.get_child_count() == 0, "離開後恢復")
	wall.position.z = 61.4
	await _wait(40)
	_check(_follow._veil.count() == 1, "再次淡化")
	wall.free()
	await _wait(40)
	_check(_follow._veil.count() == 0 and _follow._veil.get_child_count() == 0, "遮擋物被釋放時安全清理")
	var land: StaticBody3D = _box(Vector3(60.0, 2.0, 61.4), Vector3(40.0, 4.0, 0.3), true)
	await _wait(60)
	reach = camera.global_position.distance_to(_player.global_position + Vector3.UP * 1.2)
	_check(_follow._veil.count() == 0 and reach < 1.6, "大型島體維持拉近", reach)
	land.queue_free()
	await _wait(2)
	for index: int in 10:
		_box(Vector3(60.0, 2.0, 61.0 + index * 0.3), Vector3(2.0, 4.0, 0.1), true).add_to_group("rows")
	var peak: int = 0
	for frame: int in 60:
		await _wait(1)
		peak = maxi(peak, _follow._veil.count())
	_check(peak <= _follow._veil.cover_limit, "從第一幀起就限制淡化數量", peak)
	_check(_follow._veil.count() == _follow._veil.cover_limit, "同時淡化數量有上限", _follow._veil.count())
	for row: Node in get_nodes_in_group("rows"):
		row.free()
	await _wait(60)
	if DisplayServer.get_name() != "headless":
		await _batch(camera)


func _batch(camera: Camera3D) -> void:
	var build := BuildSystem.new()
	_world.add_child(build)
	var rows: Array = []
	for index: int in 3:
		rows.append({"id": "wall_wood", "x": 58.0 + index * 2.0, "y": 0.0, "z": 61.4, "turn": 0, "group": 1})
	build.import_state(rows)
	await _wait(40)
	var field: MultiMesh = (build._batches.values()[0][0] as MultiMeshInstance3D).multimesh
	var hidden: Callable = func() -> int:
		var total: int = 0
		for index: int in field.instance_count:
			total += 1 if field.get_instance_transform(index).basis.x == Vector3.ZERO else 0
		return total
	_check(_follow._veil.count() >= 1 and hidden.call() == _follow._veil.count(), "合批建材只淡化擋住的那幾件", [_follow._veil.count(), hidden.call()])
	build._mark(build._batches.keys()[0])
	await _wait(2)
	_check(hidden.call() == _follow._veil.count(), "合批重建後仍維持淡化", hidden.call())
	_player.global_position.z += 20.0
	await _wait(60)
	_check(hidden.call() == 0 and _follow._veil.count() == 0, "合批建材完整恢復", hidden.call())
	_player.global_position.z -= 20.0
	await _wait(60)
	build.import_state([])
	await _wait(5)
	_check(_follow._veil.count() == 0, "建材拆除時安全清理")
	build.queue_free()


func _knobs() -> void:
	await _wait(60)
	var camera: Camera3D = _follow.get_node("Camera3D")
	var anchor: Vector3 = _player.global_position + Vector3.UP * 1.2
	_check(absf(camera.global_position.distance_to(anchor) - 5.5) < 0.05, "預設距離不變", camera.global_position.distance_to(anchor))
	_follow.distance_scale = 1.3
	await _wait(120)
	_check(absf(camera.global_position.distance_to(anchor) - 7.15) < 0.05, "distance_scale 生效", camera.global_position.distance_to(anchor))
	_follow.distance_scale = 1.0
	var turned: Array[float] = []
	for strength: float in [1.0, 0.0]:
		_follow.follow_strength = strength
		_follow.yaw = 0.0
		_follow._manual_idle = 0.0
		_follow._pitch_offset = 0.0
		_player.state = Player.State.OPEN_WING
		_player._flight_pitch = 0.5
		_player._flight_speed = 12.0
		_player.velocity = Vector3(-12.0, 0.0, 0.0)
		await _wait(120)
		turned.append(_follow.yaw)
		turned.append(_follow._pitch_offset)
	_check(absf(turned[0] - PI * 0.5) < 0.05 and turned[1] > 0.2, "預設會自動跟隨", turned)
	_check(turned[2] == 0.0 and absf(turned[3]) < 0.0001, "follow_strength 0 不自動回正", turned)
