extends SceneTree

const RAWS: Array[String] = ["soil", "wood", "jade"]

var _build: BuildSystem
var _bag: Inventory
var _player: Player
var _failed: int = 0
var _passed: int = 0


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 100000:
		print("TEST_BUILD_CUT FAILED timeout")
		quit(1)
	return false


func _initialize() -> void:
	await process_frame
	var stage := Node3D.new()
	root.add_child(stage)
	_player = Player.new()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.position = Vector3(0, 0, 9)
	stage.add_child(_player)
	_build = BuildSystem.new()
	_build.player = _player
	stage.add_child(_build)
	_build.set_active(true)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(30, 1, 30)
	collision.shape = block
	body.add_child(collision)
	body.position = Vector3.DOWN * 0.5
	stage.add_child(body)
	await physics_frame
	var finished: int = 0
	for test: String in ["_volumes", "_cut_once", "_conserve", "_undo_used", "_mend", "_reload", "_tampered", "_plan", "_limits", "_ring"]:
		_build.import_state([])
		_build.plans.import_state({})
		_bag = Inventory.new()
		_build.inventory = _bag
		await physics_frame
		if await call(test) == true:
			finished += 1
	_check(finished == 10, "每段都跑完", finished)
	stage.queue_free()
	for i: int in 4:
		await process_frame
	print("TEST_BUILD_CUT ", "PASSED" if _failed == 0 else "FAILED", " passed=", _passed, " failed=", _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, label: String, detail: Variant = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", label, " ", detail)


func _place(kind: String, at: Vector3 = Vector3.ZERO) -> int:
	_bag.add(kind, {"origin": "home"})
	_build.begin(kind if kind == "flight_stone" else "raw_" + kind)
	_build._fixed = true
	_build._fixed_point = at
	_build._update_ghost()
	_check(_build.confirm(), "放下" + kind, _build.placement_hint())
	_build.cancel()
	var group: int = _build._entries[-1]["group"]
	_build.select_group(group)
	return group


func _cut(amount: int, yaw: int = 0, tilt: int = 0) -> bool:
	if not _build.start_cut():
		return false
	_build.cutter.yaw = yaw
	_build.cutter.tilt = tilt
	_build.cutter.amount = amount
	_build.cutter._refresh()
	return _build.confirm_cut()


func _shares(kind: String) -> int:
	var total: int = _bag.count(kind) * 8 + _bag.count("scrap_" + kind)
	for entry: Dictionary in _build._entries:
		for mat: Dictionary in entry["mats"]:
			total += 8 if mat["kind"] == kind else (1 if mat["kind"] == "scrap_" + kind else 0)
	return total


func _unique() -> bool:
	var seen: Dictionary = {}
	var rows: Array = _bag.export_state()["items"].duplicate()
	for entry: Dictionary in _build._entries:
		rows.append_array(entry["mats"])
	for row: Dictionary in rows:
		if seen.has(row["id"]):
			return false
		seen[row["id"]] = true
	return true


func _volumes() -> bool:
	for id: String in ["raw_soil", "raw_wood", "raw_jade", "flight_stone"]:
		var span: Vector3 = BuildCut._span(id)
		_check(absf(BuildCut.volume(id, []) - span.x * span.y * span.z) < 0.0001, "完整體積 " + id, BuildCut.volume(id, []))
		for yaw: int in 8:
			for rise: float in BuildCutter.TILTS:
				var normal: Vector3 = (Vector3.RIGHT.rotated(Vector3.UP, yaw * PI * 0.25) * cos(deg_to_rad(rise)) + Vector3.UP * sin(deg_to_rad(rise))).normalized()
				var cuts: Array = BuildCut.solve(id, [], normal, 3)
				_check(BuildCut.shares(id, cuts) == 5, "切面切下剛好 3／8", [id, yaw, rise, cuts])
				var kept: float = BuildCut.volume(id, BuildCut.planes(cuts))
				var other: Array[Plane] = [-BuildCut.planes(cuts)[0]]
				_check(absf(kept + BuildCut.volume(id, other) - BuildCut.volume(id, [])) < 0.001, "兩半體積相加不變", [id, yaw, rise])
	return true


func _cut_once() -> bool:
	for kind: String in RAWS:
		_build.import_state([])
		_place(kind)
		var before: AABB = _build._entries[0]["box"]
		_check(_cut(4), "可以切開" + kind)
		var entry: Dictionary = _build._entries[0]
		var after: AABB = entry["box"]
		_check(before.grow(0.001).encloses(after) and after.size.x < before.size.x * 0.62, "外形變小且不超出原範圍", [before, after])
		_check(entry["mats"].size() == 4 and _bag.count("scrap_" + kind) == 4, "切下的份量進背包", entry["mats"].size())
		var shape: ConvexPolygonShape3D = entry["node"].get_child(0).shape
		var hull := AABB(shape.points[0], Vector3.ZERO)
		for at: Vector3 in shape.points:
			hull = hull.expand(at)
		_check(hull.is_equal_approx(_build._soles[entry["form"]]) or hull.size.distance_to(_build._soles[entry["form"]].size) < 0.02, "碰撞與外形一致", [hull, _build._soles[entry["form"]]])
		await physics_frame
		await physics_frame
		var gone := Vector3(before.end.x - before.size.x * 0.2, before.end.y + 1.0, before.get_center().z)
		var stay := Vector3(before.position.x + before.size.x * 0.2, before.end.y + 1.0, before.get_center().z)
		var empty: Dictionary = _build._ray(gone, gone + Vector3.DOWN * 3.0, BuildSystem.PIECE_LAYER)
		var full: Dictionary = _build._ray(stay, stay + Vector3.DOWN * 3.0, BuildSystem.PIECE_LAYER)
		_check(empty.is_empty() and not full.is_empty(), "切掉的一側沒有碰撞", kind)
		var mesh: ArrayMesh = _build._load(entry["form"])[0]
		_check(mesh.surface_get_material(0) != null and mesh.get_faces().size() > 30, "切面保留材質")
	return true


func _conserve() -> bool:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for kind: String in RAWS:
		_build.import_state([])
		_bag = Inventory.new()
		_build.inventory = _bag
		for i: int in 4:
			_place(kind, Vector3(i * 3.0 - 4.0, 0.0, 0.0))
		var total: int = _shares(kind)
		for step: int in 60:
			var entries: Array[Dictionary] = _build._entries
			if random.randf() < 0.3 or entries.is_empty():
				_build.undo()
			else:
				_build.select_group(entries[random.randi_range(0, entries.size() - 1)]["group"])
				if random.randf() < 0.75:
					_cut(random.randi_range(1, 6), random.randi_range(0, 7), random.randi_range(0, 2))
				elif random.randf() < 0.4:
					_build.remove_selected()
			if _shares(kind) != total or not _unique():
				_check(false, "隨機切削後份量不變", [kind, step, _shares(kind), total])
				return true
		_check(true, "隨機切削後份量不變")
	return true


func _undo_used() -> bool:
	_place("soil")
	var row: Dictionary = (_build._entries[0]["mats"][0] as Dictionary).duplicate(true)
	_cut(3)
	_build.undo()
	_check(_build._entries[0]["mats"] == [row] and _bag.count("scrap_soil") == 0 and not _build._entries[0]["extra"].has("cut"), "復原後取回同一份原料", _build._entries[0]["mats"])
	_build.select_group(_build._entries[0]["group"])
	_cut(3)
	_bag.take("scrap_soil")
	_build.undo()
	_check(_build._entries[0]["mats"].size() == 5 and _bag.count("scrap_soil") == 2, "碎料用掉後不能復原")
	return true


func _mend() -> bool:
	_place("soil")
	var id: String = _build._entries[0]["mats"][0]["id"]
	_cut(3)
	_build.remove_selected()
	_check(_bag.count("scrap_soil") == 8 and _bag.supply("soil") == 1, "拆除切過的土塊退回全部碎料")
	_build.begin("raw_soil")
	_build._fixed = true
	_build._fixed_point = Vector3.ZERO
	_build._update_ghost()
	_check(_build.shortage().is_empty() and _build.confirm(), "八份碎料可以再用")
	_check(_build._entries[0]["mats"][0]["id"] == id and _build._entries[0]["mats"][0]["meta"]["origin"] == "home", "拼回時保留來源")
	_build.cancel()
	_build.undo()
	_check(_shares("soil") == 8 and _bag.count("scrap_soil") == 8, "復原後仍是八份碎料", _bag.count("scrap_soil"))
	_check(not _bag.convert("soil").is_empty() and _bag.count("brick") == 2, "碎料可以轉換")
	return true


func _reload() -> bool:
	_place("wood")
	_cut(2, 1, 1)
	_cut(2, 4, 0)
	var box: AABB = _build._entries[0]["box"]
	var state: Variant = JSON.parse_string(JSON.stringify(_build.export_state(), "", true, true))
	var bag: Variant = JSON.parse_string(JSON.stringify(_bag.export_state(), "", true, true))
	_check(SaveTransfer._shape_ok({"version": 1, "build": state, "player": {}, "inventory": bag}), "切過的原料可以匯出")
	_build.import_state(state)
	_bag.import_state(bag)
	_check(_build._entries.size() == 1 and (_build._entries[0]["box"] as AABB).is_equal_approx(box) and _shares("wood") == 8, "讀檔後形狀與份量不變")
	_build.select_group(_build._entries[0]["group"])
	_check(_cut(1, 2, 0) and _shares("wood") == 8, "讀檔後可以再切")
	return true


func _tampered() -> bool:
	_place("soil")
	_cut(3)
	var good: Array = _build.export_state()
	for change: Callable in [
		func(row: Dictionary) -> void: row["cut"] = [[1, 0, 0, 0.0], "x"],
		func(row: Dictionary) -> void: row["cut"] = [[5, 0, 0, 0.0]],
		func(row: Dictionary) -> void: (row["mats"] as Array).pop_back(),
		func(row: Dictionary) -> void: row["cut"] = [[1.0, 0.0, 0.0, 0.02]],
	]:
		var bad: Array = good.duplicate(true)
		change.call(bad[0])
		_build.import_state(bad)
		_check(_build._entries.is_empty() and JSON.stringify(_build.export_state()) == JSON.stringify(bad), "異常切面隔離並保留原資料", bad[0].get("cut"))
	return true


func _plan() -> bool:
	_place("stone")
	_cut(3, 1, 1)
	var id: String = _build.save_plan()
	_check(_build.plans.parts(id)[0]["extra"]["cut"].size() == 1, "藍圖記住切面")
	_build.import_state([])
	_bag = Inventory.new()
	_build.inventory = _bag
	_build.begin(id)
	_check(_build.shortage() == {"stone": 1}, "套用藍圖仍需要整塊原料", _build.shortage())
	_bag.add("stone")
	_build._fixed = true
	_build._fixed_point = Vector3.ZERO
	_build._update_ghost()
	_check(_build.confirm() and _build._entries[0]["mats"].size() == 5 and _bag.count("scrap_stone") == 3, "套用後碎料進背包")
	_build.cancel()
	_build.undo()
	_check(_bag.count("stone") == 1 and _bag.count("scrap_stone") == 0 and _build._entries.is_empty(), "復原後退回整塊", [_bag.count("stone"), _bag.count("scrap_stone")])
	return true


func _limits() -> bool:
	_bag.add("plank")
	_build.begin("bench")
	_build._fixed = true
	_build._fixed_point = Vector3.ZERO
	_build._update_ghost()
	_build.confirm()
	_build.cancel()
	_build.select_group(_build._entries[0]["group"])
	_check(not _build.can_cut() and not _build.start_cut(), "成品零件不能切")
	_build.import_state([])
	_place("soil")
	for i: int in 7:
		_cut(1, i, 0)
	_check(_build._entries[0]["mats"].size() == 8 - BuildCut.LIMIT and not _build.can_cut(), "切面數量有上限", _build._entries[0]["mats"].size())
	_build.import_state([])
	_place("soil")
	_check(_cut(7) and not _build.can_cut(), "最後一份不能再切")
	_build.undo()
	_build.select_group(_build._entries[0]["group"])
	_build.start_cut()
	_build.select_group(0)
	_check(not _build.cutter.active() and not _build.cutter.visible, "取消選取會結束切削")
	return true


func _ring() -> bool:
	var ring := BuildRing.new()
	root.add_child(ring)
	ring.setup(func(parent: Node, icon: String, title: String, size: Vector2) -> Button:
		var made: Button = SoftTheme.tile_button(icon, title, size)
		parent.add_child(made)
		return made)
	for i: int in 6:
		var made: Button = SoftTheme.tile_button("place", str(i), BuildRing.CARD)
		ring.holder().add_child(made)
		ring.add_item("place", made)
	ring.show_face("place")
	_check(ring.pages() == 2, "六個工具分兩頁")
	ring.swipe_start()
	ring.swipe(Vector2(-30, 4))
	_check(ring.front == 0, "小幅滑動不轉面")
	ring.swipe(Vector2(-30, 4))
	ring.swipe(Vector2(-90, 4))
	_check(ring.front == 1, "一次滑動只轉一面", ring.front)
	for i: int in 3:
		ring.turn(1)
	_check(ring.front == 0, "四面可轉一圈")
	ring.swipe_start()
	ring.swipe(Vector2(3, -60))
	_check(ring._pages[0] == 1 and ring.front == 0, "上下滑動翻頁")
	ring.queue_free()
	return true
