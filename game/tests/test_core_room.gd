extends SceneTree

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _room: CoreRoom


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
	_room = _scene.world.core_room
	var core: Vector3 = _room.spot("core")
	var plaza: Vector3 = _scene.world.point("altar")
	_check("opening about 24 m", float(_room.info["opening"]) >= 22.0 and float(_room.info["opening"]) <= 24.0, _room.info["opening"])
	_check("floor 7-8 m below plaza", plaza.y - core.y >= 7.0 and plaza.y - core.y <= 8.0, plaza.y - core.y)
	_check("entry south of plaza", _room.spot("entry").z > plaza.z, _room.spot("entry"))
	_slopes()
	_enclosure()
	_corridor()
	var way: Array[Vector3] = _room.way()
	var down: Array[Vector3] = way.duplicate()
	down.append(core + Vector3(5.0, 0.0, 9.0))
	down.append(core + Vector3(4.2, 0.0, 2.0))
	down.append(core + Vector3(0.0, 0.0, 3.8))
	await _walk("walk down to the core", down)
	var up: Array[Vector3] = down.duplicate()
	up.reverse()
	await _walk("walk back up", up)
	await _rim()
	_put(_room.spot("terrace") + Vector3(-6.0, 1.0, 0.0))
	await _steps(30)
	await _walk("terrace edge holds", [_player.global_position, _room.spot("terrace") + Vector3(-6.0, 0.0, 8.0)], true)
	_check("still on terrace", _player.global_position.y > core.y - 0.6, _player.global_position)
	print("TEST_CORE_ROOM ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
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


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	return _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _slopes() -> void:
	var path: Array = _room.info["path"]
	var steepest: float = 0.0
	for i: int in path.size() - 1:
		var run: Vector3 = OuterIsles.vector(path[i + 1]) - OuterIsles.vector(path[i])
		steepest = maxf(steepest, rad_to_deg(atan2(absf(run.y), Vector2(run.x, run.z).length())))
	_check("stair slope at most 30", steepest <= 30.0, steepest)


func _enclosure() -> void:
	var core: Vector3 = _room.spot("core")
	var eye: Vector3 = core + Vector3(0.0, 1.5, 4.0)
	var stray: Array = []
	for i: int in 9:
		var turn: float = PI + PI * (i + 0.5) / 9.0
		for lift: float in [0.05, 0.4, 0.8]:
			var toward := Vector3(cos(turn) * cos(lift), sin(lift), sin(turn) * cos(lift))
			var hit: Dictionary = _cast(eye, eye + toward * 30.0)
			if hit.is_empty() or not _room.is_ancestor_of(hit.collider) or eye.distance_to(hit.position) < 4.0:
				stray.append([i, lift, hit.get("position")])
	_check("walls and roof enclose, cliff stays outside", stray.is_empty(), stray)
	var roof: Dictionary = _cast(core + Vector3(3.0, 1.5, 2.0), core + Vector3(3.0, 20.0, 2.0))
	_check("roof overhead", not roof.is_empty() and roof.position.y - core.y > 4.0, roof.get("position"))
	var south: Dictionary = _cast(eye, eye + Vector3(0.0, 0.3, 20.0))
	_check("opening faces south", south.is_empty(), south.get("position"))
	var path: Array = _room.info["path"]
	var open: Array = []
	for i: int in 3:
		var middle: Vector3 = OuterIsles.vector(path[i]).lerp(OuterIsles.vector(path[i + 1]), 0.5)
		if _cast(middle + Vector3.UP * 1.0, middle + Vector3.UP * 6.0).is_empty():
			open.append(i)
	_check("stair is sheltered", open.is_empty(), open)


func _corridor() -> void:
	var path: Array = _room.info["path"]
	var intruding: Array = []
	for i: int in 3:
		var start: Vector3 = OuterIsles.vector(path[i])
		var end: Vector3 = OuterIsles.vector(path[i + 1])
		var side: Vector3 = Vector3.UP.cross((end - start) * Vector3(1, 0, 1)).normalized()
		for k: int in range(1, 20):
			var middle: Vector3 = start.lerp(end, k / 20.0)
			var rays: Array = []
			for offset: float in [-0.9, 0.0, 0.9]:
				rays.append([middle + side * offset + Vector3.UP * 2.4, middle + side * offset + Vector3.UP * 0.5])
			for height: float in [1.0, 2.0]:
				rays.append([middle + side * -0.9 + Vector3.UP * height, middle + side * 0.9 + Vector3.UP * height])
				rays.append([middle + side * 0.9 + Vector3.UP * height, middle + side * -0.9 + Vector3.UP * height])
			for ray: Array in rays:
				var hit: Dictionary = _cast(ray[0], ray[1])
				if not hit.is_empty() and not _room.is_ancestor_of(hit.collider):
					intruding.append([i, k, hit.position])
	_check("island rock stays out of the stair", intruding.is_empty(), intruding.slice(0, 4))


func _walk(label: String, way: Array[Vector3], blocked: bool = false) -> void:
	_put(way[0] + Vector3.UP * 0.6)
	await _steps(30)
	var index: int = 1
	var lowest: float = INF
	for i: int in 2400:
		var toward: Vector3 = way[index] - _player.global_position
		toward.y = 0.0
		if toward.length() < 0.8:
			index += 1
			if index == way.size():
				break
			continue
		_player.camera_yaw = atan2(-toward.x, -toward.z)
		_player.intent.move = Vector2(0, 1)
		await physics_frame
		lowest = minf(lowest, _player.global_position.y)
	_player.intent.release_all()
	await _steps(20)
	if blocked:
		return
	_check(label, index == way.size() and lowest > _room.spot("core").y - 0.8 and _player.is_on_floor(), [index, way.size(), _player.global_position, lowest])


func _rim() -> void:
	var entry: Vector3 = _room.spot("entry")
	await _walk("rim joins the entry", [entry + Vector3(1.0, 1.0, -12.0), entry])
