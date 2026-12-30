extends SceneTree

const SEEDS: Array[int] = [401, 402, 405, 422, 428, 433]
const MOVES: int = 90
const LIMIT_MS: int = 400000

var _failed: int = 0
var _world: LabWorld
var _random := RandomNumberGenerator.new()
var _earth: int = 0
var _water: int = 0
var _log: Array[String] = []


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMIT_MS:
		print("FAIL timeout")
		quit(1)
	return false


func _run() -> void:
	var seeds: Array[int] = SEEDS.duplicate()
	for part: String in OS.get_cmdline_user_args():
		if part.begins_with("--seeds="):
			seeds.clear()
			var ends: PackedStringArray = part.trim_prefix("--seeds=").split("-")
			for one: int in range(int(ends[0]), int(ends[1]) + 1):
				seeds.append(one)
	for one: int in seeds:
		await _storm(one)
	print("TEST_LAB_STORM ", "PASSED" if _failed == 0 else "FAILED %d" % _failed)
	quit(mini(_failed, 1))


func _storm(one: int) -> void:
	await process_frame
	_random.seed = one
	_log.clear()
	_world = LabWorld.new()
	_world.running = false
	root.add_child(_world)
	_world.found("home", LabVolume.island(one, 11.0, 7.0, 2.0, Vector4(-3, 2, 4, 2)), LabSpace.far(0, 0, 0))
	_world.found("isle", LabVolume.island(one + 50, 9.0, 6.0, 2.0, Vector4(0, 0, 3, 2)), LabSpace.far(26, 1, 0))
	_world.found("far", LabVolume.island(one + 90, 8.0, 6.0, 2.0, Vector4(0, 0, 3, 2)), LabSpace.far(-24, -1, 6))
	var walker := Node3D.new()
	root.add_child(walker)
	walker.global_position = Vector3(3, 4, 3)
	_world.ride(walker)
	for id: String in ["home", "isle"]:
		var land: LabIsland = _world.island(id)
		var at := Vector3(4.0, 0.0, -3.0)
		at.y = land.volume.top_at(at)
		_world.put_prop(land, "crate:" + id, {"kind": "wood", "at": at}, false)
		land.water.pour(land.volume.to_cell(land.volume.origin + Vector3(land.volume.size) * 0.5 + Vector3.UP * 3.0), 3000)
	_world.history.take("起點", "home")
	_count()
	for move: int in MOVES:
		var what: String = _act()
		_log.append(what)
		for i: int in _random.randi_range(1, 12):
			_world.step(1.0 / 60.0)
		if move % 10 == 0:
			await physics_frame
		var wrong: String = _broken(what)
		if wrong != "":
			_failed += 1
			print("FAIL seed ", one, " move ", move, " ", what, " ", wrong, " ", _log.slice(-6))
			break
	for id: String in _world.islands:
		_world.island(id).finish_jobs()
	_world.free()
	walker.free()


func _count() -> void:
	_earth = _world.earth_total()
	_water = _world.water_total()


func _any() -> LabIsland:
	return _world.islands.values()[_random.randi_range(0, _world.islands.size() - 1)]


func _spot(land: LabIsland) -> Vector3:
	var at: Vector3 = land.middle + Vector3(_random.randf_range(-0.9, 0.9), 0.0, _random.randf_range(-0.9, 0.9)) * land.reach
	var top: float = land.volume.top_at(at)
	at.y = top if not is_nan(top) else land.middle.y
	return land.to_scene(at)


func _act() -> String:
	var land: LabIsland = _any()
	var other: LabIsland = _any()
	match _random.randi_range(0, 19):
		0, 1, 2:
			_world.dig(_spot(land), _random.randf_range(1.2, 2.4))
			return "dig " + land.id
		3, 4:
			for kind: int in _world.store:
				if int(_world.store[kind]) > 0:
					_world.fill(_spot(land), 1.8, kind)
					return "fill " + land.id
			return "fill none"
		5, 6:
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
			_world.sever(land, land.to_scene(land.middle) + way * _random.randf_range(0.0, 3.0), way.cross(Vector3.UP))
			return "sever " + land.id
		7, 8, 9:
			return "undo %s %s" % ["" if _world.history.undo_list.is_empty() else _world.history.undo_list.back()["kind"], _world.history.undo()]
		10:
			return "redo %s %s" % ["" if _world.history.redo_list.is_empty() else _world.history.redo_list.back()["kind"], _world.history.redo()]
		11, 12:
			var ends: Array[Vector3] = _world.growth.closest(land, other)
			if land != other and not ends.is_empty():
				_world.links.tie([LabLinks.BRIDGE, LabLinks.ROPE][_random.randi_range(0, 1)], land.id, land.to_island(ends[0]), other.id, other.to_island(ends[1]))
			return "tie %s %s" % [land.id, other.id]
		13:
			if not _world.links.links.is_empty():
				_world.links.untie(_world.links.links.keys()[_random.randi_range(0, _world.links.links.size() - 1)])
			return "untie"
		14:
			_world.history.take("第二份", ["home", land.id][_random.randi_range(0, 1)])
			return "take"
		15, 16:
			var title: String = ["起點", "第二份"][_random.randi_range(0, 1)]
			var done: Dictionary = _world.history.restore(title, _random.randf() < 0.4)
			_earth = _world.earth_total()
			return "restore %s %s" % [title, done["refuse"]]
		17:
			_world.helm.take("home")
			_world.helm.sail_to_island(other.id)
			return "sail " + other.id
		18:
			_world.helm.cancel()
			return "anchor"
		19:
			var kept: Dictionary = JSON.parse_string(JSON.stringify(_world.export_state()))
			_world.import_state(kept)
			return "load"
	return ""


func _broken(what: String) -> String:
	if what.begins_with("undo") or what.begins_with("redo"):
		_earth = _world.earth_total() if _world.history.undo_list.any(func(op: Dictionary) -> bool: return op["kind"] == "restore") or _world.history.redo_list.any(func(op: Dictionary) -> bool: return op["kind"] == "restore") else _earth
	var mended: int = _world.earth_total()
	if mended != _earth and _world.impact.wounds.is_empty() and _world.growth.grown == 0:
		return "土量 %d %d" % [_earth, mended]
	_earth = mended
	if _world.water_total() != _water:
		return "水量 %d %d" % [_water, _world.water_total()]
	if not _world.islands.has("home"):
		return "主島消失"
	var seen: Dictionary = {}
	for group: Dictionary in _world.links.groups:
		for land: Variant in group["members"]:
			if not is_instance_valid(land) or _world.islands.get(land.id) != land or seen.has(land.id):
				return "群組引用錯誤"
			seen[land.id] = true
	if seen.size() != _world.islands.size():
		return "群組缺島 %s %s" % [seen.keys(), _world.islands.keys()]
	for id: String in _world.links.links:
		var link: Dictionary = _world.links.links[id]
		if not _world.islands.has(link["a"]) or not _world.islands.has(link["b"]) or link["a"] == link["b"]:
			return "連結錯誤 " + str(link)
		if (link["kind"] != LabLinks.FUSED) != is_instance_valid(_world.links._views.get(id)):
			return "連結外觀錯誤 " + id
	if _world.links._views.size() > _world.links.links.size():
		return "連結外觀殘留"
	var things: Dictionary = {}
	for id: String in _world.islands:
		var land: LabIsland = _world.island(id)
		if _world.dormant.has(id):
			return "島同時存在與休眠 " + id
		if land.id != id or land.get_parent() != _world or not land.position.is_finite() or land.volume.data.size() != land.water.cells.size():
			return "島資料錯誤 " + id
		for prop: String in land.props:
			if things.has(prop) or _world.bag.has(prop) or _world.vault.has(prop):
				return "物件重複 " + prop
			things[prop] = true
		for index: int in land.water._wet:
			if land.water.cells[index] < 0 or land.water.cells[index] > LabWater.FULL or land.water.cells[index] > 0 and land.volume.data[index] >= LabVolume.SOLID:
				return "水格錯誤 " + id
	if things.size() + _world.bag.size() + _world.vault.size() != 2:
		return "物件數量 %d" % things.size()
	var rider: Dictionary = _world.riders[0]
	if rider["island"] != "" and not _world.islands.has(rider["island"]) or not (rider["node"] as Node3D).global_position.is_finite():
		return "旅人引用錯誤 " + str(rider["island"])
	return ""
