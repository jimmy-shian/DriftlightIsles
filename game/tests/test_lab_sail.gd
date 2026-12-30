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
	made.position = at
	root.add_child(made)
	_world.ride(made)
	return made


func _run() -> void:
	_open()
	var home: LabIsland = _world.found("home", LabVolume.island(7, 20.0, 10.0), LabSpace.far(0, 0, 0))
	var isle: LabIsland = _world.found("isle", LabVolume.island(9, 11.0, 7.0), LabSpace.far(38, 0, 0))
	var tow: LabIsland = _world.found("tow", LabVolume.island(11, 9.0, 6.0), LabSpace.far(0, 0, 44))
	var block: LabIsland = _world.found("block", LabVolume.island(13, 14.0, 8.0), LabSpace.far(0, 0, -260))
	_world.helm.take("home")
	_world.finish_meshes()
	var hut := {"kind": "wood", "at": Vector3(6, home.volume.top_at(Vector3(6, 0, 4)), 4), "size": Vector3(2, 2, 2)}
	_world.put_prop(home, "hut", hut)
	var walker: Player = _walker(home.to_scene(Vector3(-4, home.volume.top_at(Vector3(-4, 0, 3)) + 0.3, 3)))
	await _ticks(40)
	_check(walker.is_on_floor(), "traveler stands on the island")
	var stood: Vector3 = home.to_island(walker.global_position)
	var bridge: String = _world.links.tie(LabLinks.BRIDGE, "home", Vector3(18, 0, 0), "isle", Vector3(-9, 0, 0))
	var rope: String = _world.links.tie(LabLinks.ROPE, "home", Vector3(0, -1, 17), "tow", Vector3(0, -1, -7))
	var off: Vector3 = home.to_island(isle.position)
	var turned: float = isle.yaw - home.yaw
	_world.helm.throttle = 1.0
	_world.helm.turn = 0.6
	_world.helm.climb = 0.5
	var steps: Array[float] = []
	var slip: float = 0.0
	var stretch: float = 0.0
	var wobble: float = 0.0
	var airborne: int = 0
	var span: float = _world.links.links[rope]["length"]
	for i: int in 900:
		await physics_frame
		steps.append(_world.step_ms)
		slip = maxf(slip, home.to_island(walker.global_position).distance_to(stood))
		wobble = maxf(wobble, home.to_island(isle.position).distance_to(off))
		airborne += 0 if walker.is_on_floor() else 1
		stretch = maxf(stretch, home.to_scene(Vector3(0, -1, 17)).distance_to(tow.to_scene(Vector3(0, -1, -7))) / span)
	print("DRIVE step ms ", _spread(steps))
	print("DRIVE went ", LabSpace.distance(home.place, LabSpace.far(0, 0, 0)), " yaw ", home.yaw, " speed ", home.drift.length())
	print("SLIP m ", slip, " bridge drift m ", wobble, " rope stretch ", stretch, " off floor ticks ", airborne)
	_check(LabSpace.distance(home.place, LabSpace.far(0, 0, 0)) > 20.0 and absf(home.yaw) > 0.5 and home.position.y > 5.0, "the helm moves, turns and lifts the island")
	_check(slip < 0.05 and airborne == 0, "traveler does not slide")
	_check(wobble < 0.01 and absf(wrapf(isle.yaw - home.yaw - turned, -PI, PI)) < 0.0001, "the bridge keeps both islands rigid")
	_check(stretch < 1.2 and LabSpace.distance(tow.place, LabSpace.far(0, 0, 44)) > 8.0, "the rope tows with slack")
	_check((home.props["hut"]["at"] as Vector3) == hut["at"], "the hut stays put on its island")
	walker.intent.move = Vector2(0, 1)
	var from: Vector3 = home.to_island(walker.global_position)
	await _ticks(60)
	walker.intent.move = Vector2.ZERO
	var walked: float = home.to_island(walker.global_position).distance_to(from)
	print("WALK m ", walked)
	_check(walked > 3.0 and walked < 6.5 and walker.is_on_floor(), "walking works while under way")
	await _ticks(40)
	walker.intent.request_jump()
	var leap: Vector3 = home.to_island(walker.global_position)
	await _ticks(70)
	print("JUMP off by m ", home.to_island(walker.global_position).distance_to(leap))
	_check(walker.is_on_floor() and home.to_island(walker.global_position).distance_to(leap) < 0.3, "a jump lands on the same spot")
	await _ticks(20)
	stood = home.to_island(walker.global_position)
	var size: int = _world.save_to("user://lab_sail.json")
	var place: PackedFloat64Array = home.place.duplicate()
	_world.running = false
	await _ticks(30)
	var t: int = Time.get_ticks_usec()
	_check(_world.load_from("user://lab_sail.json"), "the save loads")
	print("LOAD ms ", (Time.get_ticks_usec() - t) / 1000.0, " bytes ", size)
	_world.finish_meshes()
	home = _world.island("home")
	_check(LabSpace.distance(home.place, place) < 0.0001, "the island comes back where it was")
	_check(home.to_island(walker.global_position).distance_to(stood) < 0.01, "the traveler comes back to the same spot on it")
	_world.running = true
	await _ticks(60)
	_check(walker.is_on_floor() and home.to_island(walker.global_position).distance_to(stood) < 0.1, "the traveler still stands after loading")
	_check(_world.links.links.size() == 2 and _world.links.group_of("isle") == _world.links.group_of("home") and _world.links.group_of("tow") != _world.links.group_of("home"), "bridge and rope survive saving")
	_world.links.untie(bridge)
	_check(_world.links.group_of("isle") != _world.links.group_of("home"), "removing the bridge frees the island")
	_world.helm.cancel()
	home.place = LabSpace.far(0, 0, 0)
	home.yaw = 0.0
	_world.links.group_of("home")["drift"] = Vector3.ZERO
	_world.links.group_of("home")["spin"] = 0.0
	_world.island("tow").place = LabSpace.far(0, 0, 44)
	_world.island("isle").place = LabSpace.far(400, 0, 0)
	_world.helm.sail_to(LabSpace.far(0, 0, -560))
	Engine.physics_ticks_per_second = 60
	var arrived: Array = [false]
	_world.helm.arrived.connect(func() -> void: arrived[0] = true)
	var hits: Array = [0]
	_world.impact.bumped.connect(func(_a: String, _b: String, _s: float) -> void: hits[0] += 1)
	var dodged: bool = false
	for i: int in 9000:
		_world.step(1.0 / 60.0)
		dodged = dodged or _world.helm.dodging
		if i % 300 == 0:
			await physics_frame
		if arrived[0]:
			print("AUTO arrived s ", i / 60.0)
			break
	_check(arrived[0] and dodged and hits[0] == 0, "autopilot goes over the island in the way and arrives")
	_check(_world.helm.sail_to_island("block"), "an island can be the goal")
	arrived[0] = false
	hits[0] = 0
	var crashed: Array[String] = []
	_world.impact.bumped.connect(func(a: String, b: String, speed: float) -> void: crashed.append("%s %s %.2f" % [a, b, speed]))
	for i: int in 9000:
		_world.step(1.0 / 60.0)
		if i % 300 == 0:
			await physics_frame
		if arrived[0]:
			break
	home = _world.island("home")
	var goal: LabIsland = _world.island("block")
	var apart: float = home.to_scene(home.middle).distance_to(goal.to_scene(goal.middle)) - home.reach - goal.reach
	print("DOCK gap m ", apart, " bumps ", crashed)
	_check(arrived[0] and apart > 0.0 and apart < 16.0 and not crashed.any(func(text: String) -> bool: return text.contains("block")), "it stops beside the goal without touching it")
	_world.helm.sail_to(LabSpace.far(300, 0, 0))
	for i: int in 900:
		_world.step(1.0 / 60.0)
	_check(_world.helm.is_sailing() and _world.island("home").drift.length() > 0.5, "it is under way again")
	_world.helm.cancel()
	for i: int in 420:
		_world.step(1.0 / 60.0)
	_check(not _world.helm.is_sailing() and _world.island("home").drift.length() < 0.05, "cancel brings it to rest")
	_finish()
