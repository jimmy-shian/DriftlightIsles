extends SceneTree

const IDS: Array[String] = ["wetland", "windland", "caveland", "coldland"]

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
	await _steps(30)
	var isles: OuterIsles = _scene.world.isles
	_check("four isles", isles.rows.size() == 4, isles.rows.size())
	var spawn: Vector3 = _scene.world.point("spawn")
	for id: String in IDS:
		var center: Vector3 = isles.center(id)
		var landing: Vector3 = isles.spot(id, "landing")
		var seconds: float = Vector2(landing.x - spawn.x, landing.z - spawn.z).length() / 10.0
		_check(id + " flight 20-60 s", seconds >= 20.0 and seconds <= 60.0, "%.1f s" % seconds)
		var reach: float = Vector2(center.x, center.z).length() + float(isles.row(id)["radius"])
		_check(id + " inside boundary", reach < _player.world_radius, reach)
		_put(landing + Vector3.UP * 1.5)
		await _steps(90)
		var down := PhysicsRayQueryParameters3D.create(landing + Vector3.UP * 30.0, landing + Vector3.DOWN * 10.0, 1)
		var floor_hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(down)
		_check(id + " lands on floor", _player.is_on_floor() and _player.global_position.distance_to(landing) < 2.0, [_player.global_position - center, _player.state, (floor_hit.get("position", Vector3.ZERO) as Vector3) - center])
		await _drops(id, center, float(isles.row(id)["radius"]) * 0.75)
	await _tunnel(isles)
	await _ramps(isles)
	await _lake(isles)
	print("TEST_ISLES ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _put(at: Vector3) -> void:
	_player.intent.release_all()
	_player.velocity = Vector3.ZERO
	_player._set_state(Player.State.GROUND)
	_player.global_position = at


func _drops(id: String, center: Vector3, reach: float) -> void:
	var lost: Array[Vector3] = []
	for i: int in 24:
		var angle: float = i * 2.399963
		var spot: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * reach * sqrt((i + 0.5) / 24.0) + Vector3(0.0, 0.0, 0.013)
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 60.0, spot + Vector3.DOWN * 60.0, 1)
		var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			lost.append(spot - center)
			continue
		_put((hit.position as Vector3) + Vector3.UP * 1.0)
		await _steps(40)
		if _player.global_position.y < center.y - 9.0:
			lost.append(spot - center)
	_check(id + " no fall through", lost.is_empty(), lost)


func _tunnel(isles: OuterIsles) -> void:
	var path: Array = isles.row("caveland")["tunnel"]
	var center: Vector3 = isles.center("caveland")
	var start: Vector3 = center + OuterIsles.vector(path[0])
	var goal: Vector3 = center + OuterIsles.vector(path[1])
	_put(start + Vector3.UP * 0.5)
	await _steps(30)
	for i: int in 1500:
		var way: Vector3 = goal - _player.global_position
		way.y = 0.0
		if way.length() < 1.0:
			break
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		await physics_frame
	_player.intent.release_all()
	var left: float = Vector2(goal.x - _player.global_position.x, goal.z - _player.global_position.z).length()
	_check("cave tunnel walk", left < 1.0, [_player.global_position - center, left])
	var up := PhysicsRayQueryParameters3D.create(center + Vector3(0, 3, 0), center + Vector3(0, 40, 0), 1)
	_check("cave has roof", not _player.get_world_3d().direct_space_state.intersect_ray(up).is_empty())


func _ramps(isles: OuterIsles) -> void:
	var center: Vector3 = isles.center("windland")
	var path: Array[Vector3] = [Vector3(-4, 0, 30), Vector3(-4, 0, -6), Vector3(-9, 0, 9), Vector3(-9, 0, -11)]
	var ray := PhysicsRayQueryParameters3D.create(center + path[0] + Vector3.UP * 30.0, center + path[0] + Vector3.DOWN * 10.0, 1)
	_put((_player.get_world_3d().direct_space_state.intersect_ray(ray).position as Vector3) + Vector3.UP * 0.3)
	await _steps(30)
	var reached: int = 0
	for goal: Vector3 in path.slice(1):
		for i: int in 900:
			var way: Vector3 = center + goal - _player.global_position
			way.y = 0.0
			if way.length() < 1.5:
				reached += 1
				break
			_player.camera_yaw = atan2(-way.x, -way.z)
			_player.intent.move = Vector2(0, 1)
			await physics_frame
	_player.intent.release_all()
	_check("windland walk to top", reached == 3 and _player.global_position.y - center.y > 9.0, [reached, _player.global_position - center])


func _lake(isles: OuterIsles) -> void:
	var center: Vector3 = isles.center("wetland")
	_put(center + Vector3(0.0, 0.5, 0.0))
	await _steps(120)
	_check("lake swim", _player.state == Player.State.SWIM or _player.state == Player.State.DIVE, [_player.state, _player.global_position - center])
	var spot: Array = isles.fishing_spots()[0]["center"]
	_check("lake fishing spot", _scene.world.layout["fishing_spots"].size() == 4, spot)
