extends Persona

const HOLD: float = 0.08

var _isle: ShapeIsle
var _lands: LabWorld


func _initialize() -> void:
	title = "TEST_ISLE_LIFE"
	limit_ms = 420000
	_run()


func _run() -> void:
	wipe("user://persona/isle_life.json")
	await open("user://persona/isle_life.json")
	for i: int in 1200:
		if game.life._awake:
			break
		await physics_frame
	await _split_with_house()
	await _push_house()
	await _restore_under_house()
	await _save_after_absorb()
	await _swell_near_house()
	await _heal_under_traveler()
	await _thin_roof()
	await _rim_crumbles()
	await _plant_then_fill()
	await _build_while_sailing()
	await _bump_clears_course()
	await _friend_sails()
	await _friend_ground()
	await _friend_platform()
	await _friend_returns()
	await _crane_places()
	await _herd_covered()
	await _plot_covered()
	finish()


func _fresh() -> LabIsland:
	build.import_state([])
	game.life.garden.import_state({})
	for id: String in game.life.roster.ids():
		game.life.companions.order(id, "stored")
	_isle = game.shape
	_lands = _isle.land_world
	for id: String in _lands.islands.keys():
		_lands.island(id).finish_jobs()
		_lands.island(id).free()
	_lands.islands.clear()
	_lands.impact.wounds.clear()
	_lands.history.undo_list.clear()
	_isle._found()
	_lands.finish_meshes()
	await steps(4)
	return _isle.root_land()


func _top(land: LabIsland, x: float, z: float) -> Vector3:
	return land.to_scene(Vector3(x, land.volume.top_at(Vector3(x, 0.0, z)), z))


func _block(at: Vector3) -> Dictionary:
	build._add_entry("raw_stone", at, 0, 1)
	build.changed.emit()
	return build._entries[-1]


func _cut_off() -> LabIsland:
	var land: LabIsland = _isle.root_land()
	var count: int = _lands.islands.size()
	_lands.sever(land, land.to_scene(Vector3(14.0, 0.0, 0.0)), Vector3.FORWARD)
	check("切成兩島", _lands.islands.size() == count + 1, _lands.islands.keys())
	return _lands.island(_lands.islands.keys()[-1])


func _split_with_house() -> void:
	var land: LabIsland = await _fresh()
	var block: Dictionary = _block(_top(land, 18.0, 0.0))
	var child: LabIsland = _cut_off()
	var spot: Vector3 = child.to_island(block["position"])
	await steps(180)
	check("切下的島載著建物時不漂走", child.to_island(block["position"]).distance_to(spot) < HOLD, [child.to_island(block["position"]), spot])


func _push_house() -> void:
	var land: LabIsland = await _fresh()
	var child: LabIsland = _cut_off()
	await steps(400)
	var block: Dictionary = _block(_top(child, child.middle.x, child.middle.z))
	var spot: Vector3 = child.to_island(block["position"])
	_isle.steer(0.0, 0.0, 0.0)
	_lands.helm.sail_to(LabSpace.far(land.place[0] + 90.0, land.place[1], land.place[2]))
	await steps(700)
	check("撞上載著建物的島，建物留在原位", child.to_island(block["position"]).distance_to(spot) < HOLD, [child.to_island(block["position"]), spot])
	check("撞擊不挖掉建物下的地面", child.volume.density(spot + Vector3.DOWN * 0.6) >= LabVolume.SOLID)


func _restore_under_house() -> void:
	await _fresh()
	var child: LabIsland = _cut_off()
	await steps(400)
	child.place = LabSpace.moved(child.place, Vector3(70.0, 0.0, 0.0))
	await steps(2)
	_block(_top(child, child.middle.x, child.middle.z))
	var plan: Dictionary = _isle.preview()
	check("還原會併回子島", (plan["absorb"] as Array).has(child.id), plan["absorb"])
	check("子島上有建物時不還原", _isle.restore(plan) == ShapeIsle.STANDING and _lands.islands.has(child.id), _lands.islands.keys())
	build.import_state([])
	check("移開建物後可還原", _isle.restore(_isle.preview()) == "" and _lands.islands.size() == 1, _lands.islands.keys())
	var land: LabIsland = _isle.root_land()
	_block(_top(land, 18.0, 0.0))
	check("有建物時不取消還原", _isle.take_back() == ShapeIsle.STANDING)


func _save_after_absorb() -> void:
	await _fresh()
	var child: LabIsland = _cut_off()
	await steps(300)
	await put(_top(child, child.middle.x, child.middle.z) + Vector3.UP * 0.2)
	check("旅人站在子島", _lands.riders[0]["island"] == child.id)
	check("併回子島", _isle.restore(_isle.preview()) == "")
	var state: Variant = _isle.export_state()
	check("併回後立刻存檔不中斷", state is Dictionary and state.get("islands", []).size() == 1 and state["riders"][0]["island"] in ["", ShapeIsle.ROOT])


func _swell_near_house() -> void:
	await _fresh()
	var child: LabIsland = _cut_off()
	await steps(400)
	var spots: Array[Vector3] = []
	build.import_state([])
	for turn: int in 24:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 24.0)
		var out: float = 0.0
		while not is_nan(child.volume.top_at(child.middle + way * (out + 1.0))):
			out += 0.5
		if out < 1.0:
			continue
		var at: Vector3 = child.middle + way * (out - 0.5)
		at.y = child.volume.top_at(at)
		spots.append(at + Vector3.UP * 0.55)
		build._add_entry("raw_stone", child.to_scene(at), 0, turn + 1)
	build.changed.emit()
	_lands.growth.first_size[child.id] = 1000000
	for i: int in 300:
		_lands.growth._accrete(child)
	var buried: int = spots.filter(func(at: Vector3) -> bool: return child.volume.density(at) >= LabVolume.SOLID).size()
	check("自行長大不埋掉建物", spots.size() > 6 and buried == 0, [buried, spots.size()])


func _heal_under_traveler() -> void:
	var land: LabIsland = await _fresh()
	var at := Vector3(4.0, 0.0, 14.0)
	at.y = land.volume.top_at(at)
	_lands.impact._hurt(land, land.to_scene(at + Vector3.DOWN * 0.4), 1.4)
	check("撞出凹洞", _lands.impact.wounds.size() == 1)
	_lands.finish_meshes()
	await steps(3)
	at.y = land.volume.top_at(at)
	await put(land.to_scene(at + Vector3.UP * 0.1))
	for i: int in 260:
		if _lands.impact.wounds.is_empty():
			break
		_lands.impact.wounds[0]["age"] = 100.0
		await steps(1)
	var local: Vector3 = land.to_island(player.global_position)
	check("凹洞癒合不把旅人埋住", land.volume.density(local + Vector3.UP * 0.5) < LabVolume.SOLID, [local, land.volume.top_at(local)])
	await put(land.to_scene(Vector3(-14.0, land.volume.top_at(Vector3(-14.0, 0.0, 12.0)) + 0.2, 12.0)))
	for i: int in 90:
		if _lands.impact.wounds.is_empty():
			break
		await steps(1)
	check("旅人離開後凹洞仍會癒合", _lands.impact.wounds.is_empty())


func _thin_roof() -> void:
	var land: LabIsland = await _fresh()
	var fell: Array[int] = [0]
	_lands.settle.slumped.connect(func(_id: String, columns: int) -> void: fell[0] += columns)
	var block: Dictionary = _block(_top(land, 8.0, 10.0))
	var from: float = land.to_island(block["position"]).y
	for deep: float in [2.1, 2.3, 2.5, 2.7]:
		if fell[0] == 0 and _isle.refusal((block["position"] as Vector3) + Vector3.DOWN * deep) == "":
			_isle.dig((block["position"] as Vector3) + Vector3.DOWN * deep)
	check("挖空下方使地面塌落", fell[0] > 0 and land.volume.top_at(land.to_island(block["position"])) < from - 1.0, fell)
	await steps(420)
	var base: Vector3 = land.to_island(block["position"])
	check("地面塌落後建物跟著降下", base.y < from - 1.0 and build._falls.is_empty(), [base, from])


func _rim_crumbles() -> void:
	var land: LabIsland = await _fresh()
	var rim: float = 0.0
	while not is_nan(land.volume.top_at(Vector3(rim + 0.5, 0.0, 0.0))):
		rim += 0.5
	var block: Dictionary = _block(_top(land, rim - 0.5, 0.0))
	var count: int = _lands.islands.size()
	for deep: int in 10:
		for side: int in range(-6, 7):
			var at: Vector3 = land.to_scene(Vector3(rim - 3.6, 2.5 - deep, side))
			if _isle.refusal(at) == "" and land.volume.density(land.to_island(block["position"]) + Vector3.DOWN * 0.6) >= LabVolume.SOLID:
				_isle.dig(at)
	var local: Vector3 = land.to_island(block["position"])
	check("挖斷島緣使小塊碎掉", _lands.islands.size() == count and is_nan(land.volume.top_at(local)), [_lands.islands.keys(), land.volume.top_at(local)])
	await steps(120)
	check("島緣碎掉後建物不懸空", land.to_island(block["position"]).y < local.y - 0.5, [land.to_island(block["position"]), local])


func _friend_platform() -> void:
	await _fresh()
	var spot: Vector3 = flat_spot(game.world.point("spawn"), 3.0)
	await put(spot + Vector3.UP * 0.2)
	var friends: Companions = game.life.companions
	var id: String = game.life.roster.add("sheep", "台上")
	check("夥伴停在地上", friends.summon(id) and friends.order(id, "stay"))
	var at: Vector3 = friends.position_of(id)
	build._add_entry("raw_stone", at, 0, 1)
	build._add_entry("raw_stone", at + Vector3.UP * 0.9, 0, 1)
	build.changed.emit()
	var body: Companions.Body = friends.body(id)
	body.animal.at.y += 1.9
	body.animal.floor_y = body.animal.at.y
	await steps(130)
	check("夥伴站在石台上", friends.position_of(id).y > at.y + 0.8, [friends.position_of(id), at])
	build.import_state([])
	build.changed.emit()
	await steps(130)
	check("拆掉石台後夥伴回到地面", absf(friends.position_of(id).y - at.y) < 0.4, [friends.position_of(id), at])


func _friend_returns() -> void:
	var land: LabIsland = await _fresh()
	await put(_top(land, 4.0, 13.0) + Vector3.UP * 0.2)
	var friends: Companions = game.life.companions
	var id: String = game.life.roster.add("sheep", "住島上")
	check("夥伴住在試驗島", friends.summon(id) and friends.settle_here(id))
	var spot: Vector3 = land.to_island(friends.position_of(id))
	await put(game.world.point("spawn") + Vector3.UP * 0.2)
	check("存檔", game.save())
	await reopen()
	for i: int in 1200:
		if game.life._awake:
			break
		await physics_frame
	await steps(30)
	land = game.shape.root_land()
	friends = game.life.companions
	check("重開後夥伴仍住在島上", game.life.roster.row(id)["place"] == "home" and friends.bodies.has(id) and land.to_island(friends.position_of(id)).distance_to(spot) < 8.0, [game.life.roster.row(id), spot])


func _plant_then_fill() -> void:
	var land: LabIsland = await _fresh()
	var stand: Vector3 = _top(land, 4.0, 13.0)
	await put(stand + Vector3.UP * 0.2)
	player.visual.global_rotation.y = 0.0
	await steps(10)
	for kind: String in ["flower", "soil", "soil", "soil"]:
		game.inventory.add(kind, {"origin": "home"})
	check("種花", game.life.plant("meadow") == "", game.life.garden.plant_reason("meadow", game.life.garden.spot_ahead(player)))
	check("在花旁填土", game.dig.fill())
	await steps(240)
	var row: Dictionary = game.life.garden.rows()[0]
	var local: Vector3 = land.to_island(row["at"])
	check("花跟著填高的地面", absf(local.y - land.volume.top_at(local)) < 0.3, [local, land.volume.top_at(local)])


func _build_while_sailing() -> void:
	var land: LabIsland = await _fresh()
	await put(_top(land, 4.0, 13.0) + Vector3.UP * 0.2)
	check("出航", _isle.sail("wetland") == "")
	await steps(180)
	check("航行中", land.drift.length() > 1.0)
	var block: Dictionary = _block(_top(land, 10.0, 6.0))
	var spot: Vector3 = land.to_island(block["position"])
	await steps(120)
	check("航行中放下建物後停駐", land.to_island(block["position"]).distance_to(spot) < 0.2, [land.to_island(block["position"]), spot])
	check("停駐後不再顯示航向", _isle.bound_for == "" and not _lands.helm.is_sailing())


func _bump_clears_course() -> void:
	await _fresh()
	_isle.sail("wetland")
	await steps(5)
	_lands.helm.cancel()
	check("航行被撞擊取消後不再顯示航向", _isle.bound_for == "", _isle.bound_for)
	_isle.sail("wetland")
	check("可以再次出航", _isle.bound_for == "wetland" and _lands.helm.is_sailing())
	_isle.anchor()


func _friend_sails() -> void:
	var land: LabIsland = await _fresh()
	await put(_top(land, 4.0, 13.0) + Vector3.UP * 0.2)
	var friends: Companions = game.life.companions
	var id: String = game.life.roster.add("sheep", "同行")
	check("夥伴上島", friends.summon(id) and friends.settle_here(id))
	var spot: Vector3 = land.to_island(friends.position_of(id))
	await put(Vector3(0.0, 90.0, 0.0))
	_isle.sail("wetland")
	await steps(300)
	var now: Vector3 = land.to_island(friends.position_of(id))
	check("島航行時夥伴留在島上", now.distance_to(spot) < 9.0 and absf(now.y - land.volume.top_at(now)) < 0.6, [spot, now])
	var home: Vector3 = land.to_island(friends.recalled(id, "home"))
	check("夥伴的家跟著島移動", home.distance_to(spot) < 0.6, [home, spot])
	_isle.anchor()


func _friend_ground() -> void:
	var land: LabIsland = await _fresh()
	await put(_top(land, 4.0, 13.0) + Vector3.UP * 0.2)
	var friends: Companions = game.life.companions
	var id: String = game.life.roster.add("deer", "留守")
	check("夥伴停留", friends.summon(id) and friends.order(id, "stay"))
	var at: Vector3 = friends.position_of(id)
	_isle.dig(at)
	await steps(240)
	var local: Vector3 = land.to_island(friends.position_of(id))
	check("挖開腳下後夥伴落到坑底", absf(local.y - land.volume.top_at(local)) < 0.6, [local, land.volume.top_at(local)])


func _crane_places() -> void:
	await _fresh()
	await put(game.world.point("spawn") + Vector3.UP * 0.2)
	var friends: Companions = game.life.companions
	var ids: Array[String] = []
	for name: String in ["甲", "乙", "丙"]:
		ids.append(game.life.roster.add("crane", name))
	friends.summon(ids[0])
	friends.summon(ids[1])
	friends.order(ids[0], "stored")
	friends.summon(ids[2])
	check("兩隻鶴都在", friends.bodies.has(ids[1]) and friends.bodies.has(ids[2]))
	check("收起再叫另一隻，隊形位置不重疊", friends.body(ids[1]).animal.index != friends.body(ids[2]).animal.index)


func _herd_covered() -> void:
	await _fresh()
	var index: int = Wildlife.HERDS.size() - 3
	var lid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 0.5, 20.0)
	shape.shape = box
	lid.add_child(shape)
	scene.add_child(lid)
	lid.global_position = (Wildlife.HERDS[index]["at"] as Vector3) + Vector3.UP * 8.0
	await steps(3)
	var wild := Wildlife.new()
	wild.setup(game.world, player, game.sky)
	scene.scenery.add_child(wild)
	for i: int in 300:
		if wild.roaming():
			break
		await physics_frame
	check("棲地蓋滿時該群沒有落腳處", wild.herd_size(index) == 0, wild.herd_size(index))
	var wrong: Array = range(Wildlife.HERDS.size()).filter(func(i: int) -> bool: return wild.herd_size(i) > 0 and (i >= wild._heads.size() or wild._heads[i] not in wild._members[i]))
	check("其他族群的領頭不錯位", wrong.is_empty(), wrong)
	lid.free()
	await steps(3)
	check("地面空出後牠們會回來", wild.settle(index, 2, false) and wild._heads[index] in wild._members[index])
	wild.queue_free()
	await steps(2)


func _plot_covered() -> void:
	await _fresh()
	var id: String = "restore.home.pond"
	var event: Dictionary = game.stories.registry.events[id]
	var effect: Dictionary = (event["effects"] as Array).filter(func(one: Dictionary) -> bool: return one["kind"] == "plants")[0]
	var ids: Array = (event["effects"] as Array).map(func(one: Dictionary) -> String: return one["effect_id"])
	game.stories.events._ledger[id] = {"status": "done", "version": int(event["version"]), "effects": ids, "pack": event["pack"], "pack_version": event["pack_version"]}
	var middle: Vector3 = OuterIsles.vector(effect["at"])
	var rows: Array = []
	var span: int = ceili(float(effect["reach"]) * 0.5) + 1
	for x: int in range(-span, span + 1):
		for z: int in range(-span, span + 1):
			var hit: Dictionary = ground(middle + Vector3(x * 2.0, 8.0, z * 2.0))
			if not hit.is_empty():
				rows.append({"id": "floor_wood", "x": middle.x + x * 2.0, "y": (hit["position"] as Vector3).y + 0.3, "z": middle.z + z * 2.0, "turn": 0, "group": 1})
	build.import_state(rows)
	check("存檔", game.save())
	await reopen()
	for i: int in 1200:
		if game.stories._restored:
			break
		await physics_frame
	await steps(30)
	var restoration: Restoration = game.stories.restoration
	check("蓋滿時花草沒有位置", not restoration.shown(id, effect["effect_id"]))
	build.import_state([])
	build.changed.emit()
	await steps(60)
	check("拆掉後復甦花草回來", restoration.shown(id, effect["effect_id"]))
