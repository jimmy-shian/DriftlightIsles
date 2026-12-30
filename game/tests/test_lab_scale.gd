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
	_world.running = false
	var still: float = OS.get_static_memory_usage() / 1048576.0
	var from: int = Time.get_ticks_usec()
	var shape: LabVolume = LabVolume.island(7, 100.0, 32.0, 6.0)
	print("GENERATE ms ", (Time.get_ticks_usec() - from) / 1000.0, " grid ", shape.size, " samples ", shape.data.size())
	from = Time.get_ticks_usec()
	var land: LabIsland = _world.found("home", shape, LabSpace.far(0, 0, 0), true, false)
	_world.finish_meshes()
	print("FIRST BUILD ms ", (Time.get_ticks_usec() - from) / 1000.0, " triangles ", land.triangle_count(), " memory MB ", OS.get_static_memory_usage() / 1048576.0 - still)
	await _ticks(3)
	var digs: Array[float] = []
	var ticks: Array[float] = []
	for i: int in 20:
		var at := Vector3(-40 + i * 4, 0, 10)
		at.y = land.volume.top_at(at)
		_world.dig(at, 2.2)
		digs.append(_world.edit_ms)
		for j: int in 6:
			_world.step(1.0 / 60.0)
			ticks.append(_world.step_ms)
			await process_frame
	print("DIG ms ", _spread(digs))
	print("STEP ms ", _spread(ticks))
	var top := Vector3(0, land.volume.top_at(Vector3(0, 0, -20)) + 0.5, -20)
	_world.fill(top, 2.0, LabVolume.GRASS)
	print("FILL ms ", _world.edit_ms)
	from = Time.get_ticks_usec()
	land.measure()
	print("MEASURE ms ", (Time.get_ticks_usec() - from) / 1000.0)
	from = Time.get_ticks_usec()
	var pieces: int = land.volume.components().size()
	print("COMPONENTS ms ", (Time.get_ticks_usec() - from) / 1000.0)
	_check(pieces == 1, "a large island is still one piece")
	for index: int in land.volume.data.size():
		var cell_x: int = index % land.volume.size.x
		if (cell_x == 150 or cell_x == 151) and index > land.volume.size.x * land.volume.size.z * 5:
			land.volume.data[index] = 0
	var parts: Array[PackedInt32Array] = land.volume.components()
	parts.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return LabVolume.run_cells(a) > LabVolume.run_cells(b))
	print("PARTS ", parts.map(LabVolume.run_cells))
	var frozen: LabVolume = land.volume.copy()
	from = Time.get_ticks_usec()
	frozen.take_part(parts[1], false)
	print("TAKE PART ms ", (Time.get_ticks_usec() - from) / 1000.0)
	_world.split(land, parts, land.volume.copy(), {})
	print("SPLIT ms ", _world.split_ms, " islands ", _world.islands.size())
	_check(_world.islands.size() == 2, "a large island can split")
	from = Time.get_ticks_usec()
	var bytes: int = _world.save_to("user://lab_scale.json")
	print("SAVE bytes ", bytes, " ms ", (Time.get_ticks_usec() - from) / 1000.0)
	_check(bytes > 0, "it saves")
	_world.finish_meshes()
	_finish()
