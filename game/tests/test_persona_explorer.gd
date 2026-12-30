extends Persona

const TIMES: Array[String] = ["dawn", "day", "dusk", "night"]
const WEATHERS: Array[String] = ["clear", "cloudy", "rain", "petals"]

var _isle: ShapeIsle


func _initialize() -> void:
	title = "TEST_PERSONA_EXPLORER"
	_run()


func _run() -> void:
	wipe("user://persona/explorer.json")
	await open("user://persona/explorer.json")
	game.snapshot_seconds = 0.0
	_isle = game.shape
	await _settings_weather()
	await _travel()
	await _shelter()
	await _marks()
	await _fishing()
	await _shape_dig()
	await _shape_panel()
	await _shape_sail()
	await _reload()
	finish()


func _settings_weather() -> void:
	await key(KEY_O)
	hud._settings_panel.show_page(1)
	await steps(2)
	var wrong: Array = []
	for time: String in TIMES:
		game.settings.put("time", time)
		for weather: String in WEATHERS:
			for again: int in 3:
				game.settings.put("weather", weather)
			await steps(2)
			var sky: DayWeather = game.sky
			if sky.weather != weather or sky.phase() != time or sky._rain.emitting != (weather == "rain") or sky._petals.emitting != (weather == "petals"):
				wrong.append([time, weather, sky.weather, sky.phase()])
			if not is_finite(sky.environment.fog_density) or not is_finite(sky.sun.light_energy):
				wrong.append([time, weather, "光霧數值失效"])
	check("四時段四天氣的切換結果正確", wrong.is_empty(), wrong)
	await key(KEY_O)
	game.settings.put("time", "day")
	game.settings.put("weather", "rain")
	await steps(300)
	var once: Array = [game.sky.environment.fog_density, game.sky.sun.light_energy, game.sky._gloom]
	game.settings.put("weather", "rain")
	game.sky.import_state(game.sky.export_state())
	game.sky.import_state(game.sky.export_state())
	await steps(120)
	check("重設相同天氣不累加效果", absf(once[0] - game.sky.environment.fog_density) < 0.0002 and absf(once[1] - game.sky.sun.light_energy) < 0.02 and once[2] == game.sky._gloom, [once, game.sky.environment.fog_density, game.sky.sun.light_energy, game.sky._gloom])


func _open_map() -> void:
	await press(hud._help_toggle)
	hud._menu.map_requested.emit()
	await steps(3)


func _travel() -> void:
	var missing: Array = []
	for place: Dictionary in game.discovery.places:
		var id: String = place["id"]
		await put((place["landing"] as Vector3) + Vector3.UP * 0.6)
		await steps(40)
		if id != "home" and not game.discovery.known(id):
			missing.append(id)
	check("抵達後登記每座島", missing.is_empty(), missing)
	var found: int = game.discovery.export_state().size()
	var wrong: Array = []
	for lap: int in 3:
		for place: Dictionary in game.discovery.places:
			var id: String = place["id"]
			await _open_map()
			if not hud._map.visible:
				wrong.append([id, "地圖沒開"])
				continue
			if not await press(hud._map.travel_buttons[id], 2):
				wrong.append([id, "按鈕不能用"])
				await key(KEY_M)
				continue
			await steps(25)
			var landing: Vector3 = place["landing"]
			var off: float = Vector2(player.global_position.x - landing.x, player.global_position.z - landing.z).length()
			if off > 9.0 or not player.is_on_floor() or hud.overlay_open():
				wrong.append([id, off, player.state, hud.overlay_open()])
			if game.sky.weather != "rain" or not game.sky._rain.emitting or game.sky._rain.global_position.distance_to(player.global_position) > 14.0:
				wrong.append([id, "換島後天氣沒有跟上"])
			var zone: String = {"wetland": "water", "windland": "sky", "coldland": "cold", "caveland": "forest"}.get(id, "")
			game._update_surroundings()
			if zone != "" and game.world.isles.nearest(player.global_position) != id:
				wrong.append([id, "島嶼判定錯誤"])
	check("切換島嶼三輪，連點兩下都到位且天氣延續", wrong.is_empty(), wrong)
	check("重複抵達不重複登記", game.discovery.export_state().size() == found)
	var ids: Array = []
	var doubled: Array = []
	for category: String in DiscoveryLog.CATEGORIES:
		for id: String in game.discovery.of_category(category):
			if ids.has(id):
				doubled.append(id)
			ids.append(id)
	check("圖鑑沒有重複項目", doubled.is_empty(), doubled)


func _dry(at: Vector3) -> bool:
	return not game.sky._rain.emitting or game.sky.shelters(at)


func _shelter() -> void:
	game.settings.put("weather", "rain")
	var isles: OuterIsles = game.world.isles
	var path: Array = isles.row("caveland")["tunnel"]
	var middle: Vector3 = isles.center("caveland") + (OuterIsles.vector(path[0]) + OuterIsles.vector(path[1])) * 0.5
	await put(isles.center("caveland") + OuterIsles.vector(path[0]) + Vector3.UP * 0.5)
	check("走進洞窟中央", await walk(middle, 1.0, 1200), player.global_position - middle)
	await steps(60)
	check("洞窟內不下雨", _dry(player.global_position + Vector3.UP))
	await put(game.world.core_room.spot("entry") + Vector3.UP * 0.6)
	var arrived: bool = true
	for spot: Vector3 in game.world.core_room.way():
		arrived = await walk(spot, 1.0, 900) and arrived
	arrived = await walk(game.world.core_room.spot("core") + Vector3(4.0, 0.0, 3.0), 1.0, 900) and arrived
	check("沿石階走進核心控制室", arrived, player.global_position)
	await steps(60)
	check("控制室內不下雨", _dry(player.global_position + Vector3.UP))
	await put(game.world.point("spawn") + Vector3.UP * 0.4)
	await steps(60)
	check("回到戶外仍在下雨", game.sky._rain.emitting and not _covered(player.global_position + Vector3.UP))


func _covered(at: Vector3) -> bool:
	return game.sky.shelters(at)


func _marks() -> void:
	await _open_map()
	var map: MapPanel = hud._map
	var marks: MapMarks = game.travel_points.marks
	var had: int = marks._rows.size()
	map._swap_side()
	await steps(2)
	await press(map.add_button, 3)
	check("標記按鈕連點只新增一個", marks._rows.size() == had + 1, marks._rows.size() - had)
	check("連點沒有誤刪或開啟改名", map.selected != "" and marks.has(map.selected), map.selected)
	await key(KEY_M)
	await steps(2)
	if hud.overlay_open():
		hud._close_overlays()
	await steps(2)


func _fishing() -> void:
	for amount: int in 3:
		game.fishing.species = FishingSystem.SPECIES[0]
		game.fishing._enter(FishingSystem.Phase.CAUGHT)
		await steps(2)
		await press(hud._keep, 3)
	check("收魚鍵連點每尾只收一次", int(game.fishing.bag.get("fish_0", 0)) == 3, game.fishing.bag)
	var pond: int = game.fishing.home_count("fish_0")
	game.fishing._enter(FishingSystem.Phase.CAUGHT)
	await steps(2)
	await press(hud._house, 3)
	check("放養鍵連點只送一尾", game.fishing.home_count("fish_0") == pond + 1 and int(game.fishing.bag.get("fish_0", 0)) == 3, [game.fishing.home_count("fish_0"), game.fishing.bag])


func _stand(local: Vector3, yaw: float = 0.0) -> void:
	var land: LabIsland = _isle.root_land()
	land.finish_now()
	local.y = land.volume.top_at(local) + 0.15
	game._place_player(land.to_scene(local), yaw, false)
	await steps(30)


func _mass() -> int:
	var total: int = _isle.land_world.earth_total()
	for kind: String in ShapeIsle.EARTH.values():
		total += game.inventory.count(kind) * ShapeIsle.LUMP
	return total


func _shape_dig() -> void:
	await _stand(Vector3(6, 0, 6))
	var mass: int = _mass()
	var made: int = game.dig._digs
	for i: int in 4:
		await key(KEY_G, 4)
		await steps(70)
		player.visual.global_rotation.y += 1.4
	check("挖地鍵連按每輪只挖一次", game.dig._digs - made <= 4 and game.dig._digs > made, game.dig._digs - made)
	check("連挖後土量守恆", _mass() == mass, [_mass(), mass])
	for i: int in 3:
		await key(KEY_H, 4)
		await steps(70)
	check("連填後土量守恆", _mass() == mass, [_mass(), mass])
	await steps(120)
	check("挖填後旅人沒有陷進地裡", player.is_on_floor() and not player.is_stuck, [player.state, player.global_position])


func _open_helm() -> ShapePanel:
	var land: LabIsland = _isle.root_land()
	await _stand(Vector3(land.core_at.x + 2.6, 0, land.core_at.z))
	check("核心旁出現駕駛鍵", hud.context_kind == "helm", hud.context_kind)
	await tap(hud.touch.get_context_center())
	return hud._shape


func _shape_panel() -> void:
	var panel: ShapePanel = await _open_helm()
	if not check("點駕駛鍵開啟面板", panel.visible):
		return
	var before: PackedByteArray = _isle.root_land().volume.data.duplicate()
	await press(panel.actions["snapshot"], 3)
	check("快照連點只留一份", _isle.land_world.history.snapshots.size() == 1 and panel.note.text == "已建立快照", panel.note.text)
	_isle.land_world.dig(_isle.root_land().to_scene(Vector3(-2, _isle.root_land().volume.top_at(Vector3(-2, 0, -8)), -8)), 2.0)
	var dug: PackedByteArray = _isle.root_land().volume.data.duplicate()
	check("快照後地形已改變", dug != before)
	var count: int = _isle.land_world.history.undo_list.size()
	await press(panel.actions["preview"], 3)
	check("連點預覽不改地形", _isle.root_land().volume.data == dug and _isle.land_world.history.undo_list.size() == count)
	await press(panel.actions["restore"], 3)
	check("連點還原只執行一次", _isle.root_land().volume.data == before and _isle.land_world.history.undo_list.size() == count + 1, [_isle.land_world.history.undo_list.size() - count, panel.note.text])
	await press(panel.actions["undo"], 3)
	check("連點取消還原只退一步", _isle.root_land().volume.data == dug, panel.note.text)
	check("面板操作後旅人仍站著", player.is_on_floor() or player.state == Player.State.GROUND, player.state)
	hud._close_overlays()
	await steps(3)


func _shape_sail() -> void:
	var panel: ShapePanel = await _open_helm()
	if not panel.visible:
		return
	await press(panel.actions["sail_wetland"], 3)
	check("出航鍵連點只有一個目的地", _isle.bound_for == "wetland" and _isle.land_world.helm.is_sailing(), _isle.bound_for)
	hud._close_overlays()
	await steps(600)
	var local: Vector3 = _isle.root_land().to_island(player.global_position)
	check("航行途中存檔", game.save() and game.save())
	var place: PackedFloat64Array = _isle.root_land().place.duplicate()
	await reopen()
	_isle = game.shape
	check("重開後延續航程", _isle.bound_for == "wetland" and _isle.land_world.helm.is_sailing() and LabSpace.distance(_isle.root_land().place, place) < 8.0, [_isle.bound_for, LabSpace.distance(_isle.root_land().place, place)])
	check("重開後旅人仍在島上", _isle.root_land().to_island(player.global_position).distance_to(local) < 0.6, _isle.root_land().to_island(player.global_position) - local)
	for i: int in 60 * 70:
		await physics_frame
		if _isle.berth != "":
			break
	check("抵達濕地島旁", _isle.berth == "wetland", [_isle.berth, _isle.bound_for])
	await steps(240)
	var there: PackedFloat64Array = _isle.root_land().place.duplicate()
	_isle.sail("wetland")
	await steps(60)
	check("再次前往目前泊位時島不移動", _isle.berth == "wetland" and LabSpace.distance(_isle.root_land().place, there) < 0.1, [_isle.berth, LabSpace.distance(_isle.root_land().place, there)])
	check("換泊位後天氣與雨跟著旅人", game.sky.weather == "rain" and game.sky._rain.global_position.distance_to(player.global_position) < 14.0, game.sky.weather)


func _reload() -> void:
	await steps(60)
	check("存檔", game.save())
	var land: LabIsland = _isle.root_land()
	var shape: PackedByteArray = land.volume.data.duplicate()
	var water: int = _isle.land_world.water_total()
	var bag: Dictionary = shares()
	var state: Dictionary = JSON.parse_string(JSON.stringify(_isle.export_state()))
	_isle.import_state(state)
	_isle.import_state(state)
	await steps(5)
	land = _isle.root_land()
	check("同一份島嶼存檔重複讀入結果相同", land.volume.data == shape and _isle.land_world.islands.size() == (state["islands"] as Array).size() and absi(_isle.land_world.water_total() - water) == 0, [_isle.land_world.water_total(), water])
	await reopen()
	_isle = game.shape
	check("重開後背包與地形一致", shares() == bag and _isle.root_land().volume.data == shape)
	check("重開後狀態正常", sound() == "", sound())
