extends SceneTree

const SAVE: String = "user://test_build_home.json"

var _failures: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _build: BuildSystem
var _hud: GameHud


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 150000:
		print("TEST_BUILD_HOME FAILED timeout")
		quit(1)
	return false


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	await _open()
	await _spend()
	await _crash()
	await _tray()
	await _bag()
	_scene.queue_free()
	await _steps(4)
	_wipe()
	print("TEST_BUILD_HOME ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = true
	_scene.save_path = SAVE
	root.add_child(_scene)
	await process_frame
	_game = _scene.gameplay
	_build = _game.build
	_hud = _game.hud
	await _steps(45)


func _wipe() -> void:
	for snapshot: String in SaveStore.snapshots(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(snapshot))
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _written() -> void:
	_check("操作後排入存檔", _game._asked_since >= 0 or _game._task != -1)
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 15000 and (_game._asked_since >= 0 or _game._task != -1):
		await process_frame


func _saved() -> Dictionary:
	return SaveStore.load_from(SAVE)


func _held(state: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in state["inventory"]["items"]:
		if row["category"] != "instrument":
			ids.append(row["id"])
	for row: Dictionary in state["build"]:
		for mat: Dictionary in row.get("mats", []):
			ids.append(mat["id"])
	ids.sort()
	return ids


func _spend() -> void:
	for i: int in 3:
		_game.inventory.add("soil", {"origin": "home"})
	_game.save()
	var before: Array[String] = _held(_saved())
	_hud.toggle_build()
	_build.begin("raw_soil")
	await _steps(4)
	_check("土塊有落點", _build.valid, _build.placement_hint())
	_hud.confirm_build()
	await _written()
	var state: Dictionary = _saved()
	_check("放下後自動存檔，扣料與建物同時寫入", state["build"].size() == 1 and _held(state) == before and _game.inventory.count("soil") == 2, state["build"])
	await _steps(4)
	_hud.confirm_build()
	await _steps(4)
	_build.cancel()
	_build.select_group(_build._entries[0]["group"])
	var block: Vector3 = (_build._entries[0]["box"] as AABB).get_center() - _game.player.global_position
	_game.follow.yaw = atan2(-block.x, -block.z)
	_check("可以切削放好的土塊", _build.start_cut())
	await create_timer(0.6).timeout
	_check("切削時旅人不擋住原料", absf(wrapf(_game.follow.yaw - atan2(-block.x, -block.z), -PI, PI)) > 0.5)
	_build.select_group(0)
	_build.select_group(int(_build.export_state()[1]["group"]))
	_build.move_selected()
	_game.save()
	_check("搬到一半存檔不缺不重複", _held(_saved()) == before and _saved()["build"].size() == 2)
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.save_plan()
	await _written()
	_check("藍圖寫入存檔", _saved().get("blueprints", {}).get("rows", []).size() == 1)


func _crash() -> void:
	var before: Array[String] = _held(_saved())
	_scene.queue_free()
	await _steps(5)
	await _open()
	_check("重開後材料與建物一致", _held(_game.export_world()) == before and _build.count() == 2, [_held(_game.export_world()), before])
	_check("重開後藍圖還在", _build.plans.ids().size() == 1)
	_build.set_active(true)
	for group: int in [int(_build.export_state()[0]["group"]), int(_build.export_state()[1]["group"])]:
		_build.select_group(group)
		_build.remove_selected()
	_check("重開後拆除退回全部", _game.inventory.count("soil") == 3 and _build.count() == 0, _game.inventory.count("soil"))
	await _written()
	_check("退回後自動存檔", _held(_saved()) == before)


func _tray() -> void:
	_hud._pick_tab(_hud._raw_grid)
	await _steps(2)
	_check("原料頁顯示土塊", (_hud._chips["raw_soil"] as Button).is_visible_in_tree() and _hud._counts["raw_soil"].text == "3")
	_build.begin("hut")
	await _steps(4)
	_check("材料不足仍有預覽並列出總用量和缺料", _build._ghost.get_child_count() == 17 and _hud._lacking and "用 木板×18、草束×2" in _hud._cost_label.text and "還缺木板×18、草束×2" in _hud._cost_label.text, _hud._cost_label.text)
	_hud.confirm_build()
	_check("按下時說明還缺什麼", _hud._toast.visible and "還缺" in _hud._toast_label.text and _build.count() == 0, _hud._toast_label.text)
	_build.begin("raw_soil")
	await _steps(4)
	_check("材料夠時顯示用量", not _hud._lacking)
	_hud.confirm_build()
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	await _steps(2)
	_check("選取後出現黏合與存藍圖", _hud._glue.is_visible_in_tree() and _hud._keep_plan.is_visible_in_tree() and not _hud._split.is_visible_in_tree())
	_hud._keep_plan.pressed.emit()
	_check("同一份藍圖重複存不會變多", _build.plans.ids().size() == 1, _build.plans.ids().size())
	_check("第二張不同的藍圖存得進去", _build.plans.store([{"id": "raw_soil", "offset": Vector3.ZERO, "turn": 0}, {"id": "raw_soil", "offset": Vector3(1.0, 0.0, 0.0), "turn": 0}]) != "")
	_hud._pick_tab(_hud._homes_grid)
	await _steps(2)
	_check("整屋頁列出藍圖", _hud._homes_grid.get_children().size() == 6, _hud._homes_grid.get_children().size())
	var id: String = _build.plans.ids()[1]
	_hud._on_plan(id)
	_check("點藍圖開始預覽", _build.current == id)
	_hud._on_plan(id)
	_check("第一次只提醒", _build.plans.ids().size() == 2)
	_hud._on_plan(id)
	_check("再按才刪除", _build.plans.ids().size() == 1 and _build.count() == 1)
	_hud.toggle_build()


func _bag() -> void:
	var bag: BagPanel = _hud._bag_panel
	_game.inventory.add("wood", {"origin": "forest"})
	_hud._open_page(bag)
	bag.show_category("wood")
	await _steps(2)
	_check("有木枝就能轉換", (bag.convert_buttons["wood"] as Button).is_visible_in_tree())
	bag._turn_into("wood")
	await _written()
	_check("轉成木板並存檔", _game.inventory.count("plank") == 4 and _game.inventory.count("wood") == 0 and _saved()["inventory"]["items"].any(func(row: Dictionary) -> bool: return row["kind"] == "plank"))
	_check("用完後按鈕收起", not (bag.convert_buttons["wood"] as Button).visible)
	_hud.go_back()
