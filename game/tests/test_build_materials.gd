extends SceneTree

const WORTH: Dictionary = {"plank": 1, "wood": 4, "brick": 1, "stone": 4, "soil": 2, "sand": 2, "thatch": 1, "flower": 2, "flight_stone": 1, "quartz": 1, "jade": 1}

var _build: BuildSystem
var _bag: Inventory
var _player: Player
var _notes: Array[String] = []
var _failed: int = 0
var _passed: int = 0


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 90000:
		print("TEST_BUILD_MATERIALS FAILED timeout")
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
	_build.noticed.connect(func(message: String) -> void: _notes.append(message))
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(30, 1, 30)
	collision.shape = block
	body.add_child(collision)
	body.position = Vector3.DOWN * 0.5
	stage.add_child(body)
	await physics_frame
	for test: String in ["_stacks", "_soil_stack", "_shapes", "_short", "_convert", "_collision", "_house", "_templates", "_undo_spent", "_legacy", "_glue", "_plans", "_sink", "_rotate_support", "_flight_stone", "_reload", "_random_walk"]:
		_player.position = Vector3(0, 0, 9)
		_player.state = Player.State.GROUND
		_build.import_state([])
		_build.plans.import_state({})
		_bag = Inventory.new()
		_build.inventory = _bag
		_notes.clear()
		await physics_frame
		if await call(test) != true:
			_check(false, test + " 中途停止")
	stage.queue_free()
	for i: int in 4:
		await process_frame
	print("TEST_BUILD_MATERIALS ", _passed, " passed, ", _failed, " failed")
	quit(1 if _failed else 0)


func _check(ok: bool, label: String, detail: Variant = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", label, " ", detail, " ", _build.placement_hint())


func _give(kind: String, amount: int) -> void:
	for i: int in amount:
		_bag.add(kind, {"origin": "home"})


func _aim(at: Vector3) -> void:
	_build._fixed = true
	_build._fixed_point = at
	_build._update_ghost()


func _put(id: String, at: Vector3) -> bool:
	_build.begin(id)
	_aim(at)
	var done: bool = _build.confirm()
	await physics_frame
	return done


func _worth() -> int:
	var total: int = 0
	for row: Dictionary in _bag.export_state()["items"]:
		total += int(WORTH.get(row["kind"], 0))
	for row: Dictionary in _build.export_state():
		for mat: Dictionary in row.get("mats", []):
			total += int(WORTH[mat["kind"]])
	return total


func _unique() -> bool:
	var seen: Dictionary = {}
	var rows: Array = _bag.export_state()["items"].duplicate()
	for row: Dictionary in _build.export_state():
		rows.append_array(row.get("mats", []))
	for row: Dictionary in rows:
		if seen.has(row["id"]):
			return false
		seen[row["id"]] = true
	return true


func _stacks() -> bool:
	var rows: Array = []
	for i: int in 1203:
		rows.append({"id": "stone#%d" % i, "kind": "stone", "category": "stone", "meta": {"origin": "home" if i % 2 else "forest"}})
	_bag.put(rows)
	_give("brick", 3)
	var piles: Array[Dictionary] = _bag.stacks("stone")
	var sizes: Array = piles.map(func(pile: Dictionary) -> int: return pile["ids"].size())
	_check(sizes == [500, 500, 203, 3], "每堆上限 500，滿了另開一堆", sizes)
	_check(_bag.add("stone", {"object_id": "extra"}) == "extra" and _bag.count("stone") == 1204, "堆滿仍可再收")
	_check(int(piles[0]["origins"]["home"]) + int(piles[0]["origins"]["forest"]) == 500, "每堆保留來源")
	var copy := Inventory.new()
	copy.import_state(JSON.parse_string(JSON.stringify(_bag.export_state())))
	_check(copy.count("stone") == 1204 and copy.has("stone#777"), "讀檔保留每份編號")
	var taken: Array[Dictionary] = copy.take_many("stone", 700)
	copy.put(taken)
	_check(copy.count("stone") == 1204 and copy.take_id("stone#777")["meta"]["origin"] == "home", "取出放回仍是同一份")
	copy.add("stone", {"object_id": "same"})
	copy.put([{"id": "same", "kind": "stone", "category": "stone", "meta": {}}])
	_check(copy.count("stone") == 1205, "編號相撞時不吞材料", copy.count("stone"))
	return true


func _soil_stack() -> bool:
	_give("soil", 5)
	var before: Array = _bag.export_state()["items"]
	_build.begin("raw_soil")
	_aim(Vector3(0.5, 0, 0.5))
	for i: int in 3:
		_check(_build.confirm(), "土塊疊第 %d 層" % (i + 1))
		_build._update_ghost()
	var heights: Array = _build.export_state().map(func(row: Dictionary) -> float: return snappedf(row["y"], 0.01))
	_check(heights == [-0.08, 0.42, 0.92], "土塊往上疊，每層半公尺", heights)
	_check(_bag.count("soil") == 2, "一塊用一份土", _bag.count("soil"))
	_aim(Vector3(1.5, 0, 0.5))
	_check(_build.confirm() and is_equal_approx(_build.export_state()[-1]["x"], 1.5) and is_equal_approx(_build.export_state()[-1]["y"], -0.08), "旁邊的土塊吸附對齊")
	_build.cancel()
	_check(_bag.count("soil") == 1, "取消預覽不扣料")
	_build.select_group(int(_build.export_state()[-1]["group"]))
	_build.move_selected()
	_check(_bag.count("soil") == 1, "搬移不扣料")
	_aim(Vector3(4.5, 0, 0.5))
	_check(_build.confirm() and _bag.count("soil") == 1 and _build.count() == 4, "搬到新位置數量不變")
	_build.undo()
	_check(is_equal_approx(_build.export_state()[-1]["x"], 1.5) and _bag.count("soil") == 1, "復原搬移")
	_build.select_group(int(_build.export_state()[-1]["group"]))
	_build.remove_selected()
	_check(_bag.count("soil") == 2, "拆除退回一份土")
	for i: int in 9:
		_build.undo()
	_check(_build.count() == 0 and _bag.count("soil") == 5, "全部復原後土都回來", [_build.count(), _bag.count("soil")])
	var ids: Array = before.map(func(row: Dictionary) -> String: return row["id"])
	var back: Array = _bag.export_state()["items"].map(func(row: Dictionary) -> String: return row["id"])
	ids.sort()
	back.sort()
	_check(ids == back, "退回的是同一份材料")
	return true


func _shapes() -> bool:
	for id: String in BuildCatalog.RAW_ORDER:
		_bag.add(BuildCatalog.PIECES[id]["raw"], {"origin": "home"})
	var x: float = -12.0
	for id: String in BuildCatalog.RAW_ORDER:
		_check(await _put(id, Vector3(x, 0, 3)), "可以直接放 " + BuildCatalog.label(id))
		var entry: Dictionary = _build._entries[-1]
		_check((entry["node"] as Node).get_child_count() > 0 and not _build._ray(entry["position"] + Vector3.UP * 3.0, entry["position"], BuildSystem.PIECE_LAYER).is_empty(), "有碰撞 " + id)
		x += 2.0
	_give("soil", 1)
	_check(await _put("raw_soil", Vector3(-11.5, 1, 3.5)) or _build.count() >= BuildCatalog.RAW_ORDER.size(), "可接著放")
	_give("wood", 1)
	_build.import_state([])
	await physics_frame
	_give("soil", 1)
	await _put("raw_soil", Vector3(0.5, 0, 0.5))
	_give("wood", 1)
	await _put("raw_wood", Vector3(1, 0.5, 0.25))
	_check(is_equal_approx(_build.export_state()[-1]["y"], 0.42), "原木能架在土塊上", _build.export_state()[-1])
	_give("plank", 1)
	_check(await _put("floor_wood", Vector3(0, 0.95, 0)), "木地板能鋪在原型建材上", [_build._anchor, _build._soles["floor_wood"], _build._entries.map(func(row: Dictionary) -> AABB: return row["box"])])
	return true


func _short() -> bool:
	_give("plank", 3)
	_build.begin("hut")
	_aim(Vector3(1, 0, 1))
	_check(_build.valid and _build._ghost.get_child_count() == 17 and _build._guide.visible, "材料不足仍看得到預覽")
	_check(not _build.confirm() and _build.count() == 0, "材料不足不能放")
	_check(_build.shortage() == {"plank": 15, "thatch": 2} and "木板×15" in _build.placement_hint() and "草束×2" in _build.placement_hint(), "列出還缺什麼", _build.shortage())
	_check(_bag.count("plank") == 3 and not _build.can_undo(), "失敗不扣料也不留紀錄")
	_build.begin("raw_soil")
	_aim(Vector3(6.5, 0, 0.5))
	_check(not _build.confirm() and "土×1" in _build.placement_hint(), "沒有土就不能放土塊")
	return true


func _convert() -> bool:
	for source: String in ItemCatalog.CONVERT:
		var recipe: Array = ItemCatalog.CONVERT[source]
		var id: String = _bag.add(source, {"origin": "forest"})
		var had: int = _bag.count(recipe[0])
		var batch: Dictionary = _bag.convert(source)
		_check(_bag.count(source) == 0 and _bag.count(recipe[0]) == had + int(recipe[1]), "轉換 " + ItemCatalog.label(source))
		_check(_bag._items[batch["to"][0]]["meta"]["origin"] == "forest" and _bag._items[batch["to"][0]]["meta"]["from"] == id, "轉換後保留來源 " + source)
	_check(_bag.convert("wood").is_empty(), "沒有材料不能轉換")
	for id: String in BuildCatalog.ORDER:
		var total: int = 0
		for amount: int in BuildCatalog.cost(id).values():
			total += amount
		_check(total >= 1 and total <= 4, "用量少 " + id, total)
	_bag = Inventory.new()
	_build.inventory = _bag
	_give("wood", 1)
	_check(await _put("wall_wood", Vector3(0, 0, 1)), "木板不夠時由木枝補上")
	_check(_bag.count("wood") == 0 and _bag.count("plank") == 3, "剩下的木板留在背包")
	_build.undo()
	_build.undo()
	_check(_build.count() == 0 and _bag.count("wood") == 1 and _bag.count("plank") == 0, "復原時連同轉換一起還原")
	_bag.add("amethyst")
	_build.begin("flight_stone")
	_aim(Vector3(4.5, 0, 0.5))
	_check(not _build.confirm() and _bag.count("amethyst") == 1, "礦石不會自動被轉掉")
	return true


func _collision() -> bool:
	var wood: String = _bag.add("wood", {"object_id": "branch", "origin": "forest"})
	var other: String = _bag.add("soil", {"object_id": wood + "~0", "origin": "home"})
	var totals: Array[int] = []
	var observer := func() -> void: totals.append(_worth())
	_bag.changed.connect(observer)
	var batch: Dictionary = _bag.convert("wood")
	_check(totals == [6] and _bag.count("plank") == 4, "轉換只通知一次完整庫存", totals)
	_check(not batch["to"].has(other) and _bag.has(batch["to"][0]), "編號撞到別件物品時保留實際產物編號")
	_check(_bag.revert(batch) and _bag.has(wood) and _bag.has(other) and _bag.count("plank") == 0, "復原只取回這一批轉換，不誤取別人的土")
	_check(not _bag.revert(batch) and _worth() == 6 and _unique(), "同一筆轉換不能重覆退回")
	_bag.changed.disconnect(observer)
	return true


func _house() -> bool:
	_give("wood", 6)
	_give("flower", 2)
	var before: int = _worth()
	var totals: Array[int] = []
	var observer := func() -> void: totals.append(_worth())
	_bag.changed.connect(observer)
	_check(await _put("hut", Vector3(1, 0, 1)), "放下整屋")
	_check(totals == [before], "庫存只在整屋和扣料一起完成後通知", totals)
	_check(_build.count() == 17 and _worth() == before and _unique(), "整屋材料守恆", [_worth(), before])
	_check(_bag.count("wood") == 1 and _bag.count("plank") == 2, "整屋用掉 18 片木板", [_bag.count("wood"), _bag.count("plank")])
	_check(not _build.confirm() and _worth() == before, "連按不多扣")
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.move_selected()
	_check(_worth() == before, "搬移途中材料仍在存檔裡")
	_build.cancel()
	_check(_build.count() == 17 and _worth() == before, "取消搬移")
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.remove_selected()
	_check(_build.count() == 0 and _worth() == before, "拆除全數退回")
	_build.undo()
	_check(_build.count() == 17 and _worth() == before and _unique(), "復原拆除不複製")
	_build.undo()
	_check(_build.count() == 0 and _worth() == before and _bag.count("wood") == 6, "復原放置", [_worth(), _bag.count("wood")])
	_check(totals == [before, before, before, before], "拆除與復原不會送出一半的材料帳", totals)
	_bag.changed.disconnect(observer)
	return true


func _templates() -> bool:
	var costs: Dictionary = {
		"hut": {"plank": 18, "thatch": 2},
		"stone_house": {"brick": 15, "plank": 5},
		"pergola": {"plank": 7, "brick": 1, "thatch": 1},
		"deck": {"plank": 12},
	}
	for id: String in BuildCatalog.TEMPLATE_ORDER:
		_bag = Inventory.new()
		_build.inventory = _bag
		for kind: String in costs[id]:
			_give(kind, costs[id][kind])
		var before: int = _worth()
		_build.begin(id)
		_aim(Vector3(1, 0, 1))
		_check(_build.needs() == costs[id] and _build.shortage().is_empty(), id + " 預覽列出完整用量", _build.needs())
		_check(_build.confirm() and _bag.size() == ItemCatalog.INSTRUMENTS.size() and _worth() == before and _unique(), id + " 依預覽扣料，不多扣或複製")
		_build.cancel()
		_build.undo()
		_check(_build.count() == 0 and _worth() == before and _unique(), id + " 復原後材料完整退回")
		await physics_frame
	return true


func _undo_spent() -> bool:
	_give("plank", 1)
	await _put("bench", Vector3(3, 0, 3))
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.remove_selected()
	var kept: Dictionary = _bag.take("plank")
	_build.undo()
	_check(_build.count() == 0 and _build.can_undo() and "材料已經用掉" in _notes[-1], "材料用掉後不能憑空復原", _notes)
	var other: String = _bag.add("soil", {"object_id": kept["id"]})
	_build.undo()
	_check(_build.count() == 0 and _build.can_undo() and _bag.has(other, "soil"), "復原不拿同編號的其他材料補缺")
	_give("plank", 1)
	_build.undo()
	_check(_build.count() == 1 and _bag.count("plank") == 0 and _bag.has(other, "soil") and _unique(), "補回同類材料就能復原")
	return true


func _legacy() -> bool:
	var old: Array = [{"id": "bench", "x": 2.0, "y": 0.0, "z": 3.0, "turn": 1, "group": 7}, {"id": "future_piece", "x": 1.0, "mats": [{"id": "a", "kind": "glass"}], "group": 9}, {"id": "table", "x": -4.0, "y": 0.0, "z": 3.0, "turn": 0, "group": 8, "tone": "blue"}]
	_build.import_state(old)
	_check(_build.count() == 2 and _bag.size() == 3, "舊建物保留，不追扣")
	var saved: Array = _build.export_state()
	_check(saved.has(old[1]) and saved[1]["tone"] == "blue", "不認得的內容原樣保留", saved)
	_build.select_group(7)
	_build.remove_selected()
	_check(_bag.size() == 3 and "免費" in _notes[-1], "舊建物拆除不會生出材料")
	_build.undo()
	_check(_build.count() == 2 and _build.export_state().has(old[1]), "復原也保留不認得的內容")
	_build.import_state([{"id": "bench"}, {"id": "future_piece", "group": 2500}, "future_row"])
	var assigned: int = _build.export_state()[0]["group"]
	_check(assigned > 2500, "補編舊建物群組時避開未來版本的群組")
	_build.select_group(assigned)
	_build.remove_selected()
	_build.undo()
	_check(_build.count() == 1 and _build.export_state().has("future_row"), "復原不會丟掉未知格式的建物紀錄")
	return true


func _glue() -> bool:
	_give("soil", 4)
	for x: float in [0.5, 1.5, 6.5]:
		await _put("raw_soil", Vector3(x, 0, 0.5))
	_build.cancel()
	var groups: Array = _build.export_state().map(func(row: Dictionary) -> int: return row["group"])
	_check(groups[0] != groups[1], "碰在一起不會自動黏住")
	_build.select_group(groups[0])
	_check(not _build.glue_with(groups[2]), "隔著距離不能黏")
	_build.start_glue()
	_build._tap_piece(_build._entries[1]["node"])
	_check(_build.selected_size() == 2 and _build.gluing, "主動黏合", _build.selected_size())
	_build.start_glue()
	var before: int = _worth()
	_build.move_selected()
	_aim(Vector3(-4, 0, 4))
	_check(_build.confirm() and _build.selected_size() == 2 and _worth() == before, "黏合後整組搬移")
	_build._tap_piece(_build._group(_build.selected_group)[0]["node"])
	_check(not _build.selected_piece.is_empty(), "再點一次選到單件")
	_build.move_selected()
	_build.remove_selected()
	_check(_build.count() == 3 and _build.current == "" and "先拆開" in _notes[-1], "黏著時不能單獨拿走")
	_build.split_selected()
	_check(_build.selected_size() == 1, "拆開後單獨選取")
	_build.remove_selected()
	_check(_build.count() == 2 and _bag.count("soil") == 2, "拆開後可單獨拿走")
	for i: int in 3:
		_build.undo()
	groups = _build.export_state().map(func(row: Dictionary) -> int: return row["group"])
	_check(groups[0] == groups[1] and _worth() == before, "黏合與拆開都能復原", groups)
	return true


func _plans() -> bool:
	_give("plank", 5)
	await _put("floor_wood", Vector3(0, 0, 0))
	await _put("bench", Vector3(0, 0.12, 0))
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.glue_with(int(_build.export_state()[1]["group"]))
	var id: String = _build.save_plan()
	_check(id != "" and _build.plans.parts(id).size() == 2, "儲存布局")
	var data: Dictionary = JSON.parse_string(JSON.stringify(_build.plans.export_state()))
	_check(not "mats" in JSON.stringify(data) and not "plank" in JSON.stringify(data), "藍圖只記布局，不記材料")
	data["later"] = 1
	_build.plans.import_state(data)
	_check(_build.plans.parts(id).size() == 2 and _build.plans.export_state()["later"] == 1, "藍圖讀檔")
	var before: int = _worth()
	_check(await _put(id, Vector3(7, 0, 1)), "套用藍圖")
	_check(_build.count() == 4 and _bag.count("plank") == 1 and _worth() == before, "套用照樣消耗材料")
	_build._update_ghost()
	_aim(Vector3(-7, 0, 1))
	_check(not _build.confirm() and _build.shortage() == {"plank": 1}, "材料不足時藍圖只能預覽")
	_build.erase_plan(id)
	_check(_build.plans.ids().is_empty() and _build.count() == 4 and _build.current == "", "刪藍圖不影響建物")
	var unknown: Dictionary = {"id": "future", "new_field": 6}
	var broken: Dictionary = {"id": 9, "parts": [{"id": "bench", "x": []}]}
	data["rows"].append_array([unknown, broken, "future_row"])
	data["next"] = {}
	_build.plans.import_state(data)
	_check(_build.plans.ids() == [id], "異常藍圖隔離，其他藍圖照常選用")
	var rows: Array = _build.plans.export_state()["rows"]
	_check(rows.has(unknown) and rows.has(broken) and rows.has("future_row"), "未知藍圖資料不因讀檔而消失")
	return true


func _sink() -> bool:
	_give("soil", 3)
	_build.begin("raw_soil")
	_aim(Vector3(0.5, 0, 0.5))
	for i: int in 3:
		_build.confirm()
		_build._update_ghost()
	_build.cancel()
	await physics_frame
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.remove_selected()
	_check(_build._falls.size() == 1 and "支撐" in _notes[-1], "抽掉底下就失去支撐", _notes)
	for i: int in 45:
		await physics_frame
	var mid: Array = _build.export_state()
	_check(float(mid[0]["y"]) > 0.05 and float(mid[0]["y"]) < 0.42 and mid[0].has("adrift"), "緩慢下降", mid[0]["y"])
	var kept: Array = JSON.parse_string(JSON.stringify(mid))
	_build.import_state(kept)
	for i: int in 120:
		await physics_frame
	_check(_build._falls.is_empty() and float(_build.export_state()[0]["y"]) < 0.02 and is_equal_approx(float(_build.export_state()[1]["y"]) - float(_build.export_state()[0]["y"]), 0.5), "中斷重開後繼續降到地面", _build.export_state())
	_check(_build.selected_group != 0 and "停下來" in _notes[-1], "停下後讓玩家處理")
	_build.remove_selected()
	_check(_build.count() == 1 and _bag.count("soil") == 2, "回收得到材料", _bag.count("soil"))
	return true


func _rotate_support() -> bool:
	_build._add_entry("raw_wood", Vector3(0, -0.08, 0.25), 0, 1)
	_build._add_entry("raw_quartz", Vector3(0.75, 0.42, 0.25), 0, 2)
	await physics_frame
	_build.select_group(1)
	_build.rotate_step()
	_check(_build._falls.size() == 1 and _build._falls[0]["groups"] == [2], "轉走支撐的原木後，只有上方的礦石緩降", _build._falls)
	_build.undo()
	_check(_build._falls.is_empty() and _build.export_state()[0]["turn"] == 0, "復原旋轉也復原支撐")
	return true


func _flight_stone() -> bool:
	_give("flight_stone", 1)
	_give("plank", 4)
	_player.position = Vector3(0, 6, 6)
	_player.state = Player.State.CLOSED_HOVER
	_build.begin("flight_stone")
	_check(_build.valid and _build.confirm() and is_equal_approx(_build.export_state()[0]["y"], 6.0), "飛行石可以放在半空")
	await physics_frame
	_build.begin("floor_wood")
	_build._update_ghost()
	_check(_build.valid and _build.confirm() and absf(float(_build.export_state()[1]["y"]) - 6.42) < 0.02, "地板鋪在飛行石上", _build.export_state()[-1])
	_build.cancel()
	var before: Array = _build.export_state()
	for i: int in 90:
		await physics_frame
	_check(_build.export_state() == before, "飛行石只懸浮，不會自己移動")
	_player.position = Vector3(0, 6, 8)
	_build.begin("floor_wood")
	_check(_build.valid and _build.confirm() and is_equal_approx(_build.export_state()[2]["y"], _build.export_state()[1]["y"]), "懸空地板能往旁邊接", _build.export_state()[-1])
	_build.cancel()
	_build.select_group(int(_build.export_state()[0]["group"]))
	_player.position = Vector3(12, 6, 12)
	_build.remove_selected()
	for i: int in 60:
		await physics_frame
	var dropped: float = 6.42 - float(_build.export_state()[0]["y"])
	_check(dropped > 0.2 and dropped < 1.0 and _build.count() == 2, "拆掉飛行石後整片緩降", dropped)
	_build.undo()
	_check(_build.count() == 3 and _build._falls.is_empty() and _bag.count("flight_stone") == 0, "復原接回飛行石")
	return true


func _reload() -> bool:
	_give("wood", 6)
	_give("flower", 1)
	_give("soil", 3)
	var before: int = _worth()
	await _put("hut", Vector3(1, 0, 1))
	await _put("raw_soil", Vector3(6.5, 0, 0.5))
	var text: String = JSON.stringify([_build.export_state(), _bag.export_state()])
	var data: Array = JSON.parse_string(text)
	_bag = Inventory.new()
	_build.inventory = _bag
	_bag.import_state(data[1])
	_build.import_state(data[0])
	_check(_worth() == before and _unique(), "讀檔後總量一致", [_worth(), before])
	_build.select_group(int(_build.export_state()[0]["group"]))
	_build.remove_selected()
	_check(_worth() == before and _bag.count("plank") == 20, "讀檔後拆除仍退回原材料", _bag.count("plank"))
	return true


func _random_walk() -> bool:
	_give("soil", 8)
	_give("wood", 5)
	_give("stone", 4)
	_give("flower", 3)
	var before: int = _worth()
	var random := RandomNumberGenerator.new()
	random.seed = 41
	var ids: Array[String] = ["raw_soil", "raw_wood", "raw_stone", "floor_wood", "wall_stone", "bench", "planter", "roof_thatch"]
	var steps: int = 0
	for i: int in 160:
		var pick: float = random.randf()
		if pick < 0.5:
			_build.begin(ids[random.randi() % ids.size()])
			_aim(Vector3(random.randi_range(-10, 10), 0, random.randi_range(-10, 5)))
			steps += int(_build.confirm())
		elif pick < 0.75 and _build.count() > 0:
			_build.cancel()
			_build.select_group(int(_build._entries[random.randi() % _build.count()]["group"]))
			if pick < 0.62:
				_build.remove_selected()
			else:
				_build.move_selected()
				_aim(Vector3(random.randi_range(-10, 10), 0, random.randi_range(-10, 5)))
				_build.confirm()
		elif pick < 0.8:
			_bag.convert("wood")
		else:
			_build.undo()
		await physics_frame
		if _worth() != before or not _unique():
			_check(false, "隨機操作第 %d 步後材料不守恆" % i, [_worth(), before])
			return true
	_check(steps > 20, "隨機操作 160 步都守恆", steps)
	return true
