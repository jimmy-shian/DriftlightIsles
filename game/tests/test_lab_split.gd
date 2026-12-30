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
	var land: LabIsland = _world.found("home", LabVolume.island(7, 24.0, 12.0), LabSpace.far(0, 0, 0))
	_world.finish_meshes()
	print("TRIANGLES ", land.triangle_count())
	await _ticks(3)
	var before: int = _world.earth_total()
	var hut := {"kind": "wood", "group": "hut", "at": Vector3(12, land.volume.top_at(Vector3(12, 0, 2)), 2), "size": Vector3(2, 2, 2)}
	var wall: Dictionary = hut.duplicate()
	wall["at"] = Vector3(14, land.volume.top_at(Vector3(14, 0, 2)), 2)
	_world.put_prop(land, "hut:1", hut)
	_world.put_prop(land, "hut:2", wall)
	var hole := Vector3(-9, 0, 4)
	for y: int in range(8, -18, -2):
		_world.dig(land.to_scene(Vector3(hole.x, y, hole.z)), 1.8)
	_check(is_nan(land.volume.top_at(hole)), "a shaft goes right through")
	_check(_world.islands.size() == 1, "a shaft alone does not split")
	_world.finish_meshes()
	await _ticks(2)
	var query := PhysicsRayQueryParameters3D.create(land.to_scene(hole + Vector3.UP * 12), land.to_scene(hole + Vector3.DOWN * 40), 1)
	_check(root.world_3d.direct_space_state.intersect_ray(query).is_empty(), "collision is open through the shaft")
	for y: int in range(-10, 2, 2):
		_world.fill(land.to_scene(Vector3(hole.x, y, hole.z)), 2.2, LabVolume.STONE)
	_world.finish_meshes()
	await _ticks(2)
	_check(not root.world_3d.direct_space_state.intersect_ray(query).is_empty(), "filling closes collision again")
	_check(_world.earth_total() == before, "earth is conserved through digging and filling")
	var cut: Dictionary = _slice(land, 6.0)
	_check(_world.islands.size() == 2 and cut["born"].size() == 1, "one full cut makes exactly one child")
	if _world.islands.size() < 2:
		_finish()
		return
	var child: LabIsland = _world.island(cut["born"][0])
	print("EDIT worst ms ", cut["worst"], " split ms ", _world.split_ms, " cells ", land.solid_units, " + ", child.solid_units)
	_check(child.id == "home/1" and child.origin_id == "home" and child.lineage == ["home"], "child keeps its own id and its parent")
	_check(child.core_id == "" and child.managed_by == "core:home", "parent core looks after the child")
	_check(child.props.has("hut:1") and child.props.has("hut:2"), "the whole hut goes with its ground")
	_check(_world.earth_total() == before, "earth is conserved through the split")
	var spikes: Array[float] = []
	for i: int in 60:
		await physics_frame
		spikes.append(_world.step_ms)
	print("REBUILD step ms ", _spread(spikes))
	_check(land.is_settled() and child.is_settled(), "both meshes settle within a second")
	var gap: float = child.to_scene(child.middle).distance_to(land.to_scene(land.middle))
	await _ticks(180)
	_check(child.to_scene(child.middle).distance_to(land.to_scene(land.middle)) > gap + 0.5, "the pieces drift apart")
	var ops: int = _world.history.undo_list.size()
	var why: String = ""
	var backs: int = 0
	while _world.islands.size() > 1 and why == "":
		why = _world.history.undo()
		backs += 1
	_check(why == "" and _world.islands.size() == 1 and _world.dormant.has("home/1"), "undo joins them and remembers the id " + why)
	print("UNDO split ms ", _world.history.last_ms)
	_check(land.props.has("hut:1") and _world.earth_total() == before, "undo returns the hut and the earth")
	for i: int in backs:
		why = _world.history.redo()
	_check(why == "" and _world.islands.has("home/1") and _world.island("home/1").props.has("hut:2"), "redo brings back the same child " + why)
	print("REDO split ms ", _world.history.last_ms, " ops ", ops)
	_check(_world.earth_total() == before, "earth is conserved through undo and redo")
	child = _world.island("home/1")
	var again: Dictionary = _slice(child, 15.0)
	_check(again["born"].size() >= 1 and _world.island(again["born"][0]).lineage == ["home", "home/1"], "a child can split again and keeps its line")
	while _world.history.undo() == "":
		pass
	_check(_world.earth_total() == before, "undoing everything keeps the ledger exact")
	_world.finish_meshes()
	for id: String in _world.islands.keys():
		print("LAND ", id, " cells ", _world.island(id).solid_units)
	var bytes: int = _world.save_to("user://lab_split.json")
	print("SAVE bytes ", bytes, " static memory MB ", OS.get_static_memory_usage() / 1048576.0)
	_finish()
