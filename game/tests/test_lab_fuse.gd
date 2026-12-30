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
	var one: LabIsland = _world.found("one", LabVolume.island(7, 15.0, 8.0), LabSpace.far(0, 0, 0))
	var two: LabIsland = _world.found("two", LabVolume.island(9, 12.0, 7.0), LabSpace.far(32, 0, 0))
	_world.finish_meshes()
	_world.running = false
	await _ticks(2)
	var hut := {"kind": "wood", "at": Vector3(8, one.volume.top_at(Vector3(8, 0, 8)), 8), "size": Vector3(2, 2, 2)}
	_world.put_prop(one, "hut", hut)
	var ends: Array[Vector3] = _world.growth.closest(one, two)
	print("GAP m ", ends[0].distance_to(ends[1]))
	_check(not _world.growth.touching("one", "two"), "the islands start apart")
	_world.growth.pace = 20.0
	var joined: Array = []
	_world.growth.fused.connect(func(a: String, b: String) -> void: joined.append([a, b]))
	var sizes: Array[int] = [one.solid_units + two.solid_units]
	var cost: Array[float] = []
	for i: int in 60 * 90:
		_world.step(1.0 / 60.0)
		cost.append(_world.step_ms)
		if i % 60 == 0:
			sizes.append(one.volume.solid_count() + two.volume.solid_count())
		if not joined.is_empty():
			print("FUSED after s ", i / 60.0 * _world.growth.pace, " of play time")
			break
	print("FUSE step ms ", _spread(cost), " growth worst ms ", _world.growth.worst_ms)
	var jump: int = 0
	for i: int in range(1, sizes.size()):
		jump = maxi(jump, sizes[i] - sizes[i - 1])
	_check(joined.size() == 1, "long closeness joins the ground")
	print("LARGEST step in cells ", jump)
	_check(jump < 160, "the neck grows bit by bit")
	_check(_world.islands.size() == 2 and one.core_id == "core:one" and two.core_id == "core:two", "both ids and cores remain")
	_check(one.props.has("hut") and one.prop_supported(one.props["hut"]), "the hut is untouched")
	_check(_world.links.group_of("one") == _world.links.group_of("two"), "joined islands move as one")
	_world.finish_meshes()
	await _ticks(2)
	var link: Dictionary = _world.links.links.values()[0]
	var a: Vector3 = one.to_scene(link["at_a"])
	var b: Vector3 = two.to_scene(link["at_b"])
	var bare: int = 0
	for i: int in 21:
		var at: Vector3 = a.lerp(b, i / 20.0)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 9, at + Vector3.DOWN * 9, 1)
		if root.world_3d.direct_space_state.intersect_ray(ray).is_empty():
			bare += 1
	_check(bare == 0, "one can walk across the neck")
	_world.growth.pace = 0.0
	var middle: Vector3 = (a + b) * 0.5
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	for s: int in range(-8, 9, 2):
		for h: int in range(-8, 9, 2):
			_world.dig(middle + side * s + Vector3.UP * h, 2.4)
	_check(_world.links.links.is_empty() and _world.islands.has("one") and _world.islands.has("two"), "cutting the neck parts them with the same ids")
	_world.growth.pace = 60.0
	var born: Array = _slice(one, 0.0)["born"]
	_check(born.size() == 1, "a child is cut off")
	if born.is_empty():
		_finish()
		return
	var child: LabIsland = _world.island(born[0])
	var small: int = child.solid_units
	var half: float = 0.0
	var ripe: Array = []
	_world.growth.core_formed.connect(func(id: String) -> void: ripe.append(id))
	for i: int in 60 * 90:
		_world.step(1.0 / 60.0)
		if i == 300:
			half = child.maturity
		if ripe.has(child.id):
			print("CORE after s ", i / 60.0 * 60.0, " of play time, cells ", small, " to ", child.solid_units)
			break
	_check(half > 0.0 and half < 1.0 and ripe.has(child.id), "the core grows in over time")
	_check(child.core_id == "core:" + child.id and child.managed_by == child.core_id and child.lineage == ["one"], "the new core is its own but the line stays")
	_check(child.solid_units > small, "the child gains ground")
	_world.save_to("user://lab_fuse.json")
	_check(_world.load_from("user://lab_fuse.json") and _world.island(born[0]).core_id == "core:" + str(born[0]), "maturity survives saving")
	_world.finish_meshes()
	_finish()
