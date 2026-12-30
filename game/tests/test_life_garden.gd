extends SceneTree

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _garden: Garden
var _power: ElementPower


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	await _steps(45)
	_garden = Garden.new()
	_garden.player = _player
	_garden.inventory = _game.inventory
	_garden.build = _game.build
	_scene.add_child(_garden)
	_power = ElementPower.new()
	_power.player = _player
	_power.build = _game.build
	_scene.add_child(_power)
	await _planting()
	await _freezing()
	if DisplayServer.get_name() == "headless":
		print("SKIP 燒草：headless 不保存 MultiMesh 位置，須以視窗模式執行")
	else:
		await _burning()
	await _cost()
	_scene.queue_free()
	await _steps(4)
	print("TEST_LIFE_GARDEN ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _json(data: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(data))


func _open_ground(center: Vector3) -> Vector3:
	for ring: int in range(2, 16):
		for i: int in 12:
			var angle: float = i * TAU / 12.0
			var at := center + Vector3(cos(angle), 0.0, sin(angle)) * ring * 1.5
			if _garden.plant_reason("meadow", at) == "" and _garden.plant_reason("meadow", at + Vector3.RIGHT) == "":
				return _garden._look_over("meadow", at)["at"]
	return Vector3.INF


func _planting() -> void:
	var bag: Inventory = _game.inventory
	while bag.count("flower") > 0:
		bag.take("flower")
	var spawn: Vector3 = _scene.world.point("spawn")
	_check("沒有花草不能種", _garden.plant_reason("fern", spawn) == "需要一份花草" and not _garden.plant("fern", spawn))
	for i: int in 3:
		bag.add("flower")
	var ahead: Vector3 = _garden.spot_ahead(_player)
	var flat := Vector2(ahead.x - _player.global_position.x, ahead.z - _player.global_position.z)
	_check("前方落點約 1.8 公尺", ahead.is_finite() and absf(flat.length() - 1.8) < 0.05, flat.length())
	var at: Vector3 = _open_ground(spawn)
	_check("找到可種的地面", at.is_finite(), at)
	_check("懸空、壞座標與未知植物拒絕", not _garden.plant("fern", at + Vector3.UP * 30.0) and not _garden.plant("fern", Vector3.INF) and not _garden.plant("rose", at) and bag.count("flower") == 3)
	_check("種下扣一份", _garden.plant("fern", at) and bag.count("flower") == 2 and _garden.count() == 1, bag.count("flower"))
	_check("太近不能種也不扣", not _garden.plant("fern", at + Vector3.RIGHT * 0.3) and bag.count("flower") == 2, _garden.plant_reason("fern", at))
	var pool: Vector3 = _pool(1.0)
	_check("水中拒絕", not _garden.plant("reed", pool) and bag.count("flower") == 2, _garden.plant_reason("reed", pool))
	_garden.advance(600.0)
	var young: float = _garden.rows()[0]["age"]
	var small: float = _garden._plants[0].pose().basis.y.length()
	_check("累積成長", is_equal_approx(young, 600.0), young)
	_game.build.import_state([{"id": "floor_wood", "x": at.x, "y": at.y, "z": at.z, "turn": 0, "group": 1}])
	await _steps(70)
	_check("蓋上建物後隱藏", _garden.rows()[0]["blocked"] and _garden._plants[0].fold == 1.0 and not _garden._views["fern"].visible)
	_garden.advance(600.0)
	_check("被壓到時暫停成長", is_equal_approx(_garden.rows()[0]["age"], young))
	var beside: Vector3 = at + Vector3(1.3, 0.0, 0.0)
	_check("建物旁拒絕且不扣", not _garden.plant("meadow", beside) and bag.count("flower") == 2, _garden.plant_reason("meadow", beside))
	var shut: Dictionary = _garden.export_state()
	_garden.import_state(_json(shut))
	_check("被壓住的狀態存得回來", _garden.rows()[0]["blocked"] and _garden.count() == 1)
	_game.build.import_state([])
	await _steps(70)
	_check("移走後恢復", not _garden.rows()[0]["blocked"] and _garden._plants[0].fold == 0.0 and _garden._views["fern"].visible)
	_garden.advance(1.0e7)
	_check("長大後停止", is_equal_approx(_garden.rows()[0]["age"], 3000.0) and _garden._plants[0].pose().basis.y.length() > small * 1.5, [small, _garden._plants[0].pose().basis.y.length()])
	_garden._plants[0].at.y += 0.5
	_garden._plants[0].home += 0.5
	await _steps(20)
	_check("地面變低會貼地", absf(_garden._plants[0].at.y - at.y) < 0.05, _garden._plants[0].at.y - at.y)
	var state: Dictionary = _garden.export_state()
	state["later"] = "keep"
	(state["plants"] as Array).append({"kind": "moonvine", "x": 1.0, "note": "future"})
	(state["plants"] as Array).append(7)
	(state["plants"] as Array).append({"kind": "fern", "x": "bad"})
	(state["plants"][0] as Dictionary)["charm"] = 3
	var text: Variant = _json(state)
	_garden.import_state(text)
	var again: Variant = _json(_garden.export_state())
	_check("存讀檔一致並保留未知內容", again["plants"].size() == 4 and again["later"] == "keep" and again["plants"][0]["charm"] == 3.0 and again["plants"][1]["note"] == "future" and _garden.count() == 1 and is_equal_approx(_garden.rows()[0]["age"], 3000.0), again)
	_garden.import_state({"next": -INF, "plants": [{"kind": "fern", "x": 0, "y": 0, "z": NAN, "age": -5}, {"kind": "fern", "x": 0, "y": 0, "z": 0, "age": -5, "id": "x"}]})
	_check("壞資料不影響", _garden.count() == 1 and _garden.rows()[0]["age"] == 0.0)
	for bad: Variant in [null, 5, "x", [], {"plants": 3}]:
		_garden.import_state(bad)
	_check("空資料可讀", _garden.count() == 0)
	_garden.import_state(text)
	var had: int = bag.count("flower")
	_check("離太遠不能取回", not _garden.pick_near(at + Vector3.RIGHT * 5.0) and bag.count("flower") == had)
	_check("取回歸還一份", _garden.pick_near(at + Vector3.RIGHT * 0.5) and bag.count("flower") == had + 1 and _garden.count() == 0 and not _garden.pick_near(at))
	var crowd: Array = []
	for i: int in 205:
		crowd.append({"id": i + 1, "kind": Garden.PLANTS.keys()[i % 5], "x": at.x + 40.0 + i, "y": at.y, "z": at.z, "age": 10.0})
	_garden.import_state({"plants": crowd})
	_check("數量上限 200，多的保留", _garden.count() == 200 and not _garden.plant("fern", at) and _garden.export_state()["plants"].size() == 205, _garden.plant_reason("fern", at))
	await _steps(5)


func _pool(deep: float) -> Vector3:
	var pond: PondWater = _scene.world.pond
	for x: int in range(-28, 36, 2):
		for z: int in range(-46, 2, 2):
			var at := Vector3(x, pond.surface_y(), z)
			if pond.over_water(at) and pond.depth_at(at) > deep:
				return at
	return Vector3.INF


func _freezing() -> void:
	var pond: PondWater = _scene.world.pond
	var at: Vector3 = _pool(1.3)
	_check("找到夠深的水面", at.is_finite(), at)
	_check("水外拒絕", not _power.freeze(_scene.world.point("spawn")) and not _power.freeze(Vector3(NAN, 0, 0)), _power.freeze_reason(_scene.world.point("spawn")))
	_game._place_player(at + Vector3.DOWN * 0.8, 0.0, false)
	await _steps(5)
	_check("人在水中拒絕", not _power.freeze(at) and _power.freeze_reason(at).begins_with("先離開"), _power.freeze_reason(at))
	_game._place_player(_scene.world.point("spawn") + Vector3.UP * 0.1, 0.0, false)
	await _steps(5)
	_game.build.import_state([{"id": "floor_wood", "x": at.x + 1.5, "y": at.y, "z": at.z, "turn": 0, "group": 1}])
	await _steps(3)
	_check("建物旁不結冰", not _power.freeze(at), _power.freeze_reason(at))
	_game.build.import_state([])
	await _steps(3)
	var bag: int = _game.inventory.size()
	_check("主島池塘結冰", _power.freeze(at) and _power.ice_count() == 1, _power.freeze_reason(at))
	_check("同一處不重複、不產生材料", not _power.freeze(at) and _game.inventory.size() == bag)
	_check("冰不影響水深", pond.depth_at(at) > 1.3, pond.depth_at(at))
	await _steps(3)
	_game._place_player(at + Vector3.UP * 0.4, 0.0, false)
	var low: float = INF
	for i: int in 60:
		await physics_frame
		low = minf(low, _player.global_position.y)
	_check("冰上可站立", low > pond.surface_y() and not _player.in_water() and _player.is_on_floor(), low - pond.surface_y())
	var saved: Variant = _json(_power.export_state())
	_power.import_state(saved)
	await _steps(30)
	_check("讀檔後冰還在腳下", _power.ice_count() == 1 and _player.global_position.y > pond.surface_y() and absf(float(saved["ice"][0]["left"]) - 88.9) < 0.6, saved)
	_power.advance(80.0)
	await _steps(120)
	_check("融化前逐漸縮小", _power.ice_count() == 1 and _power._ice[0].shape.radius < 1.4, _power._ice[0].shape.radius if _power.ice_count() == 1 else "none")
	_power.advance(12.0)
	await _steps(90)
	_check("融化後冰消失，人回到水中", _power.ice_count() == 0 and _power.find_children("*", "StaticBody3D", true, false).is_empty() and _player.in_water(), _player.state)
	_game._place_player(_scene.world.point("spawn") + Vector3.UP * 0.1, 0.0, false)
	await _steps(5)
	var made: int = 0
	var refusal: String = ""
	for x: int in range(-28, 36, 2):
		for z: int in range(-46, 2, 2):
			var spot := Vector3(x, pond.surface_y(), z)
			if _power.freeze(spot):
				made += 1
			elif made == 6 and pond.over_water(spot) and refusal == "":
				refusal = _power.freeze_reason(spot + Vector3(0.0, 0.0, 0.0))
	_check("最多 6 片", made == 6 and _power.ice_count() == 6 and refusal != "", [made, refusal])
	_power.advance(3600.0)
	await _steps(5)
	_check("離線後全部融化", _power.ice_count() == 0)


func _poses(flora: Flora) -> Dictionary:
	var found: Dictionary = {}
	for patch: Flora.Patch in flora.patches:
		for i: int in patch.crowd.instance_count:
			found[[patch.crowd, i]] = patch.crowd.get_instance_transform(i)
	return found


func _changed(flora: Flora, before: Dictionary, at: Vector3) -> Array:
	var inside: int = 0
	var outside: int = 0
	for key: Array in before:
		var old: Transform3D = before[key]
		if (key[0] as MultiMesh).get_instance_transform(key[1]) != old:
			if Vector2(old.origin.x - at.x, old.origin.z - at.z).length() <= 2.0:
				inside += 1
			else:
				outside += 1
	return [inside, outside]


func _burning() -> void:
	var flora: Flora = _scene.scenery.flora
	var row: Array = flora.spots("meadow")[0]
	var at := Vector3(row[0], row[1], row[2])
	_check("植物未就緒時說明原因", not _power.burn(at), _power.burn_reason(at))
	_power.bind_flora(flora)
	var before: Dictionary = _poses(flora)
	_check("可讀到植株位置", _power.burn_reason(at) == "", _power.burn_reason(at))
	_check("空地沒有可燃物", not _power.burn(at + Vector3.UP * 40.0), _power.burn_reason(at + Vector3.UP * 40.0))
	_game.build.import_state([{"id": "floor_wood", "x": at.x, "y": at.y, "z": at.z, "turn": 0, "group": 1}])
	await _steps(3)
	_power.burn(at)
	await _steps(20)
	var near: int = 0
	for one: ElementPower.Burnt in _power._burnt:
		if Garden.covered(Garden.soles(_game.build, at, 9.0), one.pose.origin, 1.5, 4.0, 4.0):
			near += 1
	_check("建物旁的花草保留", near == 0 and (before.keys() as Array).any(func(key: Array) -> bool: return (before[key] as Transform3D).origin.distance_to(at) < 0.1 and (key[0] as MultiMesh).get_instance_transform(key[1]) == before[key]), _power.burnt_count())
	_power.import_state({})
	_game.build.import_state([])
	await _steps(3)
	_check("清空後恢復原樣", _changed(flora, before, at) == [0, 0])
	_check("燒草", _power.burn(at) and _power._fires.size() == 1, _power.burnt_count())
	await _steps(220)
	var count: int = _power.burnt_count()
	var gone: int = 0
	for one: ElementPower.Burnt in _power._burnt:
		if one.crowd.get_instance_transform(one.index).basis.y.length() < 0.01:
			gone += 1
	var moved: Array = _changed(flora, before, at)
	_check("範圍內消失、範圍外不變", count > 0 and gone == count and moved == [count, 0], [count, gone, moved])
	_check("火光會結束且不蔓延", _power._fires.is_empty() and _power.burnt_count() == count)
	_check("燒過的地方不能再燒", not _power.burn(at), _power.burn_reason(at))
	var state: Dictionary = _power.export_state()
	state["later"] = 1
	(state["burnt"] as Array).append({"kind": "moonvine", "x": 1.0, "z": 2.0, "left": 9.0})
	(state["burnt"] as Array).append("bad")
	var text: Variant = _json(state)
	var other := ElementPower.new()
	other.player = _player
	other.build = _game.build
	_scene.add_child(other)
	_power.import_state({"ice": [3, {"x": "a"}], "burnt": {"no": 1}})
	other.import_state(text)
	await _steps(10)
	_check("植物晚到時先等待", _changed(flora, before, at) == [0, 0] and other.burnt_count() == count)
	other.bind_flora(flora)
	await _steps(10)
	_check("讀檔後套用燒過的狀態", _changed(flora, before, at) == [count, 0], _changed(flora, before, at))
	var again: Variant = _json(other.export_state())
	_check("未知內容保留", again["later"] == 1.0 and again["burnt"].size() == count + 2, again["burnt"].slice(count))
	other.advance(570.0)
	await _steps(5)
	_check("十分鐘內不長回", _changed(flora, before, at) == [count, 0] and _size(other) < 0.01, _size(other))
	other.advance(90.0)
	await _steps(5)
	_check("慢慢長回", _size(other) > 0.2 and _size(other) < 0.95, _size(other))
	other.advance(86400.0)
	await _steps(5)
	_check("離線後長回原 transform", _changed(flora, before, at) == [0, 0] and other.burnt_count() == 0, [_changed(flora, before, at), other.burnt_count()])
	other.queue_free()
	_power.import_state(null)
	_check("可以再燒一次", _power.burn(at))


func _size(from: ElementPower) -> float:
	var one: ElementPower.Burnt = from._burnt[0]
	return one.crowd.get_instance_transform(one.index).basis.y.length() / one.pose.basis.y.length()


func _micros(call: Callable) -> float:
	var from: int = Time.get_ticks_usec()
	for i: int in 600:
		call.call(1.0 / 60.0)
	return float(Time.get_ticks_usec() - from) / 600.0


func _cost() -> void:
	var busy: float = _micros(_power._process)
	_power.import_state({})
	var idle: float = _micros(_power._process)
	var blocks: Array = []
	for i: int in 100:
		blocks.append({"id": "floor_wood", "x": 200.0 + (i % 10) * 2.0, "y": 80.0, "z": floorf(i / 10.0) * 2.0, "turn": 0, "group": i + 1})
	_game.build.import_state(blocks)
	await _steps(3)
	var full: float = _micros(_garden._process)
	_garden.import_state({})
	var empty: float = _micros(_garden._process)
	print("COST_US power_burning=%.2f power_idle=%.2f garden_200_plants_100_pieces=%.2f garden_empty=%.2f" % [busy, idle, full, empty])
	_check("閒置幾乎不花時間", idle < 5.0 and empty < 5.0, [idle, empty])
	_game.build.import_state([])
	await _steps(2)
