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


func _run() -> void:
	_open()
	var home: LabIsland = _world.found("home", LabVolume.island(7, 20.0, 10.0), LabSpace.far(0, 0, 0))
	var isle: LabIsland = _world.found("isle", LabVolume.island(9, 11.0, 7.0), LabSpace.far(0, 0, -60))
	_world.helm.take("home")
	_world.finish_meshes()
	await _ticks(3)
	var hut := {"kind": "wood", "at": Vector3(0, isle.volume.top_at(Vector3(0, 0, 9)), 9), "size": Vector3(2, 2, 2)}
	_world.put_prop(isle, "hut", hut)
	var mass: Array[int] = [home.volume.mass(), isle.volume.mass()]
	var shapes: Array[PackedByteArray] = [home.volume.data.duplicate(), isle.volume.data.duplicate()]
	var hits: Array = [0]
	_world.impact.bumped.connect(func(_a: String, _b: String, speed: float) -> void:
		hits[0] += 1
		print("BUMP ", speed))
	_world.helm.throttle = 1.0
	var cost: Array[float] = []
	for i: int in 1500:
		_world.step(1.0 / 60.0)
		cost.append(_world.impact.last_ms)
		if i % 200 == 0:
			await physics_frame
	print("IMPACT ms ", _spread(cost), " hits ", hits[0], " wounds ", _world.impact.wounds.size())
	_check(hits[0] > 0 and _world.impact.wounds.size() > 0, "ramming leaves local damage")
	_check(_world.islands.size() == 2, "ramming never splits an island")
	_check(isle.props.has("hut"), "ramming never takes a building")
	var lost: float = 1.0 - float(home.volume.mass() + isle.volume.mass()) / (mass[0] + mass[1])
	print("LOST share ", lost)
	_check(lost > 0.0 and lost < 0.05, "damage stays small")
	_world.helm.cancel()
	_world.save_to("user://lab_impact.json")
	_check(_world.load_from("user://lab_impact.json") and _world.impact.wounds.size() > 0, "damage is saved")
	home = _world.island("home")
	isle = _world.island("isle")
	_world.running = false
	var from: int = Time.get_ticks_usec()
	_world.impact.repair("home")
	_world.impact.repair("isle")
	print("REPAIR ms ", (Time.get_ticks_usec() - from) / 1000.0)
	_check(home.volume.data == shapes[0] and isle.volume.data == shapes[1], "repair restores the exact shape for free")
	_finish()
