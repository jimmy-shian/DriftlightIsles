extends Persona

const HOUSES: Array[String] = ["hut", "stone_house"]

var _spot: Vector3


func _initialize() -> void:
	title = "TEST_PERSONA_BUILDER"
	_run()


func _run() -> void:
	wipe("user://persona/builder.json")
	await open("user://persona/builder.json")
	game.sky.time_choice = "day"
	_spot = flat_spot(scene.world.point("spawn"))
	check("主島找得到平地", _spot.is_finite())
	for kind: String in ["wood", "stone", "flower", "soil", "sand"]:
		for i: int in 100:
			game.inventory.add(kind, {"origin": "home"})
	for id: String in HOUSES:
		for turn: int in 4:
			await _house(id, turn)
	await _raw_room()
	await _repeat()
	await _plans()
	await _reload()
	finish()


func _tools(open_now: bool) -> void:
	if build.active != open_now:
		await key(KEY_B)


func _choose(tab: Button, id: String) -> bool:
	if not await press(tab):
		return false
	for i: int in 9:
		if (hud._chips[id] as Button).is_visible_in_tree():
			return await press(hud._chips[id])
		if not await press(hud._page_next):
			return false
	return false


func _house(id: String, turn: int) -> void:
	var label: String = "%s 朝向%d " % [BuildCatalog.label(id), turn]
	await put(_spot + Vector3(0, 0.4, 6.5), 0.0)
	await _tools(true)
	check(label + "從整屋頁選取", await _choose(hud._tab_homes, id) and build.current == id, build.current)
	await key(KEY_R, turn)
	await steps(25)
	if not check(label + "落點有效", build.valid, build.placement_hint()):
		await _tools(false)
		return
	var center: Vector3 = build._anchor
	var before: Dictionary = shares()
	await press(hud._place, 3)
	await steps(4)
	var size: int = BuildCatalog.parts(id).size()
	check(label + "連點三下只蓋一棟", build.count() == size, build.count())
	await _tools(false)
	await steps(4)
	var facing := Basis(Vector3.UP, turn * PI * 0.5)
	var door: Vector3 = center + facing * Vector3(-1.0, 0.2, 2.0)
	var outside: Vector3 = center + facing * Vector3(-1.0, 0.2, 4.6)
	var inside: Vector3 = center + facing * Vector3(-1.0, 0.2, 0.2)
	await put(outside + Vector3.UP * 0.7, 0.0)
	check(label + "從門口走進去", await walk(door) and await walk(inside), player.global_position - center)
	var local: Vector3 = facing.inverse() * (player.global_position - center)
	check(label + "站在屋內地板", player.is_on_floor() and absf(local.x) < 1.8 and absf(local.z) < 1.8 and local.y > 0.05 and local.y < 0.5, [local, player.state])
	await _look_around(label)
	await _weather_inside(label)
	await _move_inside(label, center, facing)
	check(label + "從門口走出來", await walk(inside) and await walk(door) and await walk(outside, 0.6), facing.inverse() * (player.global_position - center))
	check(label + "未被判定卡住", not player.is_stuck)
	await put(_spot + Vector3(0, 0.4, 6.5), 0.0)
	await _tools(true)
	await key(KEY_Z, 1)
	check(label + "復原後拆光並退回材料", build.count() == 0 and _bulk(shares()) == _bulk(before), [build.count(), shares(), before])
	check(label + "材料沒有重複", doubled_ids().is_empty(), doubled_ids())
	await _tools(false)


func _bulk(rows: Dictionary) -> float:
	var worth: Dictionary = {"plank": 0.25, "brick": 0.25, "thatch": 0.5}
	var total: float = 0.0
	for kind: String in rows:
		total += int(rows[kind]) * float(worth.get(kind, 1.0))
	return total


func _look_around(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tight: Array = []
	for i: int in 8:
		scene.follow.yaw = i * TAU / 8.0
		await steps(40)
		var gap: float = scene.follow.get_node("Camera3D").global_position.distance_to(player.global_position + Vector3.UP * scene.follow.target_height)
		if not player.visual.visible or gap < 1.2:
			tight.append([i, snappedf(gap, 0.01)])
	check(label + "屋內轉一圈都看得到旅人", tight.is_empty(), tight)


func _weather_inside(label: String) -> void:
	game.settings.put("weather", "rain")
	await steps(90)
	check(label + "雨天在屋內不淋雨", game.sky.weather == "rain" and _dry(player.global_position + Vector3.UP), "雨滴落在屋內")
	game.settings.put("weather", "clear")
	await steps(5)


func _dry(at: Vector3) -> bool:
	if not game.sky._rain.emitting:
		return true
	return game.sky.shelters(at)


func _move_inside(label: String, center: Vector3, facing: Basis) -> void:
	await key(KEY_SPACE)
	var top: float = -INF
	for i: int in 90:
		await physics_frame
		top = maxf(top, player.global_position.y - center.y)
	check(label + "屋內跳躍不穿屋頂", top > 0.5 and top < 2.6 and player.is_on_floor(), [top, player.state])
	key_down(KEY_SPACE, true)
	await steps(70)
	key_down(KEY_SPACE, false)
	await steps(30)
	var local: Vector3 = facing.inverse() * (player.global_position - center)
	check(label + "屋內起飛不穿牆", absf(local.x) < 2.1 and absf(local.z) < 2.1 and local.y < 5.0, local)
	key_down(KEY_C, true)
	for i: int in 240:
		await physics_frame
		if player.state == Player.State.GROUND and player.is_on_floor():
			break
	key_down(KEY_C, false)
	await steps(10)
	check(label + "屋內能降落", player.state == Player.State.GROUND and player.is_on_floor(), player.state)


func _aim(at: Vector3) -> void:
	build._fixed = true
	build._fixed_point = at
	build._update_ghost()


func _raw_room() -> void:
	await put(_spot + Vector3(0.5, 0.4, 7.5), 0.0)
	await _tools(true)
	var before: Dictionary = shares()
	check("原料頁選取石塊", await _choose(hud._tab_raw, "raw_stone") and build.current == "raw_stone", build.current)
	var base := Vector3(floorf(_spot.x) + 0.5, _spot.y, floorf(_spot.z) + 0.5)
	var missed: Array = []
	var made: int = 0
	var high: float = (build._soles["raw_stone"] as AABB).size.y
	var rows: int = ceili(2.4 / high)
	for row: int in rows:
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				if absi(x) < 2 and absi(z) < 2 or (x == 0 and z == 2):
					continue
				var spot: Vector3 = base + Vector3(x, row * high + 0.1, z)
				_aim(spot)
				if not build.valid:
					missed.append([row, x, z, build.placement_hint()])
					continue
				await press(hud._place, 1)
				made += 1
	check("原料逐塊砌牆", missed.is_empty() and build.count() == made, [missed, build.count(), made])
	build.cancel()
	check("原木當屋頂", await _choose(hud._tab_raw, "raw_wood"))
	var top: float = -INF
	for entry: Dictionary in build._entries:
		top = maxf(top, (entry["box"] as AABB).end.y)
	var span: float = (build._soles["raw_wood"] as AABB).size.z
	var roofed: int = 0
	for layer: Array in [[-1.5, 0.1], [1.5, 0.1], [-0.5, 0.6]]:
		for step: int in 10:
			_aim(Vector3(base.x + float(layer[0]), top + float(layer[1]), base.z - 2.25 + step * span))
			if build.valid and build._anchor.y > top - 0.3:
				await press(hud._place)
				roofed += 1
	check("兩層原木蓋滿屋頂", roofed == 30, roofed)
	build.cancel()
	await _tools(false)
	check("砌牆後材料守恆", shares() == before, [shares(), before])
	var falls: int = build._falls.size()
	check("原料小屋沒有懸空下沉", falls == 0, falls)
	await put(base + Vector3(0, 0.6, 5.0), 0.0)
	check("走進原料小屋", await walk(base + Vector3(0, 0, 2.0), 0.3) and await walk(base, 0.4), player.global_position - base)
	check("原料小屋內站穩", player.is_on_floor() and Vector2(player.global_position.x - base.x, player.global_position.z - base.z).length() < 1.0)
	await _look_around("原料小屋 ")
	await _weather_inside("原料小屋 ")
	check("走出原料小屋", await walk(base + Vector3(0, 0, 5.0), 0.6), player.global_position - base)


func _repeat() -> void:
	await _tools(true)
	var pieces: int = build.count()
	var before: Dictionary = shares()
	build.select_group(int(build._entries[-1]["group"]))
	await steps(3)
	await press(hud._remove, 4)
	check("移除鍵連點只拆一件", build.count() == pieces - 1, [build.count(), pieces])
	check("連點移除後材料守恆", shares() == before)
	await key(KEY_Z)
	check("復原補回一件", build.count() == pieces and shares() == before, [build.count(), pieces])
	build.select_group(int(build._entries[-1]["group"]))
	await steps(3)
	await key(KEY_G, 4)
	check("搬移鍵連按只拿起一次", build.current == "moving" and build.count() == pieces - 1, [build.current, build.count()])
	game.save()
	game.save()
	check("搬移途中重複存檔不遺失", world_state()["build"].size() == pieces, world_state()["build"].size())
	await key(KEY_X, 2)
	check("取消搬移回到原位", build.count() == pieces and shares() == before, [build.count(), pieces])
	await key(KEY_B, 7)
	check("建造鍵連按單數次會關閉", not build.active and shares() == before)
	await _tools(true)
	check("選零件", await _choose(hud._tab_parts, "bench"))
	build.cancel()
	await _tools(false)
	for source: String in ["soil", "sand"]:
		var had: int = game.inventory.count(source)
		var bricks: int = game.inventory.count("brick")
		await key(KEY_I)
		await press(hud._bag_panel.tabs["soil"])
		await press(hud._bag_panel.convert_buttons[source], 3)
		await key(KEY_I)
		var used: int = had - game.inventory.count(source)
		check("轉換%s連點，扣料與產出一致" % ItemCatalog.label(source), used == 3 and game.inventory.count("brick") - bricks == used * 2, [used, game.inventory.count("brick") - bricks])


func _plans() -> void:
	await _tools(true)
	build.select_group(int(build._entries[0]["group"]))
	await steps(3)
	var had: int = build.plans.ids().size()
	await press(hud._keep_plan, 3)
	check("存藍圖連點只存一張", build.plans.ids().size() == had + 1, build.plans.ids())
	var group: int = build.selected_group
	await steps(20)
	await press(hud._keep_plan)
	check("同一組重存不產生相同藍圖", build.plans.ids().size() == had + 1, build.plans.ids())
	build.select_group(group)
	await _tools(false)


func _reload() -> void:
	check("存檔成功", game.save())
	var first: Dictionary = world_state()
	check("連續存檔內容相同", game.save() and world_state() == first)
	for i: int in 2:
		await reopen()
		var next: Dictionary = world_state()
		var moved: Array = []
		for name: String in first:
			if next.get(name) != first[name]:
				moved.append(name)
		check("第 %d 次重開內容相同" % (i + 1), moved.is_empty() and next.size() == first.size(), moved)
		check("第 %d 次重開沒有重複材料" % (i + 1), doubled_ids().is_empty())
	var state: Array = build.export_state()
	build.import_state(state)
	build.import_state(state)
	check("重複讀入建物不倍增", build.export_state() == state)
