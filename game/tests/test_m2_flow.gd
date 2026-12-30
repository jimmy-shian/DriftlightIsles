extends SceneTree

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay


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
	await _steps(60)
	for id: String in BuildCatalog.ORDER:
		_check("asset " + id, BuildCatalog.available(id))
	for id: String in ["rod", "bobber", "fish_0", "fish_1", "fish_2", "fish_3"]:
		_check("asset " + id, ResourceLoader.exists(FishingView.DIR + id + ".glb"))
	_check("asset wings", ResourceLoader.exists("res://assets/models/traveler/wings.glb"))
	await _building()
	await _fishing()
	print("TEST_M2_FLOW ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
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
	_player.global_position = at


func _flat_spot() -> Vector3:
	var spawn: Vector3 = _scene.world.point("spawn")
	for ring: int in range(1, 9):
		for step: int in 16:
			var at: Vector3 = spawn + Vector3(cos(step * TAU / 16.0), 0, sin(step * TAU / 16.0)) * ring * 5.0
			var heights: Array[float] = []
			for offset: Vector3 in [Vector3.ZERO, Vector3(4, 0, 4), Vector3(-4, 0, 4), Vector3(4, 0, -4), Vector3(-4, 0, -4), Vector3(0, 0, -9), Vector3(0, 0, -5)]:
				heights.append(_ground(at + offset))
			if heights.min() > -INF and heights.max() - heights.min() < 0.15:
				at.y = heights[0]
				return at
	return spawn


func _building() -> void:
	var build: BuildSystem = _game.build
	var at: Vector3 = _flat_spot()
	_put(at + Vector3.UP * 0.3)
	await _steps(45)
	_player.camera_yaw = 0.0
	for i: int in 6:
		_game.inventory.add("wood")
		_game.inventory.add("flower")
	build.set_active(true)
	build.begin("hut")
	await _steps(3)
	_check("hut preview valid", build.valid)
	_check("hut placed", build.confirm(), build.count())
	_check("hut pieces", build.count() == BuildCatalog.parts("hut").size(), build.count())
	await _steps(3)
	_check("same spot refused", not build.confirm())
	build.cancel()
	var total: int = build.count()
	build.select_group(1)
	build.rotate_step()
	_check("rotate keeps pieces", build.count() == total)
	build.move_selected()
	_check("move lifts pieces", build.count() == 0)
	build.cancel()
	_check("cancel move restores", build.count() == total, build.count())
	build.select_group(1)
	build.remove_selected()
	_check("remove group", build.count() == 0)
	build.undo()
	_check("undo restores", build.count() == total)
	var saved: Array = build.export_state()
	build.import_state(saved)
	_check("state round trip", build.count() == total)
	var door: Dictionary = {}
	for row: Dictionary in build.export_state():
		if row["id"] == "wall_door":
			door = row
	var doorway := Vector3(door["x"], door["y"], door["z"])
	var facing := Vector3(0, 0, -1).rotated(Vector3.UP, int(door["turn"]) * PI * 0.5)
	_put(doorway + facing * 2.5 + Vector3.UP * 0.3)
	await _steps(30)
	for i in 240:
		var way: Vector3 = doorway - facing * 1.5 - _player.global_position
		way.y = 0
		if way.length() < 0.4:
			break
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 0.6)
		await physics_frame
	_player.intent.release_all()
	var inside: float = (_player.global_position - doorway).dot(-facing)
	_check("walk through door", inside > 0.8, inside)
	build.import_state([])
	build.import_state(saved)
	await _steps(3)
	build.select_group(1)
	build.move_selected()
	await _steps(3)
	if build.confirm():
		build.undo()
		_check("undo after move keeps the home", build.count() == total, build.count())
	else:
		build.cancel()
		_check("undo after move keeps the home", false, "move not confirmed")
	_check("double confirm ignored", not build.confirm())
	build.set_active(true)
	build.import_state([])
	await _steps(3)
	_put(at + Vector3.UP * 0.3)
	await _steps(45)
	_player.camera_yaw = 0.0
	build.begin("floor_wood")
	await _steps(3)
	_check("floor placed", build.confirm())
	build.cancel()
	var before: Dictionary = build.export_state()[0]
	build.select_group(int(before["group"]))
	for i in 4:
		build.rotate_step()
	build.move_selected()
	await _steps(3)
	_check("moved floor valid", build.confirm())
	var after: Dictionary = build.export_state()[0]
	_check("move stays on floor grid", is_equal_approx(fposmod(float(after["x"]), 2.0), fposmod(float(before["x"]), 2.0)) and is_equal_approx(fposmod(float(after["z"]), 2.0), fposmod(float(before["z"]), 2.0)), [before, after])
	_put(Vector3(after["x"], after["y"] + 0.4, after["z"]))
	await _steps(30)
	build.begin("roof_thatch")
	build._fixed = true
	build._fixed_point = _player.global_position
	await _steps(5)
	_check("roof over traveler refused", not build.confirm())
	build.cancel()
	var dome: Array = [{"id": "roof_dome", "x": _player.global_position.x, "y": _player.global_position.y, "z": _player.global_position.z, "turn": 0, "group": 99}]
	var at_floor: Vector3 = _player.global_position
	build.import_state(dome)
	await _steps(90)
	var rose: float = _player.global_position.y - at_floor.y
	var out: float = Vector2(_player.global_position.x - at_floor.x, _player.global_position.z - at_floor.z).length()
	_check("restored dome never traps traveler", rose > 1.0 or out > 2.8, [rose, out])
	build.import_state([])
	build.set_active(false)


func _fishing() -> void:
	var fishing: FishingSystem = _game.fishing
	_check("fishing spots", fishing.spots.size() >= 3, fishing.spots.size())
	for index: int in fishing.spots.size():
		var spot: Dictionary = fishing.spots[index]
		var center: Vector3 = spot["center"]
		var stand := Vector3.ZERO
		var found: bool = false
		for step: int in 24:
			for extra: float in [0.6, 1.2, 1.8, 2.5]:
				var at: Vector3 = center + Vector3(cos(step * TAU / 24.0), 0, sin(step * TAU / 24.0)) * (float(spot["radius"]) + extra)
				var height: float = _ground(at)
				if not found and height > center.y - 0.3 and height < center.y + 2.5:
					stand = Vector3(at.x, height, at.z)
					found = true
		_check("spot %d has a bank" % index, found, spot)
		if not found:
			continue
		_put(stand + Vector3.UP * 0.3)
		await _steps(60)
		_check("spot %d in reach" % index, not fishing.near_spot().is_empty(), _player.global_position)
	var shore: int = 0
	for z: int in range(-44, 4, 2):
		for x: int in range(-28, 36, 2):
			var height: float = _ground(Vector3(x, 0, z))
			if height > -0.2 and height < 2.0 and not fishing._water_around(Vector3(x, height, z), FishingSystem.WATER_REACH).is_empty():
				shore += 1
	_check("pond shore fishable", shore > 30, shore)
	if fishing.near_spot().is_empty():
		return
	var ahead: Vector3 = (fishing.near_spot()["center"] as Vector3) - _player.global_position
	_player.camera_yaw = atan2(-ahead.x, -ahead.z)
	_check("cast", fishing.cast())
	var facing := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, _player.camera_yaw)
	var throw: Vector3 = fishing.bobber_target - _player.global_position
	var side: float = rad_to_deg(Vector2(facing.x, facing.z).angle_to(Vector2(throw.x, throw.z)))
	_check("bobber lands beside the traveler", side > 10.0, side)
	await _until(fishing, FishingSystem.Phase.BITE, 900)
	_check("bite", fishing.phase == FishingSystem.Phase.BITE)
	fishing.press()
	_check("hooked", fishing.phase == FishingSystem.Phase.REELING)
	for i in 2400:
		if fishing.phase != FishingSystem.Phase.REELING:
			break
		if fishing.surging() or fishing.tension > 0.75:
			fishing.release_press()
		else:
			fishing.press()
		await physics_frame
	_check("careful reeling catches", fishing.phase == FishingSystem.Phase.CAUGHT, fishing.progress)
	fishing.keep()
	var kept: int = 0
	for amount: int in fishing.bag.values():
		kept += amount
	_check("kept one", kept == 1)
	fishing.cast()
	await _until(fishing, FishingSystem.Phase.BITE, 900)
	fishing.press()
	var lost: Array[bool] = [false]
	fishing.escaped.connect(func() -> void: lost[0] = true)
	for i in 2400:
		if fishing.phase != FishingSystem.Phase.REELING:
			break
		fishing.press()
		await physics_frame
	_check("holding through surges can lose fish", lost[0])
	_check("retry at once", fishing.cast())
	_player.intent.move = Vector2(0, 1)
	await _steps(30)
	_player.intent.release_all()
	_check("walking cancels", fishing.phase == FishingSystem.Phase.IDLE)


func _until(fishing: FishingSystem, phase: FishingSystem.Phase, limit: int) -> void:
	for i in limit:
		if fishing.phase == phase:
			return
		await physics_frame
