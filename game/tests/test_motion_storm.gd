extends Persona

const PATH: String = "user://persona/motion.json"
const SEEDS: Array[int] = [21, 22]
const ROUNDS: int = 90

var _random := RandomNumberGenerator.new()
var _seen: Dictionary = {}
var _log: Array = []
var _last: Vector3 = Vector3.ZERO
var _target: Vector3 = Vector3.ZERO
var _dry: int = 0


func _initialize() -> void:
	title = "TEST_MOTION_STORM"
	limit_ms = 560000
	_run()


func _run() -> void:
	wipe(PATH)
	await open(PATH)
	var chosen: Array = SEEDS
	var given: String = OS.get_environment("STORM_SEEDS")
	if given != "":
		chosen = Array(given.split(",")).map(func(part: String) -> int: return int(part))
	for number: int in chosen:
		await _storm(number)
	check("各種移動狀態都出現過", _seen.size() == Player.State.size(), _seen.keys())
	finish()


func _spot() -> Vector3:
	var centers: Array[Vector3] = [scene.world.point("spawn"), scene.world.point("isle_center"), game.shape.landing_point(), game.pool.global_position]
	for place: Dictionary in game.discovery.places:
		centers.append(place["center"])
	var core: Array[Vector3] = scene.world.core_room.way()
	centers.append(core[_random.randi() % core.size()])
	var pond: Array = scene.world.pond._cells.keys()
	var cell: Vector2i = pond[_random.randi() % pond.size()]
	centers.append(Vector3(cell.x, 0.0, cell.y) * PondWater.CELL)
	var index: int = _random.randi() % (centers.size() + 3)
	if index == centers.size() - 2:
		return centers[index]
	if index >= centers.size() - 1:
		return centers[-1]
	var turn: float = _random.randf() * TAU
	var way := Vector3(cos(turn), 0.0, sin(turn)) * _random.randf_range(0.0, 45.0)
	return centers[index] + way


func _stand() -> bool:
	for turn: int in 30:
		var at: Vector3 = _spot()
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * (60.0 if turn % 3 else 2.0), at + Vector3.DOWN * 40.0, 1, [player.get_rid()])
		var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			continue
		var spot: Vector3 = hit["position"] + Vector3.UP * 0.3
		if SafeSpot.is_clear(player, spot):
			game._place_player(spot, _random.randf() * TAU, false)
			_last = spot
			_dry = 0
			_target = spot + Vector3.UP * scene.follow.target_height
			_log = [spot]
			return true
	return false


func _solid(at: Vector3, radius: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at
	query.collision_mask = 1
	var skipped: Array[RID] = [player.get_rid()]
	skipped.append_array(scene.follow._veil.passed)
	query.exclude = skipped
	return not scene.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _wrong() -> String:
	var at: Vector3 = player.global_position
	if not at.is_finite() or not player.velocity.is_finite():
		return "座標失效"
	if player.velocity.length() > 26.0:
		return "速度過快 %s" % player.velocity
	if at.distance_to(_last) > 3.6:
		return "瞬移 %s 到 %s" % [_last, at]
	_last = at
	for height: float in [0.45, 0.85, 1.25]:
		if _solid(at + Vector3.UP * height, 0.2):
			return "陷入地形"
	_dry = _dry + 1 if player.in_water() and WaterBody.find(self, at) == null else 0
	if _dry > 1:
		return "沒有水仍在游泳"
	if player.state == Player.State.GROUND and scene.touch._flying:
		return "觸控層不一致"
	if at.y < player.soft_floor - 22.0:
		return "掉出世界"
	var lens: Vector3 = scene.follow._camera.global_position
	var target: Vector3 = _target
	_target = player.get_global_transform_interpolated().origin + Vector3.UP * scene.follow.target_height
	if lens.distance_to(target) > 14.0:
		return "鏡頭離太遠 %.1f" % lens.distance_to(target)
	if lens.distance_to(target) > 0.4:
		if _solid(lens, 0.06):
			return "鏡頭在地形內"
		var ray := PhysicsRayQueryParameters3D.create(target, lens, 1)
		var skipped: Array[RID] = [player.get_rid()]
		skipped.append_array(scene.follow._veil.passed)
		ray.exclude = skipped
		if not scene.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return "鏡頭隔著牆"
	return ""


func _storm(number: int) -> void:
	_random.seed = number
	var bad: Array = []
	for i: int in ROUNDS:
		if i % 6 == 0 and not _stand():
			continue
		var intent: PlayerIntent = player.intent
		intent.move = Vector2.ZERO if _random.randf() < 0.2 else Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.2, 1.0)
		intent.climb = [0.0, 0.0, 1.0, -1.0][_random.randi() % 4]
		intent.thrust = _random.randf() < 0.6
		intent.look = Vector2(_random.randf_range(-1.5, 1.5), _random.randf_range(-0.6, 0.6))
		var push: int = _random.randi() % 7
		match push:
			0, 1:
				intent.request_jump()
			2:
				intent.request_takeoff()
			3, 4:
				intent.request_toggle_wing()
			5:
				intent.request_flap()
		_log.append([push, intent.move, intent.climb, intent.thrust])
		for frame: int in _random.randi_range(10, 90):
			await physics_frame
			await process_frame
			_seen[player.state] = true
			var why: String = _wrong()
			if why != "":
				bad.append([i, why, player.state, player.global_position, _log])
				break
		if not bad.is_empty():
			break
		if i % 6 == 5:
			intent.release_all()
			for frame: int in 480:
				await physics_frame
			if player.state == Player.State.JUMP or (player.state == Player.State.CLOSED_MOVE and Vector2(player.global_position.x, player.global_position.z).length() < player.world_radius):
				bad.append([i, "放手八秒仍未安定", player.state, player.global_position, player.velocity, _log])
				break
			_last = player.global_position
			_target = player.get_global_transform_interpolated().origin + Vector3.UP * scene.follow.target_height
	check("亂數移動 %d 每格位置與鏡頭正確" % number, bad.is_empty(), bad)
	player.intent.release_all()
