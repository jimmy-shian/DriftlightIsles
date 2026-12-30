extends SceneTree

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	await _steps(60)
	var spawn := _scene.world.point("spawn")
	_check("spawn on floor", _player.is_on_floor() and _player.global_position.distance_to(spawn) < 1.5, _player.global_position)
	var arch := _scene.world.point("arch")
	var terrace := _scene.world.point("terrace")
	await _drops("home", Vector3.ZERO, 82.0, 60)
	await _drops("isle", _scene.world.point("isle_center"), 38.0, 40)
	var climb := Vector3(6, 0, -8) + _scene.world.point("altar") - terrace
	climb.y = 0
	climb = climb.normalized()
	await _walk("terrace stairs", [terrace + climb * 47.0, terrace + climb * 9.0], 12.0)
	await _walk("altar steps", [_scene.world.point("altar") + Vector3(cos(0.4), 0, -sin(0.4)).rotated(Vector3.UP, 0.0) * 1.0 + Vector3(sin(0.4), 0, cos(0.4)) * 16.0, _scene.world.point("altar")], 1.0)
	var bridge := Vector3(-21, 0, 42)
	var along := Vector3(cos(-0.55), 0, -sin(-0.55))
	await _walk("bridge", [bridge - along * 9.0, bridge + along * 9.0], 0.5)
	await _walk("arch court", [Vector3(-40, 0, -14), arch + Vector3(1.6, 0, 5.0)], 1.0)
	await _flight()
	print("TEST_WORLD ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _steps(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _ground(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120, at.z), Vector3(at.x, -90, at.z), 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else -INF


func _put(at: Vector3) -> void:
	_player.intent.release_all()
	_player.velocity = Vector3.ZERO
	_player._set_state(Player.State.GROUND)
	_player.global_position = at


func _drops(label: String, center: Vector3, reach: float, count: int) -> void:
	var lost: Array[Vector3] = []
	for i in count:
		var angle := i * 2.399963
		var spot := center + Vector3(cos(angle), 0, sin(angle)) * reach * sqrt((i + 0.5) / count)
		spot.y = _ground(spot)
		if spot.y == -INF:
			lost.append(spot)
			continue
		_put(spot + Vector3.UP * 1.5)
		await _steps(45)
		if _player.global_position.y < center.y - 4.0:
			lost.append(spot)
	_check(label + " landings", lost.is_empty(), lost)


func _walk(label: String, path: Array, minimum_height: float) -> void:
	var start: Vector3 = path[0]
	var goal: Vector3 = path[1]
	start.y = _ground(start) + 0.2
	_put(start)
	await _steps(20)
	var best := INF
	for i in 1500:
		var way := goal - _player.global_position
		way.y = 0
		best = minf(best, way.length())
		if way.length() < 0.8:
			break
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		await physics_frame
	_player.intent.release_all()
	_check(label, best < 0.8 and _player.global_position.y > minimum_height, [_player.global_position, "left %.2f m" % best])


func _flight() -> void:
	_put(_scene.world.point("spawn") + Vector3.UP * 0.2)
	await _steps(30)
	var goal := _scene.world.point("isle_landing")
	_player.intent.request_takeoff()
	await _steps(30)
	_check("takeoff", _player.is_flying(), _player.global_position)
	_player.intent.climb = 1.0
	while _player.global_position.y < 45.0:
		await physics_frame
		if _player.global_position.y < 2.0:
			break
	_player.intent.climb = 0.0
	var way := goal - _player.global_position
	_player.camera_yaw = atan2(-way.x, -way.z)
	_player.intent.move = Vector2(0, 1)
	await _steps(30)
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	var frames := 0
	while frames < 5400:
		way = goal - _player.global_position
		var flat := Vector2(way.x, way.z).length()
		if flat < 8.0:
			break
		var turn := wrapf(atan2(-way.x, -way.z) - atan2(-_player.velocity.x, -_player.velocity.z), -PI, PI)
		var wanted := (goal.y + 14.0 - _player.global_position.y) / maxf(flat, 1.0)
		_player.intent.move = Vector2(clampf(-turn * 2.0, -1, 1), clampf(wanted * 3.0, -1, 1))
		await physics_frame
		frames += 1
	_check("glide 20-60 s", frames >= 1200 and frames <= 3600, "%.1f s" % (frames / 60.0))
	_player.intent.release_all()
	_player.intent.request_toggle_wing()
	await _steps(60)
	_check("hover holds", _player.state == Player.State.CLOSED_HOVER and _player.velocity.length() < 0.2, _player.global_position)
	_player.intent.climb = -1.0
	for i in 900:
		if not _player.is_flying():
			break
		await physics_frame
	_player.intent.release_all()
	await _steps(30)
	_check("landed on isle", _player.state == Player.State.GROUND and _player.is_on_floor(), _player.global_position)
