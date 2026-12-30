extends SceneTree

const SAVE: String = "user://test_life_companions.json"
const DAY: float = 86400.0

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _life: LifeSystem
var _now: float = 1800000000.0


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	await _open()
	await _naming()
	await _orders()
	await _riding()
	await _fish()
	await _forms()
	await _reload()
	await _breeding()
	await _clock()
	await _cost()
	await _close()
	_wipe()
	print("TEST_LIFE_COMPANIONS ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _wipe() -> void:
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with(SAVE.get_file()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = true
	_scene.save_path = SAVE
	_scene.ready.connect(func() -> void: _scene.gameplay.life.now_call = func() -> float: return _now, CONNECT_ONE_SHOT)
	root.add_child(_scene)
	await process_frame
	_game = _scene.gameplay
	_player = _scene.player
	_life = _game.life
	await _steps(30)


func _close() -> void:
	_game.save()
	_scene.queue_free()
	await _steps(4)


func _stand(at: Vector3) -> void:
	_game._place_player(at + Vector3.UP * 0.15, 0.0, false)
	await _steps(20)


func _animal(kind: String) -> Wildlife.Animal:
	for animal: Wildlife.Animal in _scene.scenery.wildlife.animals:
		if animal.kind == kind and animal.mood != Wildlife.Mood.FLY:
			return animal
	return null


func _once(id: String) -> bool:
	var seen: int = 0
	for row: Dictionary in _life.export_state()["roster"]["rows"]:
		if row["id"] == id:
			seen += 1
	var shown: int = 0
	for guest: Wildlife.Animal in _scene.scenery.wildlife.guests:
		if _life.companions.bodies.has(id) and _life.companions.body(id).animal == guest:
			shown += 1
	return seen == 1 and shown <= 1 and _life.roster.has(id)


func _naming() -> void:
	var wildlife: Wildlife = _scene.scenery.wildlife
	var sheep: Wildlife.Animal = _animal("sheep")
	var herd: int = sheep.herd
	var patch: String = _life.ecology.id_of_herd(herd)
	var before: int = _life.ecology.count_of(patch)
	var total: int = wildlife.animals.size()
	_player.velocity = Vector3.ZERO
	await _stand(sheep.at + Vector3(2.2, 0.0, 0.0))
	await _steps(12)
	_check("靠近後出現互動", _life.can_greet() and _game.hud.context_kind != "", [_life.near, _game.hud.context_kind])
	_check("空白名字不接受", _life.name_wild(sheep, "  ") == "" and _life.ecology.count_of(patch) == before)
	var id: String = _life.name_wild(sheep, "小白")
	_check("命名後離開族群", id != "" and wildlife.animals.size() == total - 1 and wildlife.herd_size(herd) == before - 1 and _life.ecology.count_of(patch) == before - 1, [id, _life.ecology.count_of(patch)])
	_check("原地只有一隻", _once(id) and _life.companions.position_of(id).distance_to(sheep.at) < 0.1)
	_check("命名後保留原住處與體型", _life.roster.row(id)["place"] == "home" and is_equal_approx(_life.roster.row(id)["size"], sheep.size))
	var promoted: Dictionary = _life.export_state()
	var moved: Array = []
	var listen := func() -> void: moved.append(true)
	_life.companions.moved.connect(listen)
	_life.import_state(JSON.parse_string(JSON.stringify(promoted)))
	_life.companions.moved.disconnect(listen)
	_check("重新載入原地夥伴不觸發移動存檔", moved.is_empty() and _life.companions.bodies.has(id) and _once(id))
	_check("同一隻不能再命名", _life.name_wild(sheep, "又一隻") == "" and _life.roster.size() == 1)
	_check("可以摸摸", _life.pet({"id": id}) != "")
	await _steps(60)
	_check("改名不換身分", _life.roster.rename(id, "雪球") and _life.roster.row(id)["name"] == "雪球" and _once(id))
	_game.hud.open_life()
	await _steps(2)
	_check("夥伴面板可開", _game.hud._current == _game.hud._life and _game.hud._life.visible)
	var page: LifePanel = _game.hud._life
	page.show_page("nature")
	await _steps(2)
	_check("生態分頁有內容", page._nature.visible and page._nature.get_child_count() == 1 and page.size.x < 1200.0, page.size)
	_life.last_news = ["鹿變多了，現在約 9 隻"]
	page.refresh()
	_check("離線變化有圖示", page._nature.get_child_count() == 2)
	_life.last_news = []
	var missing: Array = []
	for icon: String in ["pet", "greet", "follow", "stay", "home", "store", "settle", "ride", "dismount", "form", "normal", "ice", "fire", "uproot", "breed", "offline", "write", "suggest", "name", "plant"] + SpeciesBook.LAND.keys() + SpeciesBook.FISH.keys() + Garden.PLANTS.keys():
		if not SoftTheme.INDEX.REGIONS.has("life_" + icon):
			missing.append(icon)
	_check("圖示名稱都在索引", missing.is_empty(), missing)
	_game.hud.go_back()
	await _steps(2)


func _orders() -> void:
	var id: String = _life.roster.ids()[0]
	await _stand(_scene.world.point("spawn"))
	var called: String = _life.command(id, "follow")
	await _steps(600)
	_check("召回到身邊", called == "" and _life.companions.position_of(id).distance_to(_player.global_position) < 6.0 and _once(id), _life.companions.position_of(id))
	var start: Vector3 = _player.global_position
	_player.intent.move = Vector2(0.0, 0.6)
	await _steps(200)
	_player.intent.move = Vector2.ZERO
	await _steps(200)
	var gap: float = _life.companions.position_of(id).distance_to(_player.global_position)
	_check("走動時跟得上", start.distance_to(_player.global_position) > 5.0 and gap < 7.0, [start.distance_to(_player.global_position), gap])
	await _stand(_scene.world.point("isle_landing"))
	await _steps(60)
	gap = _life.companions.position_of(id).distance_to(_player.global_position)
	_check("換島後放到附近", gap < 7.0 and _once(id), gap)
	_check("停留", _life.command(id, "stay") == "" and _life.roster.row(id)["place"] == "stay")
	var held: Vector3 = _life.companions.position_of(id)
	await _stand(_scene.world.point("spawn"))
	await _steps(60)
	_check("停留時不跟來", _life.companions.position_of(id).distance_to(held) < 1.0)
	_check("收納後世界裡沒有", _life.command(id, "stored") == "" and not _life.companions.bodies.has(id) and _once(id))
	_check("回家", _life.command(id, "home") == "" and _life.companions.position_of(id).distance_to(_life.companions.recalled(id, "home")) < 6.0 and _once(id))
	_life.command(id, "follow")
	_player.intent.request_takeoff()
	_player.intent.climb = 1.0
	await _steps(150)
	_player.intent.climb = 0.0
	_check("空中不能叫走路的夥伴，也不會弄丟", _once(id))
	_life.command(id, "stored")
	_check("沒有位置時留在收納", _life.command(id, "follow") != "" and _life.roster.row(id)["place"] == "stored" and _once(id))
	_life.command(id, "home")


func _riding() -> void:
	var crane: Wildlife.Animal = _animal("crane")
	_check("找到鶴", crane != null)
	if crane == null:
		return
	var id: String = _life.name_wild(crane, "晚風")
	await _stand(_scene.world.point("spawn"))
	_check("鶴來到身邊", _life.command(id, "follow") == "", _life.companions.position_of(id))
	_check("羊不能騎", _life.companions.ride_reason(_life.roster.ids()[0]) != "")
	_check("可以騎乘", _life.companions.mount(id), _life.companions.ride_reason(id))
	await _steps(20)
	_player.intent.climb = 1.0
	await _steps(90)
	_player.intent.climb = 0.0
	_player.intent.request_toggle_wing()
	await _steps(5)
	_player.intent.thrust = true
	await _steps(120)
	_check("沿用飛行操作", _player.state == Player.State.OPEN_WING and _player.horizontal_speed() > 10.0 and _life.companions.riding == id, _player.horizontal_speed())
	_check("騎乘時仍只有一隻", _once(id) and _life.companions.position_of(id).distance_to(_player.global_position) < 2.0)
	var high: float = _player.global_position.y
	_life.companions.dismount()
	await _steps(180)
	_check("空中離乘改為懸停", _player.state == Player.State.CLOSED_HOVER and absf(_player.global_position.y - high) < 6.0, [_player.state, _player.global_position.y - high])
	_check("離乘後鶴還在附近", _life.roster.row(id)["place"] == "follow" and _once(id) and _life.companions.position_of(id).distance_to(_player.global_position) < 12.0, _life.companions.position_of(id).distance_to(_player.global_position))
	await _stand(_scene.world.point("spawn"))
	await _steps(240)
	_check("落地後鶴也落地", not _life.companions.body(id).aloft and _life.companions.position_of(id).distance_to(_player.global_position) < 8.0)
	_life.companions.mount(id)
	await _steps(30)
	await _stand(_scene.world.point("spawn"))
	await _steps(60)
	_check("落地自動離乘", _life.companions.riding == "" and _once(id))


func _fish() -> void:
	_game.fishing.bag["fish_0"] = 3
	_game.fishing.stock_home("fish_0")
	var carried: String = _life.name_fish("fish_0", "露珠", false)
	var changes: Array = []
	var listen := func() -> void: changes.append(true)
	_life.changed.connect(listen)
	var pond: String = _life.name_fish("fish_0", "小溪", true)
	_life.changed.disconnect(listen)
	_check("命名池魚只觸發一次變更存檔", changes.size() == 1, changes.size())
	_check("魚從數量轉成個體", int(_game.fishing.bag.get("fish_0", 0)) == 1 and _game.fishing.home_count("fish_0") == 0 and carried != pond and carried != "", [_game.fishing.bag, _game.fishing.home_count("fish_0")])
	_check("池裡的魚留在池裡", _life.roster.row(pond)["place"] == "home" and _life.companions.bodies.has(pond))
	_check("沒有魚不能命名", _life.name_fish("fish_3", "沒有", false) == "")
	_check("袋裡的魚可放回家園", _life.command(carried, "home") == "" and _life.companions.bodies.has(carried))
	_life.command(carried, "follow")
	await _steps(30)
	_check("離水時帶在身上", not _life.companions.bodies.has(carried) and _life.roster.row(carried)["place"] == "follow" and _once(carried))
	await _stand(_scene.world.pond.to_global(Vector3(_scene.world.pond.to_local(_life.companions.position_of(pond)).x, 0.3, _scene.world.pond.to_local(_life.companions.position_of(pond)).z)))
	await _steps(60)
	_check("下水後在身邊游", _life.companions.bodies.has(carried), _player.state)
	await _stand(_scene.world.point("spawn"))


func _forms() -> void:
	var fish: String = _life.roster.ids()[2]
	var fox: String = _life.name_wild(_animal("fox"), "暖暖")
	_check("沒解鎖時沒有形態", _life.use_power(fish) != "" and not _life.roster.wear(fish, "ice"))
	await _stand(_scene.world.isles.spot("coldland", "landing"))
	_life.command(fish, "follow")
	_game._place_player(_life._form_spot("ice") + Vector3.UP, 0.0, false)
	await _steps(90)
	_check("寒地島發現後解鎖冰", "ice" in _life.roster.row(fish)["forms"], _life.roster.row(fish))
	_check("狐不會學到冰", _life.roster.row(fox)["forms"].is_empty())
	_check("可換回平常", _life.roster.wear(fish, "") and "ice" in _life.roster.row(fish)["forms"])
	await _stand(_scene.world.isles.spot("caveland", "landing"))
	_life.command(fox, "follow")
	_game._place_player(_life._form_spot("fire"), 0.0, false)
	await _steps(120)
	_check("洞窟通道解鎖火", "fire" in _life.roster.row(fox)["forms"], [_life.roster.row(fox), _life.companions.position_of(fox), _player.global_position])
	_life.command(fox, "home")
	_game._place_player(_life._form_spot("ice"), 0.0, false)
	_life.roster.wear(fish, "ice")
	var pool: Vector3 = _life.companions.recalled(_life.roster.ids()[3], "home")
	var bank: Vector3 = Vector3.INF
	for i: int in 160:
		var turn: float = (i % 16) * TAU / 16.0
		var over: Vector3 = pool + Vector3(cos(turn), 0.0, sin(turn)) * (3.0 + (i / 16) * 2.5) + Vector3.UP * 3.0
		var hit: Dictionary = _life.companions._floor(over, 4.0)
		if hit.is_empty() or (hit["position"] as Vector3).y < pool.y + 0.05 or not (hit["collider"] is StaticBody3D):
			continue
		var way: Vector3 = (pool - over) * Vector3(1.0, 0.0, 1.0)
		if _life.power.freeze_reason((hit["position"] as Vector3) + way.normalized() * 3.0) == "":
			bank = hit["position"]
			break
	_check("找到岸邊", bank != Vector3.INF)
	if bank == Vector3.INF:
		return
	await _stand(bank)
	_player.visual.global_rotation.y = atan2(-(pool.x - _player.global_position.x), -(pool.z - _player.global_position.z))
	var said: String = _life.use_power(fish)
	_check("夥伴能在岸邊結冰", said == "" and _life.power.ice_count() == 1, [said, bank, pool])
	await _stand(_scene.world.point("spawn"))
	var had: int = _game.inventory.count("flower")
	_game.inventory.add("flower")
	said = _life.plant("fern")
	_check("從面板種下", said == "" and _life.garden.count() == 1 and _game.inventory.count("flower") == had, said)
	_game.fishing.bag["fish_1"] = 3
	for i: int in 3:
		_game.stock_home("fish_1")


func _reload() -> void:
	var kept: Array[String] = _life.roster.ids()
	var fish: String = kept[2]
	_life.command(kept[0], "stored")
	await _stand(_scene.world.point("spawn"))
	await _close()
	for days: float in [0.0, 400.0]:
		_now += days * DAY
		await _open()
		_check("讀檔後夥伴都在 %d 天" % int(days), _life.roster.ids() == kept, _life.roster.ids())
		var single: bool = true
		for id: String in kept:
			single = single and _once(id)
		_check("每位只有一份 %d 天" % int(days), single and _scene.scenery.wildlife.guests.size() <= kept.size())
		_check("名稱與形態保留 %d 天" % int(days), _life.roster.row(kept[0])["name"] == "雪球" and _life.roster.row(kept[0])["place"] == "stored" and "ice" in _life.roster.row(fish)["forms"])
		_check("家園魚不因離線減少 %d 天" % int(days), int(_game.fishing.bag.get("fish_0", 0)) == 1 and _game.fishing.home_count("fish_1") >= 3 and _life.garden.count() == 1, _game.fishing.export_home())
		var total: int = 0
		var spare: bool = true
		for index: int in Wildlife.HERDS.size():
			total += _scene.scenery.wildlife.herd_size(index)
			spare = spare and _scene.scenery.wildlife.herd_size(index) <= _scene.scenery.wildlife.herd_room(index)
		_check("野生族群仍在 %d 天" % int(days), total > 20 and spare, [total, _life.last_news])
		await _close()
	await _open()


func _breeding() -> void:
	var kept: Array[String] = _life.roster.ids()
	var fish: String = kept[2]
	var mate: String = kept[3]
	_life.command(fish, "stored")
	_life.command(mate, "home")
	_now += DAY * 30.0
	_life.advance_to_now()
	_check("收納中的親代不參與池塘繁殖", _life.home_fish_count() == 1 and _game.fishing.home_count("fish_0") == 0)
	_check("兩尾命名親魚同住家園", _life.command(fish, "home") == "" and _life.home_fish_count() == 2)
	_now += DAY * 30.0
	var world: Dictionary = _game.export_world()
	var wild: int = _life.ecology.count_of(LifeSystem.pond_id("fish_0"))
	var saved: int = int(world["home_fish"].get("fish_0", {}).get("count", 0))
	_check("命名親魚可繁殖，子代為普通魚且受容量限制", wild > 0 and wild + 2 <= LifeSystem.POND_ROOM and _life.roster.ids() == kept, wild)
	_check("同一次匯出包含同步結算的家園魚數量", saved == wild and _game.fishing.home_count("fish_0") == wild, [saved, wild])
	await _close()
	await _open()
	_check("重讀保留普通子代和唯一命名親魚", _game.fishing.home_count("fish_0") == wild and _life.home_fish_count() == 2 and _once(fish) and _once(mate))


func _clock() -> void:
	var rows: Dictionary = _life.export_state()["ecology"]
	var last: float = _life.clock_at
	_now -= 10.0 * DAY
	_check("時間倒退不結算", _life.advance_to_now() == 0.0 and _life.clock_at == last)
	_now += 10.0 * DAY
	_check("回到原時間不重複結算", _life.advance_to_now() == 0.0 and _life.export_state()["ecology"] == rows)
	await _close()
	await _open()
	var again: Dictionary = _life.export_state()["ecology"]
	await _close()
	await _open()
	_check("連續登入不重複結算", JSON.stringify(_life.export_state()["ecology"]) == JSON.stringify(again))
	var odd: Dictionary = _life.export_state()
	odd["later"] = {"a": 1}
	odd["roster"]["later"] = {"a": 2}
	(odd["roster"]["rows"] as Array).append({"id": "c999", "species": "dragon", "name": "未來"})
	(odd["roster"]["rows"] as Array).append({"id": "c999", "species": "sheep", "name": "重複"})
	(odd["roster"]["rows"] as Array).append((odd["roster"]["rows"] as Array)[0].duplicate(true))
	var count: int = _life.roster.size()
	_life.import_state(JSON.parse_string(JSON.stringify(odd)))
	var out: Dictionary = _life.export_state()
	_check("未知內容原樣保留", out["later"] == {"a": 1.0} and out["roster"].get("later") == {"a": 2.0} and (out["roster"]["rows"] as Array).any(func(row: Dictionary) -> bool: return row["species"] == "dragon"))
	_check("重複的 id 只留一份", _life.roster.size() == count and out["roster"]["rows"].size() == count + 1, [_life.roster.size(), count])
	var missing: Dictionary = _life.roster.spot(_life.roster.ids()[2], "home").duplicate(true)
	missing["isle"] = "future_island"
	missing["label"] = "原住處"
	_life.import_state({"roster": {"rows": [{"id": "c123", "species": "fish_0", "place": "home", "home": missing}]}})
	_check("未知島嶼的夥伴安全收納，不計入家園池塘", _life.roster.row("c123")["place"] == "stored" and _life.home_fish_count() == 0 and not _life.companions.bodies.has("c123"))
	_check("未知島嶼無法回家時保留原住處", _life.command("c123", "home") != "" and _life.export_state()["roster"]["rows"][0]["home"] == missing)
	_life.import_state({"roster": {"rows": [4, {"id": "c1", "species": "sheep", "at": {"x": "bad"}, "place": "moon", "forms": ["fire", "future"], "form": "fire"}]}, "clock": "x"})
	_check("壞資料不當機", _life.roster.size() == 1 and _life.roster.row("c1")["place"] == "stored")
	_check("未支援的形態保留資料但無法使用", "future" in _life.roster.row("c1")["forms"] and _life.roster.row("c1")["form"] == "" and not _life.roster.wear("c1", "fire") and not _life.roster.wear("c1", "future"))


func _cost() -> void:
	await _stand(_scene.world.point("spawn"))
	for i: int in 3:
		var id: String = _life.roster.add("sheep", "測%d" % i, {"place": "follow"})
		_life.command(id, "follow")
	_player.intent.move = Vector2(0.0, 0.6)
	var body: int = 0
	var rest: int = 0
	for i: int in 240:
		await physics_frame
		var from: int = Time.get_ticks_usec()
		_life.companions._physics_process(1.0 / 60.0)
		_life.companions._process(1.0 / 60.0)
		body += Time.get_ticks_usec() - from
		from = Time.get_ticks_usec()
		_life._physics_process(1.0 / 60.0)
		rest += Time.get_ticks_usec() - from
	_player.intent.move = Vector2.ZERO
	print("COST 三位跟隨 %.1f us/frame，其餘 %.1f us/frame" % [body / 240.0, rest / 240.0])
	var apart: float = INF
	await _steps(200)
	var spots: Array = _life.companions.bodies.values()
	for i: int in spots.size():
		for j: int in i:
			apart = minf(apart, (spots[i] as Companions.Body).animal.at.distance_to((spots[j] as Companions.Body).animal.at))
	_check("夥伴各站各的位置", apart > 0.6, apart)
	_check("每幀增加低於 1 毫秒", (body + rest) / 240.0 < 1000.0)
