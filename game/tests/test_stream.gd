extends SceneTree

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _stream: StreamWater
var _changes: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_player.state_changed.connect(func(_state: Player.State) -> void: _changes += 1)
	await _steps(20)
	_stream = _scene.world.get_node("HomeStream")
	_shape()
	await _deep()
	await _shallow()
	await _junction()
	await _mouth()
	await _spring()
	await _fishing()
	print("TEST_STREAM ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _shape() -> void:
	var outside: Array[Vector3] = []
	var holes: Array[Vector3] = []
	for i: int in StreamWater.PATH.size() - 1:
		for step: int in 8:
			var flat: Vector2 = StreamWater.PATH[i].lerp(StreamWater.PATH[i + 1], step / 8.0)
			var at := Vector3(flat.x, 0.0, flat.y)
			if i > 0 and WaterBody.find(self, at) == null and flat.y < 88.0:
				holes.append(at)
			var side: Vector2 = StreamWater.PATH[i].direction_to(StreamWater.PATH[i + 1]).orthogonal() * 4.7
			for turn: float in [-1.0, 1.0]:
				var bank := Vector3(flat.x + side.x * turn, 0.0, flat.y + side.y * turn)
				if i > 0 and _stream.over_water(bank) and _stream.depth_at(bank) <= 0.0:
					outside.append(bank)
	_check("溪流中心沒有缺口", holes.is_empty(), holes)
	_check("河岸地底不算水", outside.size() <= 3, outside)
	var beyond: int = 0
	for x: int in range(-42, -20):
		for z: int in range(95, 110):
			beyond += 1 if WaterBody.find(self, Vector3(x, 0.0, z)) != null else 0
	_check("瀑布口外不算水", beyond == 0, beyond)


func _deep() -> void:
	await _enter(Vector3(-14.0, 0.0, 15.0))
	_check("深處進入游泳", _player.state == Player.State.SWIM and _player.water == _stream, [_player.state, _player.water])
	await _steps(30)
	_check("溪流登錄水域", _game.discovery.known("water:stream") and "主島溪流" in _game.discovery.of_category("水域"), _game.discovery.entries.keys())
	var from: Vector3 = _player.global_position
	_changes = 0
	await _steps(180)
	var moved: Vector3 = _player.global_position - from
	_check("靜止時順流漂移", moved.z > 0.8 and moved.z < 3.0 and _changes == 0, [moved, _changes])
	from = _player.global_position
	_player.camera_yaw = 0.0
	_player.intent.move = Vector2(0.0, 1.0)
	await _steps(120)
	_check("可以逆流游泳", _player.global_position.z < from.z - 3.0, _player.global_position - from)
	_player.intent.release_all()
	await _enter(Vector3(-14.0, 0.0, 15.0))
	_player.intent.request_jump()
	await _steps(20)
	from = _player.global_position
	_check("溪流可以潛水", _player.state == Player.State.DIVE, _player.state)
	await _steps(60)
	_check("潛水也受水流推動", _player.global_position.z > from.z + 0.2, _player.global_position - from)


func _shallow() -> void:
	var wade := Vector3.INF
	var bank := Vector3.INF
	for i: int in 60:
		var at := Vector3(-14.0 + i * 0.1, 0.0, 15.0)
		var ground: Dictionary = _floor(at)
		if ground.is_empty():
			continue
		var level: float = (ground["position"] as Vector3).y
		if not wade.is_finite() and level > -0.5 and level < -0.15:
			wade = ground["position"]
		if not bank.is_finite() and level > 0.3 and (ground["normal"] as Vector3).y > 0.8:
			bank = ground["position"]
	_check("找得到淺灘與岸邊", wade.is_finite() and bank.is_finite(), [wade, bank])
	await _put(wade + Vector3.UP * 0.1, 40)
	_check("淺處維持涉水", _player.state == Player.State.GROUND and _player.wading_depth() > 0.0, [_player.state, _player.wading_depth()])
	await _put(bank + Vector3.UP * 0.1, 40)
	var from: Vector3 = _player.global_position
	_changes = 0
	await _steps(90)
	_check("岸上不受水流影響", _player.state == Player.State.GROUND and _changes == 0 and _player.wading_depth() == 0.0 and _player.global_position.distance_to(from) < 0.02, [_player.state, _player.wading_depth(), _player.global_position - from])
	var deep := Vector3(-14.0, _stream.surface_y() - 0.9, 15.0)
	_check("涉水推力遠小於游泳", _stream.wade_flow(deep).length() > 0.0 and _stream.wade_flow(deep).length() < _stream.flow_at(deep).length() * 0.25 and _stream.flow_at(deep).length() < _player.swim_speed * 0.5, [_stream.wade_flow(deep), _stream.flow_at(deep)])


func _junction() -> void:
	await _enter(Vector3(-7.0, 0.0, -7.0))
	_check("由池塘出發", _player.state == Player.State.SWIM and _player.water == _scene.world.pond, [_player.state, _player.water])
	_changes = 0
	var crossed: bool = false
	for leg: Vector2 in [Vector2(-13.0, 1.0), Vector2(-15.0, 10.0), Vector2(-13.0, 1.0), Vector2(-7.0, -7.0)]:
		for i: int in 360:
			var gap := Vector2(leg.x - _player.global_position.x, leg.y - _player.global_position.z)
			if gap.length() < 0.6:
				break
			_player.camera_yaw = atan2(-gap.x, -gap.y)
			_player.intent.move = Vector2(0.0, 1.0)
			await physics_frame
			crossed = crossed or _player.water == _stream
	_player.intent.release_all()
	_check("往返池塘與溪流不抖動", crossed and _changes == 0 and _player.water == _scene.world.pond, [crossed, _changes, _player.global_position])
	var worst: int = 0
	for i: int in 14:
		var flat: Vector2 = StreamWater.PATH[0].lerp(StreamWater.PATH[1], i / 13.0)
		await _enter(Vector3(flat.x, 0.0, flat.y))
		_changes = 0
		await _steps(25)
		worst = maxi(worst, _changes)
	_check("停在交界處狀態穩定", worst == 0, worst)


func _mouth() -> void:
	await _enter(Vector3(-32.0, 0.0, 70.0))
	Engine.time_scale = 1.0
	var lowest: float = INF
	for i: int in 3600:
		await physics_frame
		lowest = minf(lowest, _player.global_position.y)
	var rest: Vector3 = _player.global_position
	_check("漂流一分鐘仍在溪裡", rest.z > 76.0 and rest.z < 90.0 and lowest > -1.6 and _player.in_water(), [rest, lowest, _player.state])
	_check("瀑布口水流歸零", _stream.flow_at(Vector3(-32.4, 0.0, 87.0)) == Vector3.ZERO and _stream.flow_at(rest).length() < 0.2, _stream.flow_at(rest))


func _spring() -> void:
	var levels: Array[float] = []
	var spot := Vector3.INF
	for z: int in range(-71, -52):
		for x: int in range(-8, 6):
			for body: Node in get_nodes_in_group(WaterBody.GROUP):
				var water := body as StreamWater
				if water == null or water == _stream or not water.covers(Vector3(x, 21.7, z)):
					continue
				if water.surface_y() not in levels:
					levels.append(water.surface_y())
				var deep: float = water.depth_at(Vector3(x, 21.7, z))
				if deep > 0.35 and deep < 0.7:
					spot = Vector3(x, water.surface_y() - deep, z)
	_check("泉水依高低分層", levels.size() > 2 and levels.min() >= 21.55 and levels.max() <= 21.95, levels)
	_check("找得到泉水淺處", spot.is_finite(), spot)
	await _put(spot + Vector3.UP * 0.1, 60)
	_check("泉水可以涉水", _player.state == Player.State.GROUND and _player.wading_depth() > 0.1 and _player.water is StreamWater, [_player.state, _player.wading_depth()])
	_check("泉水登錄水域", _game.discovery.known("water:spring") and _game.discovery.entries["water:spring"]["title"] == "主島泉水")


func _fishing() -> void:
	var row: Dictionary = {}
	for entry: Dictionary in _game.fishing.spots:
		if entry["habitat"] == "stream":
			row = entry
	var center: Vector3 = row["center"]
	var bank := Vector3.INF
	for i: int in 200:
		var at: Vector3 = center + Vector3(cos(i * 0.5), 0.0, sin(i * 0.5)) * (1.0 + i * 0.04)
		var ground: Dictionary = _floor(at)
		if not ground.is_empty() and (ground["position"] as Vector3).y > 0.1 and (ground["position"] as Vector3).y < 1.6 and (ground["normal"] as Vector3).y > 0.7:
			bank = ground["position"]
			break
	await _put(bank + Vector3.UP * 0.1, 40)
	_check("溪邊仍可釣魚", _game.fishing.near_spot().get("habitat", "") == "stream" and _cast_around(), [bank, _player.global_position, _game.fishing.near_spot()])
	_game.fishing.cancel()


func _cast_around() -> bool:
	for i: int in 8:
		_player.camera_yaw = i * TAU / 8.0
		if _game.fishing.cast():
			return true
	return false


func _enter(flat: Vector3) -> void:
	await _put(Vector3(flat.x, -0.85, flat.z), 40)


func _put(at: Vector3, count: int) -> void:
	_player.intent.release_all()
	_player.clear_stranded()
	_player._set_state(Player.State.JUMP)
	_player.velocity = Vector3.ZERO
	_player.global_position = at
	_player.reset_physics_interpolation()
	await _steps(count)


func _floor(at: Vector3) -> Dictionary:
	return root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at + Vector3.DOWN * 4.0, 1))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _check(label: String, ok: bool, detail: Variant = "") -> void:
	print("ok   " if ok else "FAIL ", label, "" if ok else " " + str(detail))
	if not ok:
		_failures += 1
