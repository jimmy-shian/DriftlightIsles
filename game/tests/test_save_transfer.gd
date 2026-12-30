extends SceneTree

const DIR: String = "user://transfer_test"

var _failures: int = 0
var _picked: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_test_round_trip()
	_test_refusals()
	_test_write_failure()
	_test_replace()
	_test_isolated_recovery()
	await _test_pick()
	_wipe(DIR)
	print("TEST_SAVE_TRANSFER ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _world(name: String) -> Dictionary:
	return {"version": SaveStore.VERSION, "world_id": name, "saved_at": 1798000000.5, "build": [{"id": "bench", "x": 0.1234567890123}], "player": {"x": 1.5, "y": -2.0, "z": 3.0}, "fish": {"fish_0": 3}, "future_block": {"說明": "未知欄位\n要保留", "list": [1, 2, {"a": null}]}}


func _test_round_trip() -> void:
	var target: String = DIR + "/world.json"
	var world: Dictionary = _world("alpha")
	var error: String = SaveTransfer.write_world(target, world)
	_check("export succeeds", error == "", error)
	var package: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(target))
	var fields: bool = package.has_all(["backup_format_version", "world_schema_version", "world_id", "exported_at", "content_length", "sha256", "content"])
	_check("package carries every field", fields and package["content"] is String, package.keys())
	var result: Dictionary = SaveTransfer.read_world(target)
	_check("import returns the same world", result["error"] == "" and JSON.stringify(result["world"], "", true, true) == JSON.stringify(JSON.parse_string(JSON.stringify(world, "", true, true)), "", true, true), result["error"])
	_check("info names the world", result["info"].get("world_id") == "alpha" and result["info"].get("world_schema_version") == SaveStore.VERSION, result["info"])
	error = SaveTransfer.write_world(target, _world("beta"))
	_check("export over an older backup", error == "" and SaveTransfer.read_world(target)["info"].get("world_id") == "beta", error)
	_check("no draft left behind", _names("part").is_empty(), _names("part"))
	_check("empty world is not exported", SaveTransfer.write_world(DIR + "/empty.json", {}) != "" and not FileAccess.file_exists(DIR + "/empty.json"))


func _test_refusals() -> void:
	var source: String = DIR + "/source.json"
	SaveTransfer.write_world(source, _world("gamma"))
	var text: String = FileAccess.get_file_as_string(source)
	var package: Dictionary = JSON.parse_string(text)
	_refused("tampered content", text.replace("bench", "tower"), SaveTransfer.DAMAGED)
	_refused("truncated file", text.left(text.length() >> 1), SaveTransfer.DAMAGED)
	_refused("foreign json", "{\"hello\": 1}", SaveTransfer.NOT_BACKUP)
	_refused("array json", "[1, 2]", SaveTransfer.NOT_BACKUP)
	_refused("not json", "just text", SaveTransfer.NOT_BACKUP)
	_refused("empty file", "", SaveTransfer.READ_FAILED)
	var other: Dictionary = package.duplicate(true)
	other["backup_format_version"] = SaveTransfer.FORMAT_VERSION + 1
	_refused("newer backup format", JSON.stringify(other), SaveTransfer.NEWER)
	other = package.duplicate(true)
	other["world_schema_version"] = SaveStore.VERSION + 1
	_refused("newer world in header", JSON.stringify(other), SaveTransfer.NEWER)
	var newer: Dictionary = _world("gamma")
	newer["version"] = SaveStore.VERSION + 1
	_refused("newer world inside content", _repack(package, newer), SaveTransfer.NEWER)
	other = package.duplicate(true)
	other["content_length"] = int(package["content_length"]) + 1
	_refused("wrong length", JSON.stringify(other), SaveTransfer.DAMAGED)
	other = package.duplicate(true)
	other["world_id"] = "someone_else"
	_refused("header names another world", JSON.stringify(other), SaveTransfer.DAMAGED)
	other = package.duplicate(true)
	other["content"] = {"version": 1}
	_refused("content of wrong type", JSON.stringify(other), SaveTransfer.DAMAGED)
	var bent: Dictionary = _world("gamma")
	bent["player"] = "here"
	_refused("section of wrong type", _repack(package, bent), SaveTransfer.DAMAGED)
	bent = _world("gamma")
	bent.erase("build")
	_refused("missing section", _repack(package, bent), SaveTransfer.DAMAGED)
	bent = _world("gamma")
	bent["player"]["x"] = []
	_refused("座標型別錯誤", _repack(package, bent), SaveTransfer.DAMAGED)
	bent = _world("gamma")
	bent["life"] = {"roster": {"rows": [{"id": "c1"}, {"id": "c1"}]}}
	_refused("命名生物編號重複", _repack(package, bent), SaveTransfer.DAMAGED)
	bent = _world("gamma")
	var items: Array = [{"id": "stone#1", "kind": "stone"}]
	bent["inventory"] = {"items": items}
	bent["build"][0]["mats"] = items
	_refused("同一份材料同時出現在背包和建物", _repack(package, bent), SaveTransfer.DAMAGED)
	bent = _world("gamma")
	bent["dig"] = {"pits": [[0, 2, {}, 0, 1, "soil"]]}
	_refused("挖地紀錄座標異常", _repack(package, bent), SaveTransfer.DAMAGED)
	_check("same repacking of a good world is accepted", _outcome(_repack(package, _world("gamma"))) == "")
	_check("missing file", SaveTransfer.read_world(DIR + "/nowhere.json")["error"] == SaveTransfer.READ_FAILED)
	_check("empty path", SaveTransfer.read_world("")["error"] == SaveTransfer.READ_FAILED)
	var huge: FileAccess = FileAccess.open(DIR + "/huge.json", FileAccess.WRITE)
	huge.seek(SaveTransfer.MAX_BYTES + 10)
	huge.store_8(1)
	huge.close()
	_check("oversized file", SaveTransfer.read_world(DIR + "/huge.json")["error"] == SaveTransfer.TOO_LARGE)


func _repack(package: Dictionary, world: Dictionary) -> String:
	var made: Dictionary = package.duplicate(true)
	var content: String = JSON.stringify(world)
	made["content"] = content
	made["content_length"] = content.to_utf8_buffer().size()
	made["sha256"] = content.sha256_text()
	return JSON.stringify(made)


func _outcome(text: String) -> String:
	_put(DIR + "/case.json", text)
	return SaveTransfer.read_world(DIR + "/case.json")["error"]


func _refused(label: String, text: String, expected: String) -> void:
	_put(DIR + "/case.json", text)
	var result: Dictionary = SaveTransfer.read_world(DIR + "/case.json")
	_check(label, result["error"] == expected and (result["world"] as Dictionary).is_empty(), result["error"])


func _test_write_failure() -> void:
	_check("export into a missing folder fails", SaveTransfer.write_world(DIR + "/none/world.json", _world("delta")) == SaveTransfer.WRITE_FAILED)
	_check("export without a target fails", SaveTransfer.write_world("", _world("delta")) == SaveTransfer.WRITE_FAILED)
	var folder: String = DIR + "/taken.json"
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder))
	_check("export onto a folder fails and cleans up", SaveTransfer.write_world(folder, _world("delta")) == SaveTransfer.WRITE_FAILED and _names("part").is_empty(), _names("part"))
	_check("an unreachable document fails", SaveTransfer.write_world("content://missing/doc", _world("delta")) == SaveTransfer.WRITE_FAILED)


func _test_replace() -> void:
	var path: String = DIR + "/save.json"
	SaveStore.save_to(path, _world("old"))
	var digest: String = FileAccess.get_sha256(path)
	var error: String = SaveTransfer.replace_save(path, _world("new"))
	_check("replace succeeds", error == "" and SaveStore.load_from(path).get("world_id") == "new", error)
	var kept: PackedStringArray = _names("save.json.before-import-")
	_check("previous world is kept byte for byte", kept.size() == 1 and FileAccess.get_sha256(DIR + "/" + kept[0]) == digest, kept)
	SaveTransfer.replace_save(path, _world("third"))
	_check("second replace never overwrites a backup", _names("save.json.before-import-").size() == 2 and FileAccess.get_sha256(DIR + "/" + kept[0]) == digest)
	digest = FileAccess.get_sha256(path)
	var newer: Dictionary = _world("newer")
	newer["version"] = SaveStore.VERSION + 1
	_check("newer world is refused", SaveTransfer.replace_save(path, newer) == SaveTransfer.NEWER and FileAccess.get_sha256(path) == digest)
	_check("broken world is refused", SaveTransfer.replace_save(path, {"version": 1}) != "" and FileAccess.get_sha256(path) == digest)
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path + ".tmp"))
	_check("failed write keeps the old world", SaveTransfer.replace_save(path, _world("lost")) == SaveTransfer.REPLACE_FAILED and FileAccess.get_sha256(path) == digest)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
	var long_path: String = DIR + "/" + "a".repeat(232) + ".json"
	_put(long_path, JSON.stringify(_world("long")))
	digest = FileAccess.get_sha256(long_path)
	_check("failed backup stops the import", digest != "" and SaveTransfer.replace_save(long_path, _world("lost")) == SaveTransfer.KEEP_FAILED and FileAccess.get_sha256(long_path) == digest)
	var fresh: String = DIR + "/fresh.json"
	_check("first import without a save", SaveTransfer.replace_save(fresh, _world("first")) == "" and SaveStore.load_from(fresh).get("world_id") == "first" and _names("fresh.json.before-import-").is_empty())
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	var before: int = _names("save.json.before-import-").size()
	_check("backup-only world is kept too", SaveTransfer.replace_save(path, _world("fourth")) == "" and _names("save.json.before-import-").size() == before + 1)


func _test_isolated_recovery() -> void:
	var path: String = DIR + "/isolated.json"
	for i: int in SaveStore.SNAPSHOT_SLOTS:
		SaveStore.save_to(path, _world("old"))
		SaveStore.snapshot(path, 0.0)
	var temp: String = ProjectSettings.globalize_path(path + ".snap1.tmp")
	DirAccess.make_dir_absolute(temp)
	_check("無法建立新快照時取消匯入", SaveTransfer.replace_save(path, _world("new")) == SaveTransfer.REPLACE_FAILED)
	_check("原本的主檔、備份與快照都還在", SaveStore.load_from(path).get("world_id") == "old" and SaveStore.load_from(path + ".bak").get("world_id") == "old" and SaveStore.snapshots(path).size() == SaveStore.SNAPSHOT_SLOTS)
	DirAccess.remove_absolute(temp)
	_check("完成匯入後建立獨立的第一份快照", SaveTransfer.replace_save(path, _world("new")) == "" and SaveStore.snapshots(path).size() == 1)
	_put(path, "{broken")
	var restored: Dictionary = SaveStore.open(path)
	_check("剛匯入就損壞也只會回到新世界", restored["source"] == SaveStore.Source.SNAPSHOT and restored["data"].get("world_id") == "new")


func _test_pick() -> void:
	var done: Callable = func(path: String) -> void: _picked.append(path)
	SaveTransfer._on_native(false, PackedStringArray(), 0, done)
	_check("native cancel reports an empty path", _picked == [""], _picked)
	SaveTransfer._on_native(true, PackedStringArray(["content://docs/1"]), 0, done)
	_check("native choice is passed on untouched", _picked[-1] == "content://docs/1", _picked)
	_picked.clear()
	_check("dialog node opens", SaveTransfer._pick_with_node(true, "backup.json", done))
	await process_frame
	var dialog: FileDialog = _dialog()
	_check("dialog is ready to save", dialog != null and dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE and dialog.current_file == "backup.json")
	dialog.canceled.emit()
	await process_frame
	await process_frame
	_check("dialog cancel closes quietly", _picked == [""] and _dialog() == null, _picked)
	SaveTransfer._pick_with_node(false, "", done)
	await process_frame
	dialog = _dialog()
	_check("dialog is ready to open", dialog != null and dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE)
	dialog.file_selected.emit("C:/x.json")
	await process_frame
	await process_frame
	_check("dialog choice is passed on", _picked[-1] == "C:/x.json" and _dialog() == null, _picked)


func _dialog() -> FileDialog:
	for node: Node in root.get_children():
		if node is FileDialog and not node.is_queued_for_deletion():
			return node
	return null


func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _names(part: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file_name: String in DirAccess.get_files_at(DIR):
		if file_name.contains(part):
			found.append(file_name)
	return found


func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		return
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder + "/" + file_name))
	for name: String in DirAccess.get_directories_at(folder):
		_wipe(folder + "/" + name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
