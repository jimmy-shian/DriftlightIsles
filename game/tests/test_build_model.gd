extends SceneTree

const WORTH: Dictionary = {"plank": 2, "thatch": 4}
const SOURCES: Array[String] = ["wood", "stone", "soil", "sand", "flower", "quartz", "jade"]
const SEEDS: Array[int] = [11, 12, 13, 14, 15, 16]
const STEPS: int = 700
const PLAYER_HOME := Vector3(0, 0, 14)

var _build: BuildSystem
var _bag: Inventory
var _player: Player
var _stage: Node3D
var _failed: int = 0
var _passed: int = 0
var _random := RandomNumberGenerator.new()
var _log: Array[String] = []
var _added: int = 0
var _perched: Dictionary = {}


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 280000:
		print("TEST_BUILD_MODEL FAILED timeout ", _log.slice(-12))
		quit(1)
	return false


func _initialize() -> void:
	await process_frame
	_stage = Node3D.new()
	root.add_child(_stage)
	_player = Player.new()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.position = PLAYER_HOME
	_stage.add_child(_player)
	_build = BuildSystem.new()
	_build.player = _player
	_stage.add_child(_build)
	_slab(Vector3.DOWN * 0.5, Vector3(40, 1, 40))
	await physics_frame
	var wanted: PackedStringArray = OS.get_cmdline_user_args()
	for test: String in ["_shared_scraps", "_undo_while_cutting", "_move_while_cutting", "_turn_while_cutting", "_fall_past_neighbour", "_place_on_falling", "_undo_over_hole", "_undo_under_fill", "_crowded_support", "_turn_off_edge", "_split_shed", "_take_middle", "_land_on_waiting", "_placed_body", "_fuzz"]:
		if not wanted.is_empty() and not wanted.has(test) and not (test == "_fuzz" and wanted[0].is_valid_int()):
			continue
		await _fresh()
		await call(test)
	_stage.queue_free()
	for i: int in 4:
		await process_frame
	print("TEST_BUILD_MODEL ", "PASSED" if _failed == 0 else "FAILED", " passed=", _passed, " failed=", _failed)
	quit(1 if _failed else 0)


func _slab(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	collision.shape = block
	body.add_child(collision)
	body.position = at
	_stage.add_child(body)
	return body


func _fresh() -> void:
	_build.set_active(false)
	_build.import_state([])
	_build.plans.import_state({})
	_bag = Inventory.new()
	_build.inventory = _bag
	_player.global_position = PLAYER_HOME
	_build.set_active(true)
	_log.clear()
	_added = 0
	_perched.clear()
	await _ticks(3)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _check(ok: bool, label: String, detail: Variant = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", label, " ", detail)


func _give(kind: String, count: int = 1) -> void:
	for i: int in count:
		_bag.add(kind, {"origin": "home"})
		_added += 8


func _aim(at: Vector3) -> void:
	_build._fixed = true
	_build._fixed_point = at
	_build._update_ghost()


func _place(id: String, at: Vector3) -> int:
	_build.begin(id)
	_aim(at)
	_check(_build.confirm(), "放下" + id, _build.placement_hint())
	_build.cancel()
	await _ticks(2)
	return _build._entries[-1]["group"]


func _cut(group: int, amount: int, yaw: int = 0, tilt: int = 0) -> bool:
	_build.select_group(group)
	if not _build.start_cut():
		return false
	_build.cutter.yaw = yaw
	_build.cutter.tilt = tilt
	_build.cutter.amount = amount
	_build.cutter._refresh()
	return _build.confirm_cut()


func _piece(group: int) -> Dictionary:
	for entry: Dictionary in _build._entries:
		if int(entry["group"]) == group:
			return entry
	return {}


func _value(row: Dictionary) -> int:
	var kind: String = row["kind"]
	if kind in ItemCatalog.INSTRUMENTS:
		return 0
	if kind.begins_with(ItemCatalog.SCRAP):
		return 1
	if kind == "brick":
		return 2 if str(row["meta"].get("from", "")).begins_with("stone") else 4
	return int(WORTH.get(kind, 8))


func _total() -> int:
	var total: int = 0
	for row: Dictionary in _bag._items.values():
		total += _value(row)
	for row: Variant in _build.export_state():
		for mat: Dictionary in row.get("mats", []):
			total += _value(mat)
	return total


func _problem() -> String:
	if _total() != _added:
		return "材料總量 %d 應為 %d" % [_total(), _added]
	var seen: Dictionary = {}
	for id: String in _bag._items:
		seen[id] = true
	var state: Array = _build.export_state()
	for row: Variant in state:
		if not _build._knows(row):
			return "建物不合法 " + str(row).left(200)
		var counts: Dictionary = {}
		for mat: Dictionary in row.get("mats", []):
			if seen.has(mat["id"]):
				return "編號重複 " + mat["id"]
			seen[mat["id"]] = true
			counts[mat["kind"]] = int(counts.get(mat["kind"], 0)) + 1
		if not row.has("cut") and counts != BuildCatalog.cost(row["id"]):
			return "用料不符 %s %s" % [row["id"], counts]
	var totals: Dictionary = {}
	for row: Dictionary in _bag._items.values():
		totals[row["kind"]] = int(totals.get(row["kind"], 0)) + 1
	for kind: String in _bag._totals:
		if _bag.count(kind) != int(totals.get(kind, 0)):
			return "計數不符 " + kind
	for entry: Dictionary in _build._entries:
		if not is_instance_valid(entry["node"]) or int((entry["node"] as Node).get_meta("group")) != int(entry["group"]) or int(entry["group"]) >= _build._next_group:
			return "群組不一致"
	if _build.selected_group != 0 and _build._group(_build.selected_group).is_empty():
		return "選到不存在的群組"
	if not _build.selected_piece.is_empty() and not _owned(_build.selected_piece):
		return "選到不存在的構件"
	if _build.cutter.active() and (not _owned(_build.cutter.entry) or _build.selected_group != int(_build.cutter.entry["group"])):
		return "切削對象已經不在"
	var falling: Dictionary = {}
	for fall: Dictionary in _build._falls:
		for group: int in fall["groups"]:
			if falling.has(group):
				return "同一組重複下沉"
			falling[group] = true
	return ""


func _owned(entry: Dictionary) -> bool:
	return is_instance_valid(entry["node"]) and _build._entries.any(func(row: Dictionary) -> bool: return is_same(row, entry))


func _shared_scraps() -> void:
	_give("wood", 2)
	var first: int = await _place("raw_wood", Vector3(-4, 0, 0))
	var second: int = await _place("raw_wood", Vector3(4, 0, 0))
	_check(_cut(first, 4) and _cut(second, 4), "兩根原木各切一半")
	_build.select_group(first)
	_build.remove_selected()
	var whole: String = _piece(second)["mats"][0]["meta"]["from"]
	var spare: Array = _bag._items.keys().filter(func(id: String) -> bool: return id.begins_with("wood") and not id.begins_with(whole + "/"))
	_check(spare.size() == 8 and not _bag.convert("wood").is_empty(), "把第一根的碎料轉成木板", spare)
	_check(_problem() == "", "轉換後守恆", _problem())
	for i: int in 6:
		_build.undo()
		_check(_problem() == "", "第 %d 次復原後守恆" % (i + 1), _problem())


func _undo_while_cutting() -> void:
	_give("soil", 2)
	await _place("raw_soil", Vector3(-4, 0, 0))
	var second: int = await _place("raw_soil", Vector3(4, 0, 0))
	_build.select_group(second)
	_check(_build.start_cut(), "開始切削")
	_build.undo()
	await _ticks(2)
	_check(not _build.cutter.active() and not _build.cutter.visible, "切削中復原會收起切削", _build.cutter.active())
	_check(_problem() == "", "切削中復原後狀態正常", _problem())


func _move_while_cutting() -> void:
	_give("soil", 1)
	_build.select_group(await _place("raw_soil", Vector3.ZERO))
	_build.start_cut()
	_build.move_selected()
	_check(not _build.cutter.active(), "切削中搬移會收起切削")
	_build.cancel()
	_check(_problem() == "" and _build.count() == 1, "取消搬移後回復", _problem())


func _turn_while_cutting() -> void:
	_give("wood", 1)
	_build.select_group(await _place("raw_wood", Vector3.ZERO))
	_build.start_cut()
	_build.rotate_step()
	var pose: Transform3D = (_piece(_build.selected_group)["node"] as Node3D).transform.translated_local(Vector3.UP * 0.01)
	_check(not _build.cutter.active() or _build.cutter.transform.is_equal_approx(pose), "旋轉後切削預覽跟著轉", [_build.cutter.transform, pose])


func _fall_past_neighbour() -> void:
	_give("soil", 5)
	var low: int = await _place("raw_soil", Vector3(0.5, 0, 0.5))
	var tower: Array[int] = []
	for i: int in 4:
		tower.append(await _place("raw_soil", Vector3(1.5, i * 0.5, 0.5)))
	_build.select_group(tower[0])
	_build.glue_with(tower[1])
	_build.glue_with(tower[2])
	_build.select_group(tower[0])
	var top: Dictionary = _piece(tower[3])
	_build.remove_selected()
	_check(_build._falls.size() == 1, "抽掉支撐後下沉", _build._falls.size())
	for i: int in 400:
		await _ticks(1)
		if float((top["box"] as AABB).position.y) < 0.3:
			break
	_build.import_state(JSON.parse_string(JSON.stringify(_build.export_state())))
	await _ticks(120)
	_check(float((_piece(tower[3])["box"] as AABB).position.y) < 0.05, "下沉途中讀檔仍會落地", (_piece(tower[3])["box"] as AABB).position.y)
	_check(absf((_piece(low)["box"] as AABB).position.y + BuildSystem.SINK) < 0.01, "旁邊的方塊沒有跟著下沉", (_piece(low)["box"] as AABB).position.y)


func _place_on_falling() -> void:
	_give("soil", 5)
	var base: Array[int] = []
	for i: int in 4:
		base.append(await _place("raw_soil", Vector3(0.5, i * 0.5, 0.5)))
	_build.select_group(base[0])
	_build.glue_with(base[1])
	_build.glue_with(base[2])
	_build.select_group(base[0])
	_build.remove_selected()
	await _ticks(40)
	_build.begin("raw_soil")
	var top: AABB = _piece(base[3])["box"]
	_aim(Vector3(0.5, top.end.y, 0.5))
	_build.confirm()
	_build.cancel()
	await _ticks(300)
	_check(_floating() == "", "放在下沉物上的方塊不會浮空", _floating())
	_check(_problem() == "", "放在下沉物上守恆", _problem())


func _floating() -> String:
	var done: Dictionary = {}
	for entry: Dictionary in _build._entries:
		if done.has(entry["group"]):
			continue
		var groups: Array[int] = _build._cluster(entry["group"])
		for group: int in groups:
			done[group] = true
		var members: Array[Dictionary] = _build._members(groups)
		if groups.any(_build._is_falling) or _build._supported(members) or members.any(func(row: Dictionary) -> bool: return _perched.has(_key(row))):
			continue
		return "%s %s" % [members.map(func(row: Dictionary) -> String: return row["id"]), entry["position"]]
	return ""


func _key(entry: Dictionary) -> Array:
	return [entry["id"], entry["position"]]


func _note_perched() -> void:
	for entry: Dictionary in _build._group(int(_build._entries[-1]["group"])):
		_perched[_key(entry)] = true


func _undo_over_hole() -> void:
	var table: StaticBody3D = _slab(Vector3(10.5, 0.75, 0.5), Vector3(4, 1.5, 4))
	await _ticks(2)
	_give("soil", 1)
	_build.select_group(await _place("raw_soil", Vector3(10.5, 1.5, 0.5)))
	_build.remove_selected()
	table.queue_free()
	await _ticks(3)
	_build.ground_changed(Vector3(10.5, 1.5, 0.5), 2.7)
	_build.undo()
	await _ticks(300)
	_check(_problem() == "" and _floating() == "", "地面挖掉後復原不會浮空", _floating())


func _undo_under_fill() -> void:
	_give("soil", 1)
	_build.select_group(await _place("raw_soil", Vector3(10.5, 0, 0.5)))
	_build.remove_selected()
	var fill: StaticBody3D = _slab(Vector3(10.5, 0.5, 0.5), Vector3(4, 1.0, 4))
	await _ticks(3)
	_build.ground_changed(Vector3(10.5, 1.0, 0.5), 2.7)
	_build.undo()
	await _ticks(5)
	var hit: Dictionary = _build._ray(Vector3(10.5, 5, 0.5), Vector3(10.5, -1, 0.5), BuildSystem.WORLD_LAYER)
	_check(_build.count() == 0 or (hit["collider"] as Node).has_meta("piece"), "坑填平後復原不會埋在土裡", _build.count())
	fill.queue_free()
	await _ticks(2)


func _turn_off_edge() -> void:
	_give("soil", 1)
	_give("jade", 2)
	await _place("raw_soil", Vector3(2.5, 0, 2.5))
	var first: int = await _place("raw_jade", Vector3(2.25, 0.42, 2.25))
	var second: int = await _place("raw_jade", Vector3(2.25, 0.42, 2.75))
	_build.select_group(first)
	_check(_build.glue_with(second), "兩塊玉石黏在一起")
	_build.rotate_step()
	await _ticks(200)
	_check(_floating() == "" and float(_piece(first)["position"].y) < 0.1, "旋轉後離開支撐會落下", _piece(first)["position"])


func _land_on_waiting() -> void:
	_give("soil", 6)
	var column: Array[int] = []
	for i: int in 6:
		column.append(await _place("raw_soil", Vector3(0.5, i * 0.5, 0.5)))
	_build.select_group(column[4])
	_build.remove_selected()
	_build.select_group(column[0])
	_build.glue_with(column[1])
	_build.glue_with(column[2])
	_build.select_group(column[0])
	_build.remove_selected()
	_player.global_position = Vector3(0.5, 0, 0.5)
	var landings: Array[int] = []
	var note := func(group: int) -> void: landings.append(group)
	_build.landed.connect(note)
	await _ticks(120)
	_player.global_position = PLAYER_HOME
	await _ticks(300)
	_build.landed.disconnect(note)
	_check(landings.size() == 2, "兩段各落地一次，提示不重複", landings)
	_check(_floating() == "" and _build._falls.is_empty(), "落在等待中的方塊上，之後不會浮空", _floating())
	_check(_problem() == "", "兩段下沉後狀態正常", _problem())


func _take_middle() -> void:
	_give("soil", 4)
	var column: Array[int] = []
	for i: int in 4:
		column.append(await _place("raw_soil", Vector3(0.5, i * 0.5, 0.5)))
	for i: int in [0, 2]:
		_build.select_group(column[i])
		_build.remove_selected()
	await _ticks(300)
	_check(_floating() == "" and _build._falls.is_empty(), "下沉途中抽走中間，上面的也會落地", _floating())
	_check(_problem() == "", "抽走中間後狀態正常", _problem())


func _split_shed() -> void:
	var step: StaticBody3D = _slab(Vector3(12.9, 0.2, 12.9), Vector3(1, 0.4, 1))
	await _ticks(2)
	for kind: String in ["wood", "soil", "flower"]:
		_give(kind, 8)
	_player.global_position = Vector3(-15, 0, -15)
	var shed: int = await _place("pergola", Vector3(11, 0, 11))
	_build.select_group(shed)
	_build.split_selected()
	await _ticks(200)
	_check(_floating() == "", "拆開後沒有接觸的長椅會落地", _floating())
	_check(_problem() == "", "拆開後狀態正常", _problem())
	step.queue_free()
	await _ticks(2)


func _placed_body() -> void:
	_give("stone", 1)
	_build.begin("raw_stone")
	_aim(Vector3(8, 0, 8))
	_check(_build.confirm(), "放下石塊")
	var stray: Dictionary = _build._ray(Vector3(0.1, 3, 0.1), Vector3(0.1, 0.05, 0.1), BuildSystem.PIECE_LAYER)
	var there: Dictionary = _build._ray(_build._entries[0]["position"] + Vector3.UP * 3.0, _build._entries[0]["position"], BuildSystem.PIECE_LAYER)
	_check(stray.is_empty() and not there.is_empty(), "剛放下的構件，碰撞體立刻在正確位置", [stray, there])


func _crowded_support() -> void:
	_give("soil", 40)
	_give("jade", 1)
	var middle: int = await _place("raw_soil", Vector3(0.5, 0, 0.5))
	var around: Array[int] = []
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			for y: int in 2:
				if x != 0 or z != 0:
					around.append(await _place("raw_soil", Vector3(0.5 + x, y * 0.5, 0.5 + z)))
	_build.select_group(around[0])
	for i: int in 3:
		for group: int in around:
			if group != around[0] and not _build._group(group).is_empty() and _build._touching(_build._boxes(_build._group(around[0]))).has(group):
				_build.glue_with(group)
	_check(_build._group(around[0]).size() == 16, "外圈黏成一組", _build._group(around[0]).size())
	_build.select_group(around[0])
	_build.remove_selected()
	_check(_build._falls.is_empty() and _build._supported(_build._members([middle])), "拆掉外圈，地上的方塊不會誤判懸空", _build._falls)


func _fuzz() -> void:
	var seeds: Array[int] = SEEDS.duplicate()
	for word: String in OS.get_cmdline_user_args():
		if word.is_valid_int():
			seeds.append(int(word))
	for user: int in seeds:
		await _fresh()
		_random.seed = user
		for kind: String in SOURCES:
			_give(kind, 14)
		var bad: String = ""
		for step: int in STEPS:
			await _act()
			bad = _problem()
			if bad == "" and _build.current != "moving":
				bad = _floating()
				if bad != "":
					bad = "浮空 " + bad
			if bad != "":
				bad = "種子 %d 第 %d 步 %s 最近 %s" % [user, step, bad, _log.slice(-14)]
				break
		_check(bad == "", "亂數操作 %d 守恆" % user, bad)
		if bad != "":
			continue
		_build.set_active(false)
		_player.global_position = Vector3(30, 0, 30)
		await _ticks(500)
		_check(_floating() == "", "亂數操作 %d 沒有浮空" % user, [_floating(), _log.slice(-20)])
		print("SEED ", user, " pieces ", _build.count(), " history ", _build._history.size(), " ops ", _tally())


func _tally() -> Dictionary:
	var made: Dictionary = {}
	for row: String in _log:
		var name: String = row.get_slice(" ", 0)
		made[name] = int(made.get(name, 0)) + 1
	return made


func _any_group() -> int:
	return 0 if _build._entries.is_empty() else int(_build._entries[_random.randi() % _build._entries.size()]["group"])


func _spot() -> Vector3:
	if _random.randf() < 0.5 and not _build._entries.is_empty():
		var box: AABB = _build._entries[_random.randi() % _build._entries.size()]["box"]
		return Vector3(box.get_center().x, box.end.y, box.get_center().z) + Vector3(_random.randi_range(-1, 1), 0, _random.randi_range(-1, 1))
	return Vector3(_random.randf_range(-6, 6), 0, _random.randf_range(-6, 6))


func _act() -> void:
	var what: int = _random.randi() % 26
	match what:
		0, 1, 2, 3, 4:
			var ids: Array = BuildCatalog.RAW_ORDER + BuildCatalog.RAW_ORDER + BuildCatalog.ORDER + BuildCatalog.TEMPLATE_ORDER + _build.plans.ids()
			var id: String = ids[_random.randi() % ids.size()]
			_build.begin(id)
			_build.turn = _random.randi() % 4
			_aim(_spot())
			var done: bool = _build.confirm()
			if done:
				_note_perched()
			if _random.randf() < 0.3:
				_build.confirm()
			_log.append("place %s %s" % [id, done])
			if _random.randf() < 0.7:
				_build.cancel()
		5, 6, 7:
			if _build.current == "":
				_build.select_group(_any_group())
			_log.append("select %d" % _build.selected_group)
		8:
			if _build.current == "" and not _build._entries.is_empty():
				var entry: Dictionary = _build._entries[_random.randi() % _build._entries.size()]
				_build._tap_piece(entry["node"])
				_build._tap_piece(entry["node"])
				_log.append("tap %d" % entry["group"])
		9, 10:
			_build.start_glue()
			if _build.selected_group != 0:
				var near: Array[int] = _build._touching(_build._boxes(_build._group(_build.selected_group)))
				_build.glue_with(near[_random.randi() % near.size()])
			_log.append("glue %d" % _build.selected_group)
		11:
			_build.split_selected()
			_log.append("split")
		12, 13:
			_build.move_selected()
			_log.append("move %s" % _build.current)
			if _random.randf() < 0.7:
				_aim(_spot())
				var down: bool = _build.confirm()
				if down:
					_note_perched()
				_log.append("drop %s" % down)
		14:
			_build.remove_selected()
			if _random.randf() < 0.3:
				_build.remove_selected()
			_log.append("remove")
		15, 16:
			_build.undo()
			if _random.randf() < 0.4:
				_build.undo()
			_log.append("undo %d" % _build._history.size())
		17, 18, 19:
			var solo: Array = _build._entries.filter(func(row: Dictionary) -> bool: return BuildCatalog.is_raw(row["id"]) and _build._group(row["group"]).size() == 1)
			if not solo.is_empty() and _build.current == "":
				_build.select_group(solo[_random.randi() % solo.size()]["group"])
			if _build.start_cut():
				for i: int in _random.randi() % 5:
					_build.cutter.turn()
				for i: int in _random.randi() % 3:
					_build.cutter.lean()
				_build.cutter.step(_random.randi_range(-3, 3))
				_log.append("cut %s" % (_build.confirm_cut() if _random.randf() < 0.8 else "open"))
		20:
			var id: String = _build.save_plan()
			if _random.randf() < 0.2 and not _build.plans.ids().is_empty():
				_build.erase_plan(_build.plans.ids()[0])
			_log.append("plan %s" % id)
		21:
			var source: String = SOURCES[_random.randi() % SOURCES.size()]
			_log.append("convert %s %s" % [source, not _bag.convert(source).is_empty()])
		22:
			_build.rotate_step()
			_log.append("rotate")
		23:
			_build.set_active(false)
			_build.set_active(true)
			_log.append("reopen")
			if _random.randf() < 0.2:
				_give(SOURCES[_random.randi() % SOURCES.size()])
		24:
			if _random.randf() < 0.15:
				var bag: Dictionary = JSON.parse_string(JSON.stringify(_bag.export_state()))
				_build.import_state(JSON.parse_string(JSON.stringify(_build.export_state())))
				_bag.import_state(bag)
				_log.append("reload")
			else:
				_player.global_position = _spot()
				_log.append("walk")
		25:
			await _ticks(_random.randi_range(1, 50))
			_log.append("wait")
	if _random.randf() < 0.5:
		await _ticks(1)
