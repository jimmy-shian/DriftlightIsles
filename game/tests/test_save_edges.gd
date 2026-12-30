extends SceneTree

const DIR: String = "user://test_save_edges"
const MAIN: String = DIR + "/world.json"

var _failures: int = 0
var _scene: MilestoneOne
var _game: Gameplay


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe()
	_shelf()
	_wipe()
	await _pit()
	await _export_target()
	await _damaged_island()
	await _damaged_rows()
	await _sailing()
	await _moving()
	_wipe()
	print("TEST_SAVE_EDGES ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _shelf() -> void:
	var world: Dictionary = {"version": 1, "world_id": "a", "build": [], "player": {}}
	SaveStore.save_to(MAIN, world)
	var made: Dictionary = WorldShelf.add(MAIN, world)
	WorldShelf.activate(MAIN, MAIN)
	WorldShelf.activate(MAIN, made["path"])
	var index: String = WorldShelf._index(MAIN)
	_check("切換後記得目前世界", WorldShelf.active_path(MAIN) == made["path"])
	DirAccess.copy_absolute(index, index + ".tmp")
	DirAccess.remove_absolute(index)
	_check("切換寫到一半中斷仍開啟選定的世界", WorldShelf.active_path(MAIN) == made["path"], WorldShelf.active_path(MAIN))
	WorldShelf.activate(MAIN, made["path"])
	WorldShelf.activate(MAIN, made["path"])
	_write(index, "{bad")
	_check("索引損壞時用備份找回目前世界", WorldShelf.active_path(MAIN) == made["path"], WorldShelf.active_path(MAIN))


func _pit() -> void:
	await _open()
	while not _game.life._awake or not _game.gather._grown:
		await physics_frame
	var spot: Vector3 = await _pit_spot()
	_check("找到能挖的位置", spot.is_finite())
	for level: int in [1, 2, 3]:
		if level == 1:
			_game.dig.pits.open(spot, "soil")
		_game.dig.pits.set_level(0, level)
		await _settled()
	_game._place_player(spot + Vector3.DOWN * (DigShape.DEPTHS[3] - 0.1), 0.0, false)
	for i: int in 40:
		await physics_frame
	var low: float = _scene.player.global_position.y
	_check("站在坑底存檔", low < spot.y - 1.0 and _game.save(), [low, spot.y])
	await _close()
	_scene = _make()
	root.add_child(_scene)
	_game = _scene.gameplay
	_check("讀檔時先移到坑口上方", _scene.player.global_position.y > spot.y, [_scene.player.global_position.y, spot.y])
	for i: int in 30:
		await physics_frame
	_check("地面重建前不會陷在土裡", _scene.player.global_position.y > spot.y - 0.3, [_scene.player.global_position.y, spot.y])
	await _close()


func _pit_spot() -> Vector3:
	var spawn: Vector3 = _scene.world.point("spawn")
	for ring: int in range(3, 9):
		for i: int in 16:
			var over: Vector3 = spawn + Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)) * ring * 4.0
			var hit: Dictionary = _scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3.UP * 8.0, over + Vector3.DOWN * 8.0, 1))
			if hit.is_empty():
				continue
			_game._place_player(hit["position"] + Vector3.UP, 0.0, false)
			for wait: int in 200:
				await physics_frame
				if _game.dig.pits.ready_at(hit["position"]) and not _game.dig.pits.pending_at(hit["position"]):
					break
			if _game.dig.refusal(hit["position"], 3) == "":
				return hit["position"]
	return Vector3.INF


func _settled() -> void:
	for i: int in 600:
		await physics_frame
		if _game.dig.pits.is_idle():
			return


func _export_target() -> void:
	_wipe()
	var world: Dictionary = {"version": 1, "world_id": "a", "build": [], "player": {}}
	SaveStore.save_to(MAIN, world)
	var made: Dictionary = WorldShelf.add(MAIN, world)
	await _open()
	var before: String = FileAccess.get_file_as_string(made["path"])
	_check("匯出不能覆寫另一個世界", not _game.export_to(made["path"]) and FileAccess.get_file_as_string(made["path"]) == before)
	_check("匯出不能覆寫世界索引", not _game.export_to(WorldShelf._index(MAIN)))
	_check("匯出到別的位置", _game.export_to(DIR + "/out.json"))
	await _close()


func _damaged_island() -> void:
	_wipe()
	await _open()
	_game.save()
	await _close()
	var data: Dictionary = SaveStore.load_from(MAIN)
	data["islands"]["links"].erase("made")
	var text: String = JSON.stringify(data)
	_write(MAIN, text)
	await _open()
	_check("試驗島欄位缺漏時仍有完整的島", _game.shape.root_land() != null and _game.shape.root_land().volume != null)
	_check("試驗島資料無法讀取時告知玩家", _game.has_node("SaveNotice"))
	_game.save()
	_game.save()
	_check("保留無法讀取的原檔", text in _kept(), _kept().size())
	await _close()


func _damaged_rows() -> void:
	_wipe()
	var spawn := Vector3(2.0, 1.0, 3.0)
	var piece: Dictionary = {"id": "bench", "x": spawn.x, "y": spawn.y, "z": spawn.z, "turn": 0, "group": 1}
	var bad: Dictionary = piece.merged({"x": null, "group": 2}, true)
	var odd: Dictionary = piece.merged({"x": 9.0, "group": null, "turn": []}, true)
	var far: Dictionary = piece.merged({"y": 1e300, "group": 3}, true)
	var last: Dictionary = piece.merged({"x": 14.0, "group": 4}, true)
	_write(MAIN, JSON.stringify({"version": 1, "build": [piece, bad, odd, far, last], "player": {"x": null}, "dig": {"pits": [[null, 0, 0, 1, 1, "soil"], [30.0, 5.0, 30.0, 1, 1, "soil"]], "digs": null, "ores": {"a": {"turn": 3, "until": 0}}}, "inventory": {"items": [{"id": "stone#4", "kind": "stone"}], "next": null}}))
	await _open()
	_check("一件建材壞掉不影響其他建材", _game.build.count() == 3, _game.build.count())
	_check("一個坑壞掉不影響其他坑與礦脈", _game.dig.pits.pits.size() == 1 and _game.dig.ores.export_state().has("a"), _game.dig.export_state())
	_check("編號壞掉仍保留背包", _game.inventory.has("stone#4"))
	_check("壞欄位告知玩家並留下副本", _game.has_node("SaveNotice") and _kept().size() == 1, _kept().size())
	_check("極大值不會讓之後都無法保存", _game.save())
	_check("修復後仍可匯出", _game.export_to(DIR + "/out.json"))
	await _close()
	_wipe()
	_write(MAIN, JSON.stringify({"version": 1, "build": [piece, "future_row"], "player": {}}))
	await _open()
	_game.save()
	_check("未知格式的建物紀錄保留且不誤報損壞", "future_row" in SaveStore.load_from(MAIN)["build"] and not _game.has_node("SaveNotice") and _kept().is_empty())
	await _close()


func _sailing() -> void:
	_wipe()
	await _open()
	_game.shape.sail("wetland")
	for i: int in 240:
		await physics_frame
	_check("航行中存檔", _game.shape.land_world.helm.is_sailing() and _game.save())
	var at: PackedFloat64Array = _game.shape.root_land().place.duplicate()
	await _close()
	await _open()
	for i: int in 60:
		await physics_frame
	var land: LabIsland = _game.shape.root_land()
	_check("讀檔後繼續航行", _game.shape.land_world.helm.is_sailing() and _game.shape.bound_for == "wetland" and LabSpace.distance(land.place, at) < 12.0 and land.drift.length() > 0.5, [land.place, at, land.drift])
	await _close()


func _moving() -> void:
	_wipe()
	await _open()
	_game.build.import_state([{"id": "bench", "x": 2.0, "y": 1.0, "z": 3.0, "turn": 0, "group": 1, "mats": [{"id": "plank#1", "kind": "plank"}]}, {"id": "bench", "x": 9.0, "y": 1.0, "z": 3.0, "turn": 0, "group": 2}])
	_game.build.set_active(true)
	_game.build.select_group(1)
	_game.build.move_selected()
	_check("搬移中存檔", _game.build.count() == 1 and _game.save())
	var rows: Array = SaveStore.load_from(MAIN)["build"]
	_check("搬移中的建材留在存檔原位", rows.size() == 2 and rows[0]["x"] == 2.0 and rows[0]["mats"].size() == 1, rows)
	await _close()


func _make() -> MilestoneOne:
	var made: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	made.save_path = MAIN
	return made


func _open() -> void:
	_scene = _make()
	root.add_child(_scene)
	_game = _scene.gameplay
	for i: int in 10:
		await physics_frame


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _kept() -> Array:
	var texts: Array = []
	for file: String in DirAccess.get_files_at(DIR):
		if ".damaged-" in file:
			texts.append(FileAccess.get_file_as_string(DIR + "/" + file))
	return texts


func _wipe() -> void:
	for home: String in [WorldShelf.folder(MAIN), DIR]:
		DirAccess.make_dir_recursive_absolute(home)
		for file: String in DirAccess.get_files_at(home):
			DirAccess.remove_absolute(home + "/" + file)


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", str(detail).left(300))
	if not passed:
		_failures += 1
