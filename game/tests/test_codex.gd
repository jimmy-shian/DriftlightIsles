extends SceneTree

const FAR: Vector3 = Vector3(0.0, -400.0, 0.0)

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _log: DiscoveryLog
var _life: Wildlife


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	_log = _game.discovery
	_life = _scene.scenery.wildlife
	for i: int in 240:
		if _life.roaming():
			break
		await physics_frame
	_scene.process_mode = Node.PROCESS_MODE_DISABLED
	_owls()
	_flights()
	_moths()
	_sleepers()
	_records()
	await _panel()
	print("TEST_CODEX ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _owls() -> void:
	var owl: WildlifeOwls.Owl = _life.owls.owls[0]
	owl.mood = WildlifeOwls.Mood.WATCH
	_look(owl.at + Vector3(DiscoveryLog.OWL_REACH + 1.0, 0.0, 0.0))
	_check("夜梟離太遠不登錄", not _log.known("animal:owl"))
	owl.mood = WildlifeOwls.Mood.DOZE
	_look(owl.at + Vector3(3.0, 0.0, 0.0))
	_check("睡著的夜梟不登錄", not _log.known("animal:owl"))
	owl.mood = WildlifeOwls.Mood.WATCH
	_life.owls.hide()
	_look(owl.at + Vector3(3.0, 0.0, 0.0))
	_check("隱藏的夜梟不登錄", not _log.known("animal:owl"))
	_life.owls.show()
	_look(owl.at + Vector3(3.0, 0.0, 0.0))
	_check("看見夜梟會登錄", "夜梟" in _log.of_category("動物"), _log.of_category("動物"))


func _flights() -> void:
	var sky: WildlifeSky = _life.sky_life
	for pair: Array in [["bird", "飛鳥"], ["crane_fly", "飛鶴"]]:
		var id: String = "animal:" + str(pair[0])
		var row: Dictionary = {}
		for flight: Dictionary in sky.flights:
			if flight["kind"] == pair[0]:
				row = flight
		var gone: PackedFloat32Array = row["gone"]
		gone.fill(0.0)
		row["gone"] = gone
		_log.entries.erase(id)
		_look(sky.flight_point(row, 0, sky.time) + Vector3.UP * (DiscoveryLog.FLIGHT_REACH + 40.0))
		_check(pair[1] + "離太遠不登錄", not _log.known(id))
		gone.fill(1.0)
		row["gone"] = gone
		_look(sky.flight_point(row, 0, sky.time) + Vector3.DOWN * 5.0)
		_check(pair[1] + "離場時不登錄", not _log.known(id))
		gone.fill(0.0)
		row["gone"] = gone
		_look(sky.flight_point(row, 0, sky.time) + Vector3.DOWN * 5.0)
		_check(pair[1] + "靠近會登錄", _log.entries.get(id, {}).get("title", "") == pair[1])


func _moths() -> void:
	var at: Vector3 = _life.sky_life.moths[0]["at"]
	_log.entries.erase("animal:butterfly")
	_look(at + Vector3(0.0, 0.0, DiscoveryLog.MOTH_REACH + 60.0) + Vector3.UP * 100.0)
	_check("光蝶離太遠不登錄", not _log.known("animal:butterfly"))
	var weather: String = _game.sky.weather
	_game.sky.weather = "rain"
	_look(at + Vector3.UP)
	_check("雨天躲起來的光蝶不登錄", not _log.known("animal:butterfly"))
	_game.sky.weather = "clear"
	_look(at + Vector3.UP)
	_check("靠近光蝶會登錄", _log.entries.get("animal:butterfly", {}).get("title", "") == "光蝶")
	_game.sky.weather = weather


func _sleepers() -> void:
	var animal: Wildlife.Animal = _life.animals[0]
	var id: String = "animal:" + animal.kind
	var moods: Array[int] = []
	for other: Wildlife.Animal in _life.animals:
		moods.append(other.mood)
		other.mood = Wildlife.Mood.SLEEP
	_log.entries.erase(id)
	_look(animal.at + Vector3.RIGHT)
	_check("睡著的動物不登錄", not _log.known(id))
	for i: int in moods.size():
		_life.animals[i].mood = moods[i]
	animal.mood = Wildlife.Mood.STAND
	_look(animal.at + Vector3.RIGHT)
	_check("醒著的動物會登錄", _log.known(id))
	var names: Array[String] = []
	for species: Dictionary in FishingSystem.SPECIES:
		_log.catch_fish(species)
		names.append(species["name"])
	_check("魚名來自釣魚資料", _log.of_category("魚") == names, _log.of_category("魚"))


func _records() -> void:
	var before: float = Time.get_unix_time_from_system()
	_log.import_state({})
	var spot: Vector3 = _scene.world.isles.spot("coldland", "landing")
	_check("新紀錄可加入", _log.add("site:test", "試驗地標", "古蹟", spot) and not _log.add("site:test", "重複", "古蹟"))
	_check("新紀錄有時間與所在島", _log.time_of("site:test") >= before - 1.0 and _log.isle_title("site:test") == "寒地島", _log.entries["site:test"])
	_check("位置用法不變", _log.position_of("site:test").distance_to(spot) < 0.01 and _log.position_of("missing") == Vector3.INF)
	_check("世界外的位置不硬歸島", _log.isle_at(Gameplay.POOL_AT) == "" and _log.isle_at(_scene.world.point("spawn")) == "home")
	var saved: Dictionary = {
		"home": {"title": "主島", "category": "島嶼", "x": 0.0, "y": 3.0, "z": 0.0},
		"animal:sheep": {"title": "圓毛羊", "category": "動物"},
		"water:pond": {"title": "主島池塘", "category": "水域", "time": 100.0, "isle": "home", "note": {"later": [1, 2]}},
		"site:new": {"title": "新紀錄", "category": "未來分類", "time": 300.0},
		"fish:fish_0": {"title": "月白小魚", "category": "魚", "time": 200.0},
		"future": [1, 2, 3],
		"broken": {"other": true},
		"bad_title": {"title": 123, "category": "動物"},
		"bad_kind": {"title": "不可讀", "category": []},
	}
	saved["animal:sheep"].merge({"x": "壞掉", "y": 0, "z": 0})
	var text: String = JSON.stringify(saved)
	_log.import_state(JSON.parse_string(text))
	_check("未知欄位與內容原樣保留", JSON.stringify(_log.export_state()) == JSON.stringify(JSON.parse_string(text)), _log.export_state())
	_check("不認得的內容不當成發現", not _log.known("future") and not _log.known("broken"))
	_check("壞掉的名稱與分類不會混入回顧", not _log.known("bad_title") and not _log.known("bad_kind"))
	_check("座標格式錯誤保留發現但不標在地圖", _log.known("animal:sheep") and _log.position_of("animal:sheep") == Vector3.INF)
	_check("由新到舊排列", _log.recent().slice(0, 3) == ["site:new", "fish:fish_0", "water:pond"] and _log.recent().size() == 5, _log.recent())
	_check("舊紀錄由位置推得所在島", _log.isle_title("home") == "主島" and _log.isle_title("animal:sheep") == "" and _log.time_of("home") == 0.0)


func _panel() -> void:
	var panel := CodexPanel.new()
	panel.setup(_game)
	root.add_child(panel)
	panel.open()
	panel.show_category(CodexPanel.REVIEW)
	await process_frame
	await process_frame
	_check("圖鑑在畫面範圍內", panel.size.x <= 1280.0 and panel.size.y <= 720.0, panel.size)
	_check("回顧分頁可選", panel.current == CodexPanel.REVIEW and panel.tabs.has(CodexPanel.REVIEW) and panel._review.visible)
	var rows: PackedStringArray = panel._columns[0].text.split("\n")
	var times: PackedStringArray = panel._columns[2].text.split("\n")
	_check("回顧依序列出", rows.size() == 5 and rows[0] == "新紀錄" and rows[1] == "月白小魚" and rows[2] == "主島池塘", rows)
	_check("舊紀錄顯示較早以前", times[3] == "較早以前" and times[4] == "較早以前" and times[0] != "較早以前", times)
	var shown: String = _text(panel)
	_check("未發現內容不劇透", not shown.contains("夜梟") and not shown.contains("寒地島") and not shown.contains("%") and not shown.contains("／"), shown)
	for category: String in DiscoveryLog.CATEGORIES:
		panel.show_category(category)
		_check(category + "分頁照常", panel.body.visible and not panel._review.visible and panel.body.text != "")
	_log.import_state({})
	panel.show_category(CodexPanel.REVIEW)
	_check("沒有紀錄時只顯示提示", panel.body.visible and panel.body.text == CodexPanel.EMPTY and not panel._review.visible)
	panel.close()
	panel.queue_free()


func _text(node: Node) -> String:
	var found: String = ""
	for child: Node in node.find_children("*", "Control", true, false):
		if child is Label or child is Button:
			found += str(child.get("text")) + "|" + str((child as Control).tooltip_text) + "|"
	return found


func _look(at: Vector3) -> void:
	_player.global_position = at
	_player.state = Player.State.CLOSED_HOVER
	_log.scan()


func _check(label: String, ok: bool, detail: Variant = "") -> void:
	print("ok   " if ok else "FAIL ", label, "" if ok else " " + str(detail))
	if not ok:
		_failures += 1
