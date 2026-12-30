extends SceneTree

const LIMIT_MS: int = 90000

var _failed: int = 0
var _passed: int = 0
var _world: LabWorld


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMIT_MS:
		print("RESULT timeout")
		quit(1)
	return false


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _open() -> LabIsland:
	if _world != null:
		_world.free()
	_world = LabWorld.new()
	root.add_child(_world)
	_world.running = false
	_world.growth.pace = 0.0
	return _world.found("home", LabVolume.island(7, 20.0, 10.0), LabSpace.far(0, 0, 0))


func _seconds(count: float) -> void:
	for i: int in roundi(count * 60.0):
		_world.step(1.0 / 60.0)


func _top(land: LabIsland, x: float, z: float) -> Vector3:
	return Vector3(x, land.volume.top_at(Vector3(x, 0, z)), z)


func _run() -> void:
	await physics_frame
	_collapse()
	_sink()
	_overlap()
	_limits()
	await _pools()
	_world.free()
	await physics_frame
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _collapse() -> void:
	var land: LabIsland = _open()
	var before: int = _world.earth_total()
	var spot: Vector3 = _top(land, 0, 0)
	var seen: Array[int] = [0]
	_world.settle.slumped.connect(func(_id: String, columns: int) -> void: seen[0] += columns)
	_world.dig(land.to_scene(spot + Vector3.DOWN * 5.0), 1.6)
	_check(seen[0] == 0 and absf(land.volume.top_at(spot) - spot.y) < 0.1, "深處挖洞時厚頂不塌")
	_world.dig(land.to_scene(spot + Vector3.DOWN * 3.2), 2.4)
	print("SLUMP columns ", seen[0], " top ", spot.y, " -> ", land.volume.top_at(spot))
	_check(seen[0] > 0 and land.volume.top_at(spot) < spot.y - 1.5, "薄頂失去支撐後塌進洞裡")
	_check(seen[0] <= LabSettle.MOST, "一次塌落有範圍上限")
	_check(_world.earth_total() == before, "崩塌前後土量不變")
	_check(_world.islands.size() == 1, "局部崩塌不會分島")
	while _world.history.undo() == "":
		pass
	_check(absf(land.volume.top_at(spot) - spot.y) < 0.01 and _world.earth_total() == before, "復原後地面和土量都回來")


func _hut(land: LabIsland, x: float, z: float) -> Vector3:
	var at: Vector3 = _top(land, x, z) - Vector3.UP * 0.1
	_world.put_prop(land, "hut:walls", {"kind": "wood", "group": "hut", "at": at, "size": Vector3(2, 2, 2)}, false)
	_world.put_prop(land, "hut:roof", {"kind": "wood", "group": "hut", "at": at + Vector3.UP * 2.0, "size": Vector3(2.4, 0.4, 2.4)}, false)
	return at


func _sink() -> void:
	var land: LabIsland = _open()
	var at: Vector3 = _hut(land, 4, 3)
	_world.dig(land.to_scene(at), 3.0)
	_check(_world.settle.falls.has("hut"), "挖空地面後整棟開始下降")
	var last: float = at.y
	var fastest: float = 0.0
	for i: int in 60 * 6:
		_world.step(1.0 / 60.0)
		var now: float = land.props["hut:walls"]["at"].y
		fastest = maxf(fastest, (last - now) * 60.0)
		last = now
	var gap: Vector3 = land.props["hut:roof"]["at"] - land.props["hut:walls"]["at"]
	_check(fastest < 0.85 and last < at.y - 1.0, "緩慢下降")
	_check(gap.is_equal_approx(Vector3.UP * 2.0), "屋頂和牆一起下降")
	_check(land.volume.density(land.props["hut:walls"]["at"] + Vector3.DOWN * 0.6) >= LabVolume.SOLID and _world.settle.falls.is_empty(), "落在新的地面後停住")
	_check(_world.history.undo() == "" and (land.props["hut:walls"]["at"] as Vector3).is_equal_approx(at), "復原地面時建物回到原位")
	for y: int in range(4, -18, -2):
		_world.dig(land.to_scene(Vector3(at.x, y, at.z)), 3.4)
	var asked: Array[String] = []
	_world.settle.stranded.connect(func(key: String) -> void: asked.append(key))
	_seconds(8.0)
	_check(asked == ["hut"] and _world.settle.adrift.has("hut") and land.props.has("hut:walls"), "底下沒有地面時停在半空，等玩家處理")
	_check(_world.settle.reclaim("hut") == 2 and _world.where_is("hut:walls") == "bag" and _world.where_is("hut:roof") == "bag", "收回後整棟進背包")
	land = _open()
	at = _top(land, 0, 0)
	_world.put_prop(land, "stone", {"kind": "flight_stone", "group": "float", "at": at, "size": Vector3.ONE}, false)
	_world.dig(land.to_scene(at), 3.0)
	_check(_world.settle.falls.is_empty(), "飛行石撐住的建物不下降")


func _overlap() -> void:
	var land: LabIsland = _open()
	var tow: LabIsland = _world.found("tow", LabVolume.island(11, 7.0, 5.0), LabSpace.far(60, 0, 0))
	_check(_world.history.take("起點", "home"), "建立快照")
	for x: int in range(6, 24, 2):
		for z: int in range(-22, 23, 2):
			for y: int in range(-14, 8, 2):
				var local := Vector3(x, y, z)
				if land.volume.density(local) > 0.0:
					land.volume.carve(local, 2.0)
	land.touch_all()
	land.measure()
	tow.place = LabSpace.far(14, 0, 0)
	tow.settle_transform(_world.space)
	_check(not _world.impact._contact(tow, land).is_finite(), "鄰島停在挖空的位置，尚未重疊")
	var was: PackedFloat64Array = land.place.duplicate()
	var plan: Dictionary = _world.history.preview("起點")
	_check((plan["blocked_by"] as Array).has("tow") and (plan["aside"] as Vector3).length() > 0.0, "只還原地貌的預覽指出會撞到的鄰島")
	var done: Dictionary = _world.history.restore("起點", false, true, plan)
	_check(done["refuse"] == "" and not _world.impact._contact(tow, land).is_finite(), "還原地貌後兩島不重疊")
	_check(LabSpace.distance(tow.place, LabSpace.far(14, 0, 0)) < 0.001, "鄰島沒有被移動")
	_check(_world.history.undo() == "", "取消只還原地貌")
	land = _world.island("home")
	_check(not _world.impact._contact(tow, land).is_finite(), "取消後兩島仍不重疊")
	land.place = LabSpace.far(0, 0, -90)
	land.settle_transform(_world.space)
	tow.place = LabSpace.far(60, 0, 0)
	tow.settle_transform(_world.space)
	_check(_world.history.restore("起點", true)["refuse"] == "", "完整還原回原位")
	tow.place = LabSpace.far(-6, 0, -90)
	tow.settle_transform(_world.space)
	_check(_world.history.undo() == "", "舊位置被占住時仍可取消")
	land = _world.island("home")
	_check(_world.history.aside.length() > 0.0 and not _world.impact._contact(tow, land).is_finite(), "取消後停在舊位置旁的空位")
	_check(LabSpace.distance(tow.place, LabSpace.far(-6, 0, -90)) < 0.001 and was.size() == 3, "占住舊位置的島沒有被移動")


func _limits() -> void:
	var land: LabIsland = _open()
	var spot: Vector3 = _top(land, 0, 0)
	_world.sever(land, land.to_scene(Vector3(4, 0, 0)), Vector3.FORWARD)
	_check(_world.islands.size() == 2, "一刀切成兩座島")
	var raw: int = 0
	for change: Dictionary in _world.history.undo_list.back()["changes"]:
		raw += int(change["whole"]["raw"]) * 4
	print("HISTORY raw ", raw, " packed ", _world.history.bytes())
	_check(_world.history.bytes() * 4 < raw, "復原紀錄壓縮到四分之一以下")
	_check(_world.history.undo() == "" and _world.islands.size() == 1, "壓縮後的分島仍可復原")
	_check(_world.history.redo() == "" and _world.islands.size() == 2, "壓縮後的分島仍可重做")
	_check(_world.history.undo() == "", "再次復原")
	_world.history.byte_limit = 6000
	for i: int in 20:
		_world.dig(land.to_scene(_top(land, -8 + (i % 5) * 3, -6 + floori(i / 5.0) * 3)), 1.6)
	_check(_world.history.undo_list.size() >= 1 and _world.history.undo_list.size() < 20 and _world.history.bytes() <= 6000, "超過容量時淘汰最舊的紀錄")
	_check(_world.history.undo() == "" and spot.is_finite(), "最近一步仍可復原")
	_world.history.byte_limit = 1
	_world.dig(land.to_scene(_top(land, 0, 6)), 1.6)
	_check(_world.history.undo_list.size() == 1, "單筆超過上限時保留最近一步")


func _pools() -> void:
	_world.free()
	_world = LabWorld.new()
	root.add_child(_world)
	_world.growth.pace = 0.0
	var land: LabIsland = _world.found("home", LabVolume.island(7, 22.0, 11.0, 3.0, Vector4(0, 0, 9, 5)), LabSpace.far(300, 20, -40))
	_world.helm.take("home")
	var bowl: float = land.volume.top_at(Vector3.ZERO)
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			land.water.pour(land.volume.to_cell(Vector3(x, bowl + 1.0, z)), 3000)
	for i: int in 200:
		land.water.step()
	land.water._drawn_at = -1
	land.water.redraw()
	_world.finish_meshes()
	land.pool.refresh()
	var level: float = land.water.level_at(Vector3.ZERO)
	var inside: Vector3 = land.to_scene(Vector3(0, level - 0.6, 0))
	_check(WaterBody.find(self, inside) == land.pool, "共用水體查詢找得到島上的湖")
	_check(absf(land.pool.level_at(inside) - land.to_scene(Vector3(0, level, 0)).y) < 0.001 and land.pool.depth_at(inside) > 1.0, "水面高度與水深一致")
	_check(WaterBody.find(self, land.to_scene(Vector3(0, level + 8.0, 0))) == null and WaterBody.find(self, land.to_scene(Vector3(18, level, 0))) == null, "湖外不算水中")
	_check(land.pool.school != null and land.pool.covers(land.pool.school.global_position), "魚群在湖裡")
	var player: Player = _walker(inside + Vector3.DOWN * 0.8)
	_world.ride(player)
	for i: int in 60:
		await physics_frame
	_check(player.in_water() and player.water == land.pool, "旅人可以在湖裡游泳")
	var before: Vector3 = land.to_island(player.global_position)
	_world.helm.throttle = 1.0
	for i: int in 240:
		await physics_frame
	_check(LabSpace.distance(land.place, LabSpace.far(300, 20, -40)) > 5.0 and player.in_water() and land.to_island(player.global_position).distance_to(before) < 1.0, "島移動時旅人留在湖裡")
	_check(land.pool.covers(land.pool.school.global_position), "魚群跟著湖移動")
	var fishing := FishingSystem.new()
	fishing.player = player
	root.add_child(fishing)
	_check(not fishing._water_around(player.global_position, 3.2).is_empty(), "釣魚找得到島上的水面")
	for y: int in range(ceili(bowl) + 1, -16, -2):
		_world.dig(land.to_scene(Vector3(0, y, 0)), 2.0)
	for i: int in 1500:
		land.water.step()
	land.water._drawn_at = -1
	land.water.redraw()
	land.pool.refresh()
	_check(land.pool.school == null, "湖水流光後魚群離開")
	fishing.free()
	player.free()


func _walker(at: Vector3) -> Player:
	var made := Player.new()
	var hull := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	hull.shape = shape
	hull.position.y = 0.85
	made.add_child(hull)
	var body := Node3D.new()
	made.add_child(body)
	made.visual = body
	made.world_radius = 1.0e9
	made.soft_floor = -1.0e9
	made.position = at
	root.add_child(made)
	return made
