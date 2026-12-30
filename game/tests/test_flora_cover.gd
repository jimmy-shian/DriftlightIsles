extends Persona

var _spot: Vector3


func _initialize() -> void:
	title = "TEST_FLORA_COVER"
	_run()


func _rows(at: Vector3) -> Array:
	var rows: Array = []
	for item: Dictionary in BuildCatalog.parts("hut"):
		var place: Vector3 = at + (item["offset"] as Vector3)
		rows.append({"id": item["id"], "x": place.x, "y": place.y, "z": place.z, "turn": item["turn"], "group": 1})
	return rows


func _trod() -> int:
	var total: int = 0
	for sector: Grove.Sector in scene.scenery.flora.grove.sectors:
		for crop: Grove.Crop in sector.crops:
			total += crop.trod.size()
	return total


func _sorted() -> Array[Vector3]:
	var found: Array[Vector3] = scene.cover.hidden()
	found.sort()
	return found


func _run() -> void:
	wipe("user://persona/cover.json")
	await open("user://persona/cover.json")
	_spot = _crowded()
	check("空地上沒有花草被收起", scene.cover.hidden().is_empty())
	build.import_state(_rows(_spot))
	await steps(6)
	var first: Array[Vector3] = _sorted()
	check("屋裡的花草收起", first.size() > 3 and _trod() > 0, [first.size(), _trod()])
	var poking: Array = []
	for box: AABB in build.boxes():
		for plant: FloraCover.Plant in scene.cover.touching(box):
			if plant.holds < 1:
				poking.append(plant.foot)
	check("沒有花草穿過地板或牆", poking.is_empty(), poking)
	var far: Array = first.filter(func(at: Vector3) -> bool: return at.distance_to(_spot) > 6.0)
	check("遠處花草不受影響", far.is_empty(), far)
	for i: int in 20:
		scene.cover.mark()
		build.changed.emit()
		await steps(1)
	check("重複通知結果相同", _sorted() == first)
	for i: int in 5:
		build.import_state([])
		await steps(2)
		check("拆掉後全部長回 %d" % i, scene.cover.hidden().is_empty() and _trod() == 0, [scene.cover.hidden().size(), _trod()])
		build.import_state(_rows(_spot))
		await steps(2)
		check("重蓋後與第一次相同 %d" % i, _sorted() == first, [_sorted().size(), first.size()])
	build.import_state(_rows(_spot + Vector3.UP * 12.0))
	await steps(3)
	check("高處的建物不影響地面花草", scene.cover.hidden().is_empty(), scene.cover.hidden().size())
	build.import_state(_rows(_spot))
	await steps(3)
	await _turf()
	game.save()
	await reopen()
	await steps(6)
	check("重開後收起的花草相同", _sorted() == first, [_sorted().size(), first.size()])
	finish()


func _idle() -> void:
	for i: int in 1500:
		await steps(1)
		if game.dig.pits.is_idle() and game.dig.pits.ready_at(player.global_position):
			return


func _blades() -> int:
	var total: int = 0
	for plate: DigPlate in game.dig.pits.plates:
		if plate.role == DigPlate.Role.GREEN and is_instance_valid(plate.node):
			total += ((plate.node as MeshInstance3D).mesh as ArrayMesh).surface_get_array_index_len(plate.surface)
	return total


func _turf() -> void:
	build.import_state([])
	await steps(2)
	var lawn: Vector3 = flat_spot(scene.world.point("spawn"))
	await put(lawn + Vector3(0, 0.6, 5.5))
	await _idle()
	var bare: int = _blades()
	build.import_state(_rows(lawn))
	await _idle()
	var trimmed: int = _blades()
	check("屋裡的草皮收起", trimmed < bare and game.dig.pits.covered() > 0, [bare, trimmed])
	for i: int in 3:
		build.import_state([])
		await _idle()
		check("拆掉後草皮長回 %d" % i, _blades() == bare and game.dig.pits.covered() == 0, [bare, _blades()])
		build.import_state(_rows(lawn))
		await _idle()
		check("重蓋後草皮相同 %d" % i, _blades() == trimmed, [trimmed, _blades()])
	build.import_state(_rows(_spot))
	await steps(3)


func _crowded() -> Vector3:
	var best := Vector3.ZERO
	var most: int = 0
	scene.cover._process(0.0)
	for x: int in range(-30, 31, 6):
		for z: int in range(-30, 31, 6):
			var hit: Dictionary = ground(scene.world.point("spawn") + Vector3(x, 2.0, z))
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.97:
				continue
			var at: Vector3 = hit["position"]
			var count: int = scene.cover.touching(AABB(at - Vector3(3, 0.3, 3), Vector3(6, 1, 6))).size()
			if count > most:
				most = count
				best = at
	return best
