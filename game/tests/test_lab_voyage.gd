extends SceneTree

var _failed: int = 0
var _passed: int = 0
var _world: LabWorld


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _finish() -> void:
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _open() -> void:
	_world = LabWorld.new()
	root.add_child(_world)


func _spread(values: Array[float]) -> String:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted:
		sum += value
	return "avg %.3f p95 %.3f max %.3f" % [sum / sorted.size(), sorted[int(sorted.size() * 0.95)], sorted.back()]


func _slice(land: LabIsland, x: float) -> Dictionary:
	var born: Array = []
	var worst: float = 0.0
	for z: int in range(-32, 33, 2):
		for y: int in range(-16, 9, 2):
			var made: Dictionary = _world.dig(land.to_scene(Vector3(x, y, z)), 2.0)
			worst = maxf(worst, _world.edit_ms)
			if not made.is_empty():
				born.append_array(made["children"])
	return {"born": born, "worst": worst}


func _walker(at: Vector3) -> Player:
	var made := Player.new()
	made.name = "Traveler"
	var hull := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	hull.shape = shape
	hull.position.y = 0.85
	made.add_child(hull)
	var body := Node3D.new()
	made.add_child(body)
	made.visual = body
	made.world_radius = 1.0e9
	made.soft_floor = -1.0e9
	made.set("sky_open", true)
	made.position = at
	root.add_child(made)
	_world.ride(made)
	return made


func _run() -> void:
	_open()
	_world.running = false
	var home: LabIsland = _world.found("home", LabVolume.island(7, 22.0, 11.0, 3.0, Vector4(0, 0, 8, 4)), LabSpace.far(0, 0, 0))
	var low: LabIsland = _world.found("low", LabVolume.island(9, 24.0, 8.0, 3.0, Vector4(0, 0, 12, 4)), LabSpace.far(0, -40, 0))
	_world.helm.take("home")
	_world.finish_meshes()
	await _ticks(2)
	var bowl: float = home.volume.top_at(Vector3.ZERO)
	var put: int = 0
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			put += home.water.pour(home.volume.to_cell(Vector3(x, bowl + 1.0, z)), 2000)
	_world.growth.pace = 0.0
	_run_for(20.0)
	_check(_world.water_total() == put, "water is exact at rest")
	var level: float = home.water.level_at(Vector3.ZERO)
	_world.helm.throttle = 1.0
	_world.helm.turn = 1.0
	_world.helm.climb = 0.4
	_run_for(20.0)
	_check(home.place[1] > 5.0 and absf(home.water.level_at(Vector3.ZERO) - level) < 0.05 and _world.water_total() == put, "the lake travels with the island")
	_world.helm.cancel()
	home.place = LabSpace.far(0, 0, 0)
	home.yaw = 0.0
	_world.links.group_of("home")["drift"] = Vector3.ZERO
	_world.links.group_of("home")["spin"] = 0.0
	var all: Array[float] = []
	_slice(home, 1.0)
	_world.links.group_of("home")["drift"] = Vector3.ZERO
	_check(_world.water_total() == put, "cutting through the lake loses no water")
	for i: int in 60 * 25:
		_world.step(1.0 / 60.0)
		all.append(_world.step_ms)
	print("CUT LAKE step ms ", _spread(all), " low isle got ", low.water.total(), " sky ", _world.sky_water, " of ", put)
	_check(low.water.total() > 0, "water falling off lands on the island below")
	_check(_world.water_total() == put, "every unit is still accounted for")
	_world.save_to("user://lab_voyage.json")
	_check(_world.load_from("user://lab_voyage.json") and _world.water_total() == put, "water survives saving")
	_world.finish_meshes()
	await _far()
	_finish()


func _far() -> void:
	var home: LabIsland = _world.island("home")
	home.place = LabSpace.far(200000, 60, -90000)
	_world.space.center = LabSpace.far(200000, 0, -90000)
	home.settle_transform(_world.space)
	var spot := Vector3(-8, 0, 8)
	spot.y = home.volume.top_at(spot) + 0.2
	var walker: Player = _walker(home.to_scene(spot))
	_world.running = true
	await _ticks(60)
	var stood: Vector3 = home.to_island(walker.global_position)
	_world.helm.throttle = 1.0
	_world.helm.turn = 0.0
	var shifts: int = 0
	var slip: float = 0.0
	var off: int = 0
	home.place = LabSpace.moved(home.place, Vector3(0, 0, -480))
	walker.global_position += Vector3(0, 0, -480)
	home.settle_transform(_world.space)
	for i: int in 1200:
		await physics_frame
		if _world.recenter(walker.global_position):
			shifts += 1
		off += 0 if walker.is_on_floor() else 1
		slip = maxf(slip, home.to_island(walker.global_position).distance_to(stood))
	print("FAR shifts ", shifts, " slip m ", slip, " ticks off floor ", off, " scene ", walker.global_position.length())
	_check(shifts >= 1 and slip < 0.1 and off <= 2 and walker.global_position.length() < 700.0, "standing still while the origin moves 200 km out")


func _run_for(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		_world.step(1.0 / 60.0)
