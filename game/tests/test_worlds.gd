extends SceneTree

const DIR: String = "user://test_worlds"
const SAVE: String = DIR + "/world.json"
const BACKUP: String = DIR + "/backup.json"

var _failures: int = 0
var _checks: int = 0
var _finished: int = 0
var _scene: MilestoneOne
var _game: Gameplay


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 150000:
		print("TEST_WORLDS FAILED timeout")
		quit(1)
	return false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_shelf()
	_cleanup()
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await _play()
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await _bring_back()
	_wipe(DIR)
	_check("每段都跑完", _finished == 4, _finished)
	print("TEST_WORLDS ", "PASSED" if _failures == 0 else "FAILED", " checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	_checks += 1
	if not passed:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _world(id: String, fish: int, at: float = 1798000000.0) -> Dictionary:
	return {"version": SaveStore.VERSION, "world_id": id, "saved_at": at, "build": [{"id": "bench", "x": 1.0}], "player": {"x": 0.0, "y": 5.0, "z": 0.0}, "fish": {"fish_0": fish}, "life": {"roster": {"rows": [{"id": "c1", "name": "小白"}]}}}


func _shelf() -> void:
	SaveStore.save_to(SAVE, _world("alpha", 1))
	var digest: String = FileAccess.get_sha256(SAVE)
	_check("沒有索引時使用原本的世界", WorldShelf.active_path(SAVE) == SAVE and WorldShelf.rows(SAVE).size() == 1)
	var other: Dictionary = WorldShelf.add(SAVE, _world("beta", 7))
	_check("另存為新世界", other["error"] == "" and FileAccess.file_exists(other["path"]), other)
	_check("原本的世界逐位元不變", FileAccess.get_sha256(SAVE) == digest)
	_check("匯入後不自動切換", WorldShelf.active_path(SAVE) == SAVE)
	var stored: Dictionary = SaveStore.load_from(other["path"])
	_check("不同世界保留原識別碼", stored["world_id"] == "beta" and not stored.has("branch_of"))
	_check("新世界有自己的回復點", SaveStore.snapshots(other["path"]).size() == 1)
	var twin: Dictionary = WorldShelf.add(SAVE, _world("alpha", 3, 1797000000.0))
	var branch: Dictionary = SaveStore.load_from(twin["path"])
	_check("同世界的備份成為獨立分支", branch["branch_of"] == "alpha" and branch["world_id"] != "alpha" and branch["world_id"].length() == 32, branch)
	_check("同名生物和建物沒有合併", branch["build"].size() == 1 and branch["life"]["roster"]["rows"].size() == 1 and int(branch["fish"]["fish_0"]) == 3)
	_check("找得到同一個世界", WorldShelf.twin(SAVE, "alpha")["path"] == SAVE and WorldShelf.twin(SAVE, "nobody").is_empty() and WorldShelf.twin(SAVE, "").is_empty())
	var names: Dictionary = {}
	for row: Dictionary in WorldShelf.rows(SAVE):
		names[row["name"]] = true
	_check("名稱不重複", names.size() == 3, names)
	_check("切換世界", WorldShelf.activate(SAVE, other["path"]) and WorldShelf.active_path(SAVE) == other["path"])
	SaveStore.save_to(WorldShelf.active_path(SAVE), _world("beta", 8))
	_check("各世界的存檔互不影響", FileAccess.get_sha256(SAVE) == digest and int(SaveStore.load_from(other["path"])["fish"]["fish_0"]) == 8)
	_check("不能切換到外部路徑", not WorldShelf.activate(SAVE, "user://settings.json") and not WorldShelf.activate(SAVE, WorldShelf.folder(SAVE) + "/world_none.json"))
	_put(WorldShelf.folder(SAVE) + "/index.json", JSON.stringify({"version": 1, "active": "../../secret.json"}))
	_check("索引指向外部時回到原本的世界", WorldShelf.active_path(SAVE) == SAVE)
	_put(WorldShelf.folder(SAVE) + "/index.json", "{broken")
	_check("索引損壞時回到原本的世界", WorldShelf.active_path(SAVE) == SAVE)
	_check("切回原本的世界", WorldShelf.activate(SAVE, SAVE) and WorldShelf.active_path(SAVE) == SAVE)
	var before: int = WorldShelf.paths(SAVE).size()
	var newer: Dictionary = _world("gamma", 1)
	newer["version"] = SaveStore.VERSION + 1
	_check("較新或損壞的世界不加入", WorldShelf.add(SAVE, newer)["error"] == SaveTransfer.NEWER and WorldShelf.add(SAVE, {"version": 1})["error"] == SaveTransfer.DAMAGED and WorldShelf.paths(SAVE).size() == before)
	var blocked: String = DIR + "/blocked.json"
	SaveStore.save_to(blocked, _world("delta", 1))
	_put(WorldShelf.folder(blocked), "file")
	_check("無法寫入時不留半套世界", WorldShelf.add(blocked, _world("omega", 1))["error"] == WorldShelf.COPY_FAILED and WorldShelf.paths(blocked).size() == 1)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(other["path"]), ProjectSettings.globalize_path(str(other["path"]) + ".bak"))
	_check("只剩備份的世界仍列出", WorldShelf.paths(SAVE).size() == before and WorldShelf.activate(SAVE, other["path"]))
	_finished += 1


func _cleanup() -> void:
	var path: String = DIR + "/clean.json"
	SaveStore.save_to(path, _world("clean", 1))
	SaveStore.save_to(path, _world("clean", 2))
	SaveStore.snapshot(path, 0.0)
	var drafts: Array[String] = [path + ".tmp", path + ".snap2.tmp"]
	var backups: Array[String] = [path + ".damaged-0123456789ab", path + ".before-import-2026-12-27_1200", path + ".bak.history-2026-12-27_1200", path + ".v0-0123456789ab"]
	for file: String in drafts + backups + [path + ".note", DIR + "/clean.jsonx.damaged-1"]:
		_put(file, "x")
	var found: Dictionary = SaveCleanup.scan(path)
	_check("分開列出暫存檔和舊備份", _paths(found[SaveCleanup.DRAFT]) == _sorted(drafts) and _paths(found[SaveCleanup.BACKUP]) == _sorted(backups), found)
	_put(backups[0], "changed")
	var done: Dictionary = SaveCleanup.clear(path, SaveCleanup.BACKUP, found[SaveCleanup.BACKUP])
	_check("確認後有變動的檔案不刪", done["removed"] == 3 and done["kept"] == 1 and FileAccess.file_exists(backups[0]), done)
	done = SaveCleanup.clear(path, SaveCleanup.BACKUP, [{"path": path, "sha": FileAccess.get_sha256(path), "bytes": 1}, {"path": path + ".bak", "sha": FileAccess.get_sha256(path + ".bak"), "bytes": 1}])
	_check("主檔和自動備份不能清除", done["removed"] == 0 and SaveStore.load_from(path)["world_id"] == "clean" and FileAccess.file_exists(path + ".bak") and SaveStore.snapshots(path).size() == 1)
	done = SaveCleanup.clear(path, SaveCleanup.DRAFT, found[SaveCleanup.DRAFT])
	_check("清除暫存檔不影響世界", done["removed"] == 2 and int(SaveStore.load_from(path)["fish"]["fish_0"]) == 2)
	_put(path, "{broken")
	found = SaveCleanup.scan(path)
	_check("主檔損壞時不提供清除", found[SaveCleanup.BACKUP].is_empty() and found[SaveCleanup.DRAFT].is_empty())
	_finished += 1


func _play() -> void:
	await _open()
	var panel: SettingsPanel = _game.hud._settings_panel
	_game.hud.toggle_settings()
	panel.show_page(SettingsPanel.PAGES.size())
	_game.fishing.bag["fish_1"] = 5
	_check("匯出目前的世界", _game.export_to(BACKUP))
	var origin: String = SaveStore.load_from(SAVE)["world_id"]
	_game.fishing.bag["fish_1"] = 9
	_check("匯入時提示同一個世界", _game.import_from(BACKUP) and panel._storage.text.contains("同一個世界") and panel.beside_button.is_visible_in_tree(), panel._storage.text)
	panel.beside_button.pressed.emit()
	await process_frame
	_check("另存後列出兩個世界", panel.world_buttons[0].is_visible_in_tree() and panel.world_buttons[1].is_visible_in_tree() and not panel.world_buttons[2].is_visible_in_tree())
	_check("使用中的世界不能再切換", panel.world_buttons[0].disabled and not panel.world_buttons[1].disabled)
	_check("取代流程沒有觸發", _game.persist and int(_game.fishing.bag["fish_1"]) == 9)
	var replaced: Array = []
	_game.world_replaced.connect(func() -> void: replaced.append(true))
	panel.world_buttons[1].pressed.emit()
	_check("切換前先保存目前的世界", replaced.size() == 1 and int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 9)
	await _close()
	await _open()
	_check("重開後載入另一個世界", _game.save_path != SAVE and int(_game.fishing.bag["fish_1"]) == 5, _game.save_path)
	_game.fishing.bag["fish_1"] = 6
	_check("另一個世界可以保存", _game.save() and int(SaveStore.load_from(_game.save_path)["fish"]["fish_1"]) == 6)
	var second: Dictionary = SaveStore.load_from(_game.save_path)
	_check("識別與名稱在存讀後保留", second["branch_of"] == origin and second["world_id"] != origin and second.has("world_name"))
	_check("原本的世界不受影響", int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 9)
	panel = _game.hud._settings_panel
	_game.hud.toggle_settings()
	panel.show_page(SettingsPanel.PAGES.size())
	var old: String = SAVE + ".damaged-0123456789ab"
	_put(old, "broken")
	panel.clean_button.pressed.emit()
	_check("清理頁列出舊備份", not panel.clean_buttons[SaveCleanup.BACKUP].disabled and panel.clean_buttons[SaveCleanup.DRAFT].disabled)
	panel.clean_buttons[SaveCleanup.BACKUP].pressed.emit()
	_check("清除前說明後果", panel._storage.text.contains("無法回到") and FileAccess.file_exists(old))
	panel.keep_button.pressed.emit()
	_check("取消後檔案還在", FileAccess.file_exists(old))
	panel.clean_buttons[SaveCleanup.BACKUP].pressed.emit()
	panel.show_page(0)
	panel.clear_button.pressed.emit()
	_check("離開頁面後確認失效", FileAccess.file_exists(old))
	panel.show_page(SettingsPanel.PAGES.size())
	panel.clean_button.pressed.emit()
	panel.clean_buttons[SaveCleanup.BACKUP].pressed.emit()
	panel.clear_button.pressed.emit()
	_check("確認後才清除", not FileAccess.file_exists(old) and panel._notice.text.contains("已清除 1 個"), panel._notice.text)
	_game._on_sky_edge(true)
	_check("高空邊界有圖示", _game.hud._toast_icon.texture == SoftTheme.glyph("wind_limit"))
	await _close()
	_finished += 1


func _bring_back() -> void:
	await _open()
	_game.fishing.bag["fish_1"] = 5
	_game.export_to(BACKUP)
	_game.fishing.bag["fish_1"] = 9
	_game.import_from(BACKUP)
	_game._on_import_confirmed()
	await _close()
	await _open()
	_check("匯入後使用備份內容", int(_game.fishing.bag["fish_1"]) == 5)
	var panel: SettingsPanel = _game.hud._settings_panel
	_game.hud.toggle_settings()
	panel.show_page(SettingsPanel.PAGES.size())
	panel.worlds_button.pressed.emit()
	_check("世界清單列出匯入前的備份", panel._worlds.size() == 2 and panel._world_labels[1].text.contains("匯入前的備份") and panel.world_buttons[1].text == "還原" and not panel.world_buttons[1].disabled, panel._world_labels[1].text)
	panel.world_buttons[1].pressed.emit()
	await _close()
	await _open()
	_check("按還原就回到匯入前的世界", _game.save_path != SAVE and int(_game.fishing.bag["fish_1"]) == 9, _game.fishing.bag)
	_check("匯入的世界仍然保留", int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 5)
	_check("還原後不再重複列出", WorldShelf.archives(SAVE).is_empty() and WorldShelf.rows(SAVE).size() == 2)
	_check("不能還原清單外的檔案", WorldShelf.revive(SAVE, BACKUP)["error"] != "" and FileAccess.file_exists(BACKUP))
	await _close()
	_finished += 1


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	_game = _scene.gameplay
	for i: int in 20:
		await physics_frame


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _paths(rows: Array) -> Array:
	return _sorted(rows.map(func(row: Dictionary) -> String: return row["path"]))


func _sorted(items: Array) -> Array:
	var copy: Array = items.duplicate()
	copy.sort()
	return copy


func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		return
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder + "/" + file_name))
	for name: String in DirAccess.get_directories_at(folder):
		_wipe(folder + "/" + name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
