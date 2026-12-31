extends SceneTree

const DIR: String = "user://test_save_safety"
const SAVE: String = DIR + "/world.json"
const BLOCK_SOURCE: String = "extends Node\nvar key := \"\"\nvar data: Variant = null\nvar fed := 0\nfunc _ready() -> void:\n\tadd_to_group(&\"save_block\")\nfunc save_key() -> String:\n\treturn key\nfunc export_state() -> Variant:\n\treturn data\nfunc import_state(value: Variant) -> void:\n\tdata = value\n\tfed += 1\n"

var _failures: int = 0
var _finished: int = 0
var _scene: MilestoneOne
var _game: Gameplay


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe()
	_store()
	_wipe()
	await _blocks()
	await _unknown()
	await _damaged()
	await _versions()
	_wipe()
	_pack()
	_wipe()
	await _later()
	_wipe()
	_check("every section finished", _finished == 7, _finished)
	print("TEST_SAVE_SAFETY ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _store() -> void:
	_check("save writes", SaveStore.save_to(SAVE, {"version": 1, "n": 1}))
	_check("巢狀無限值拒絕寫入", not SaveStore.save_to(SAVE, {"version": 1, "bad": [{"x": INF}]}))
	_check("odd number never leaves unreadable save", not SaveStore.load_from(SAVE).is_empty())
	_wipe()
	_write(SAVE + ".tmp", "{\"version\":1,\"n\":7}")
	_check("中斷後唯一的完整暫存檔可復原", SaveStore.open(SAVE)["source"] == SaveStore.Source.BACKUP)
	_check("重存失敗也保留最後完整的暫存內容", not SaveStore.save_to(SAVE, {"version": -1}) and SaveStore.load_from(SAVE).get("n") == 7)
	_wipe()
	SaveStore.save_to(SAVE, {"version": 1, "n": 1})
	SaveStore.save_to(SAVE, {"version": 1, "n": 2})
	_check("backup is previous save", int(JSON.parse_string(FileAccess.get_file_as_string(SAVE + ".bak"))["n"]) == 1)
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"))
	_check("blocked write reported", not SaveStore.save_to(SAVE, {"version": 1, "n": 3}))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"))
	_check("blocked write keeps old", int(SaveStore.load_from(SAVE)["n"]) == 2)
	_write(SAVE, "{broken")
	_check("save over damaged file", SaveStore.save_to(SAVE, {"version": 1, "n": 4}))
	_check("damaged file kept on save", _kept("damaged") == ["{broken"], _kept("damaged"))
	_check("good backup survives", int(JSON.parse_string(FileAccess.get_file_as_string(SAVE + ".bak"))["n"]) == 1)
	_wipe()
	SaveStore.save_to(SAVE, {"version": 1, "n": 5})
	_check("first snapshot", SaveStore.snapshot(SAVE, 300.0))
	_check("snapshot waits", not SaveStore.snapshot(SAVE, 300.0))
	for i: int in 5:
		SaveStore.save_to(SAVE, {"version": 1, "n": 10 + i, "saved_at": 10 + i})
		SaveStore.snapshot(SAVE, 0.0)
	_check("snapshots bounded", SaveStore.snapshots(SAVE).size() == SaveStore.SNAPSHOT_SLOTS, SaveStore.snapshots(SAVE))
	_write(SAVE, "x")
	_write(SAVE + ".bak", "y")
	_check("damaged source not snapshotted", not SaveStore.snapshot(SAVE, 0.0))
	var report: Dictionary = SaveStore.open(SAVE)
	_check("snapshot rescues world", report["source"] == SaveStore.Source.SNAPSHOT and int(report["data"]["n"]) >= 10, report)
	_check("newer file not overwritten", _newer_guard())
	_wipe()
	_write(SAVE, "{}")
	_write(SAVE + ".bak", "{\"version\": 1, \"n\": 8}")
	_check("空物件不會蓋掉完整備份", SaveStore.open(SAVE)["source"] == SaveStore.Source.BACKUP)
	_write(SAVE, "{\"version\":1.9}")
	_check("不接受非整數版本", SaveStore.open(SAVE)["source"] == SaveStore.Source.BACKUP)
	_finished += 1


func _newer_guard() -> bool:
	_wipe()
	_write(SAVE, "{\"version\": 99, \"gem\": 1}")
	_check("不能用相同的未支援版本覆寫未來存檔", not SaveStore.save_to(SAVE, {"version": 99}))
	return not SaveStore.save_to(SAVE, {"version": 1}) and FileAccess.get_file_as_string(SAVE) == "{\"version\": 99, \"gem\": 1}"


func _blocks() -> void:
	await _open()
	var early: Node = _block("test_early", {"a": 1})
	_game.add_child(early)
	_check("block saved", _game.save() and int(SaveStore.load_from(SAVE)["test_early"]["a"]) == 1)
	_game.sky._clock = 777.0
	_game.sky._weather_index = 4
	_game.sky._weather_clock = 55.0
	_game.save()
	await _close()
	await _open()
	_check("absent block survives save", _game.save() and int(SaveStore.load_from(SAVE).get("test_early", {}).get("a", 0)) == 1)
	_check("day and weather restored", absf(_game.sky._clock - 777.0) < 5.0 and _game.sky._weather_index == 4 and absf(_game.sky._weather_clock - 55.0) < 5.0, [_game.sky._clock, _game.sky._weather_index, _game.sky._weather_clock])
	var late: Node = _block("test_early", {"a": 0})
	_game.add_child(late)
	_check("save right after joining keeps data", _game.save() and int(SaveStore.load_from(SAVE)["test_early"]["a"]) == 1, late.data)
	await physics_frame
	await process_frame
	_check("late block fed once", late.fed == 1 and int(late.data["a"]) == 1, [late.fed, late.data])
	var idle: Node = _block("test_new", {"b": 2})
	_game.add_child(idle)
	await process_frame
	await process_frame
	_check("block without data untouched", idle.fed == 0 and int(idle.data["b"]) == 2)
	late.data = {"a": 9}
	_game.save()
	late.free()
	var again: Node = _block("test_early", null)
	_game.add_child(again)
	await process_frame
	await process_frame
	_check("rejoined block gets latest", again.data is Dictionary and int(again.data["a"]) == 9, again.data)
	await _close()
	_finished += 1


func _unknown() -> void:
	_wipe()
	var home: Vector3 = Vector3(2.0, 1.0, 3.0)
	_write(SAVE, JSON.stringify({
		"version": 1, "future": {"deep": [1, {"x": "y"}]},
		"build": [{"id": "bench", "x": home.x, "y": home.y, "z": home.z, "turn": 0, "group": 1}, {"id": "future_tower", "x": 5.0, "y": 6.0, "z": 7.0, "turn": 2, "group": 40, "glow": true}],
		"fish": {"fish_99": 3, "fish_1": 1}, "home_fish": {"fish_99": {"count": 2, "x": 1.0, "z": 1.0}},
		"stories": {"heard": ["future_story"], "presented": ["future_story"], "sites": ["future_site"], "mood": 5},
		"player": {"hat": "blue"},
	}))
	await _open()
	_check("known piece loads", _game.build.count() == 1, _game.build.count())
	for i: int in 2:
		_game.save()
	await _close()
	await _open()
	_game.save()
	var back: Dictionary = SaveStore.load_from(SAVE)
	_check("unknown field kept", back.get("future", {}).get("deep", []).size() == 2, back.get("future"))
	var towers: Array = (back["build"] as Array).filter(func(row: Dictionary) -> bool: return row["id"] == "future_tower")
	_check("unknown piece kept once", towers.size() == 1 and towers[0].get("glow") == true and int(towers[0]["group"]) == 40, back["build"])
	_check("unknown fish kept", int(back["fish"].get("fish_99", 0)) == 3 and int(back["home_fish"].get("fish_99", {}).get("count", 0)) == 2, [back["fish"], back["home_fish"]])
	_check("unknown stories kept once", (back["stories"]["heard"] as Array).count("future_story") == 1 and (back["stories"]["presented"] as Array).count("future_story") == 1 and int(back["stories"].get("mood", 0)) == 5, back["stories"])
	_check("unknown player field kept", back["player"].get("hat", "") == "blue" and back["player"].has("x"), back["player"])
	await _close()
	_finished += 1


func _damaged() -> void:
	_wipe()
	_write(SAVE, "{\"version\": 1, \"fish\": {\"fish_1\": 4}")
	_write(SAVE + ".bak", "junk")
	await _open()
	_check("lost save told", _game.has_node("SaveNotice") and _game.load_source == SaveStore.Source.LOST)
	_game.save()
	_game.save()
	var kept: Array = _kept("damaged")
	_check("both damaged files kept", "{\"version\": 1, \"fish\": {\"fish_1\": 4}" in kept and "junk" in kept, kept)
	await _close()
	_wipe()
	_write(SAVE, "broken")
	_write(SAVE + ".bak", "{\"version\": 1, \"fish\": {\"fish_1\": 6}}")
	await _open()
	_check("backup use told", _game.has_node("SaveNotice") and int(_game.fishing.bag.get("fish_1", 0)) == 6)
	_check("damaged main kept", _kept("damaged") == ["broken"], _kept("damaged"))
	await _close()
	_finished += 1


func _versions() -> void:
	_wipe()
	var newer: String = "{\"version\": 99, \"fish\": {\"fish_1\": 7}}"
	_write(SAVE, newer)
	await _open()
	_check("newer save refuses writing", not _game.save() and _game.save_locked and (_game.get_node("SaveWarning") as CanvasLayer).visible)
	_check("newer save untouched", FileAccess.get_file_as_string(SAVE) == newer)
	await _close()
	_check("newer save untouched after exit", FileAccess.get_file_as_string(SAVE) == newer)
	_wipe()
	var older: String = "{\"fish\": {\"fish_1\": 8}}"
	_write(SAVE, older)
	await _open()
	_check("older save migrates", _game.save() and int(_game.fishing.bag.get("fish_1", 0)) == 8 and int(SaveStore.load_from(SAVE)["version"]) == SaveStore.VERSION)
	_check("older original kept", _kept("v0") == [older], _kept("v0"))
	await _close()
	_wipe()
	_write(SAVE, "bad")
	_write(SAVE + ".bak", older)
	await _open()
	_check("遷移備份時完整保留真正讀入的舊版", _kept("v0") == [older] and int(_game.fishing.bag.get("fish_1", 0)) == 8)
	await _close()
	_finished += 1


func _pack() -> void:
	var rows: Array = []
	for i: int in 400:
		rows.append({"id": "bench", "x": i * 0.7312345, "note": "木椅%d" % i, "turn": i})
	var world: Dictionary = {"version": 1, "n": 1, "build": rows}
	var plain: Dictionary = JSON.parse_string(JSON.stringify(world, "", true, true))
	_check("大型世界壓縮保存且內容不變", SaveStore.save_to(SAVE, world) and SaveStore.load_from(SAVE) == plain)
	_check("壓縮後不到原本三成", FileAccess.get_size(SAVE) * 10 < JSON.stringify(world, "", true, true).to_utf8_buffer().size() * 3, FileAccess.get_size(SAVE))
	world["n"] = 2
	SaveStore.save_to(SAVE, world)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(SAVE)
	bytes[bytes.size() >> 1] ^= 1
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var report: Dictionary = SaveStore.open(SAVE)
	_check("壓縮檔壞一個位元也能發現並改用備份", report["source"] == SaveStore.Source.BACKUP and int(report["data"]["n"]) == 1, report["source"])
	_write(SAVE, JSON.stringify(world))
	_check("舊的純文字存檔仍可讀取", SaveStore.load_from(SAVE) == JSON.parse_string(JSON.stringify(world)))
	_check("無法還原的字元不會寫壞存檔", not SaveStore.save_to(SAVE, {"version": 1, "a": char(11)}) and int(SaveStore.load_from(SAVE)["n"]) == 2)
	_finished += 1


func _later() -> void:
	await _open()
	_game.save()
	var before: String = FileAccess.get_sha256(SAVE)
	_game.fishing.bag["fish_1"] = 11
	for i: int in 30:
		_game.request_save()
		await process_frame
	_check("連續操作先合併，不逐次寫入", FileAccess.get_sha256(SAVE) == before)
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 15000 and (_game._asked_since >= 0 or _game._task != -1):
		await process_frame
	_check("停手後自動寫入", int(SaveStore.load_from(SAVE)["fish"].get("fish_1", 0)) == 11 and not _game.save_failed, Time.get_ticks_msec() - from)
	_game.fishing.bag["fish_1"] = 12
	_game._save_later()
	_game.fishing.bag["fish_1"] = 13
	_check("背景寫入途中直接保存，以最新內容為準", _game.save() and int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 13)
	before = FileAccess.get_sha256(SAVE)
	_game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check("剛存過又切到背景不重複寫入", FileAccess.get_sha256(SAVE) == before)
	_game.fishing.bag["fish_1"] = 14
	_game.request_save()
	_game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check("切到背景時立即寫入未存的操作", int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 14)
	var good: String = _game.save_path
	_write(DIR + "/wall", "x")
	_game.save_path = DIR + "/wall/world.json"
	_game._save_later()
	_game._settle()
	await process_frame
	await process_frame
	var ask: Node = _game.get_node_or_null("SaveAsk")
	_check("背景保存失敗時詢問是否離開", _game.save_failed and ask is ConfirmationDialog and (ask as ConfirmationDialog).dialog_text.contains("是否要先離開遊戲"))
	_game.save()
	await process_frame
	_check("同一次失敗不重複詢問", _game.find_children("SaveAsk*", "ConfirmationDialog", false, false).size() == 1)
	var quits: Array = []
	_game.hud._menu.quit_call = func() -> void: quits.append(true)
	_game.save_path = good
	(ask as ConfirmationDialog).custom_action.emit(&"retry")
	await process_frame
	await process_frame
	_check("重試成功後關閉詢問", not _game.save_failed and not _game.has_node("SaveAsk") and quits.is_empty())
	_game.save_path = DIR + "/wall/world.json"
	_game.save()
	await process_frame
	await process_frame
	(_game.get_node("SaveAsk") as ConfirmationDialog).confirmed.emit()
	_check("選擇離開就離開遊戲", quits.size() == 1)
	_game.save_path = good
	_game.save()
	await _close()
	_finished += 1


func _block(key: String, data: Variant) -> Node:
	var source := GDScript.new()
	source.source_code = BLOCK_SOURCE
	source.reload()
	var node: Node = source.new()
	node.key = key
	node.data = data
	return node


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	_game = _scene.gameplay
	for i: int in 10:
		await physics_frame


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _kept(tag: String) -> Array:
	var texts: Array = []
	for file: String in DirAccess.get_files_at(DIR):
		if ("." + tag + "-") in file:
			texts.append(FileAccess.get_file_as_string(DIR + "/" + file))
	return texts


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DIR)):
		return
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "/" + file))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1
