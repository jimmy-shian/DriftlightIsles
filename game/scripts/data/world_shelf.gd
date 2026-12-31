class_name WorldShelf
extends RefCounted

const INDEX_NAME: String = "index.json"
const FIRST_NAME: String = "世界 1"
const ARCHIVE_TAG: String = ".before-import-"
const COPY_FAILED: String = "匯入失敗，目前的世界沒有變動。"


static func folder(main: String) -> String:
	return main.get_basename() + "_worlds"


static func paths(main: String) -> PackedStringArray:
	var found := PackedStringArray([main])
	var home: String = folder(main)
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(home)):
		var files: PackedStringArray = DirAccess.get_files_at(home)
		files.sort()
		for file_name: String in files:
			var path: String = _slot_path(main, file_name)
			if not path.is_empty() and not found.has(path):
				found.append(path)
	return found


static func active_path(main: String) -> String:
	var index: Dictionary = SaveStore.load_from(_index(main))
	if not index.get("active") is String:
		return main
	var chosen: String = _slot_path(main, index["active"])
	return chosen if not chosen.is_empty() and paths(main).has(chosen) else main


static func rows(main: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var active: String = active_path(main)
	for path: String in paths(main):
		var data: Dictionary = _peek(path)
		result.append({
			"path": path,
			"active": path == active,
			"readable": not data.is_empty(),
			"name": name_of(data, path == main),
			"world_id": str(data.get("world_id", "")),
			"saved_at": data.get("saved_at", 0.0),
			"version": SaveStore.version_of(data),
		})
	return result


static func archives(main: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for path: String in paths(main):
		for file_name: String in DirAccess.get_files_at(path.get_base_dir()):
			if not file_name.begins_with(path.get_file() + ARCHIVE_TAG):
				continue
			var full: String = path.get_base_dir().path_join(file_name)
			var data: Variant = SaveStore._read_json_dict(full)
			if data is Dictionary:
				result.append({"path": full, "active": false, "readable": true, "archived": true, "name": name_of(data, path == main), "world_id": str(data.get("world_id", "")), "saved_at": data.get("saved_at", 0.0), "version": SaveStore.version_of(data)})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _stamp(a) > _stamp(b))
	return result


static func revive(main: String, archive: String) -> Dictionary:
	if not archives(main).any(func(row: Dictionary) -> bool: return row["path"] == archive):
		return {"error": SaveTransfer.DAMAGED, "path": ""}
	var data: Dictionary = SaveStore.migrate(SaveStore._read_json_dict(archive))
	var made: Dictionary = add(main, data)
	if made["error"] == "":
		SaveTransfer._discard(archive)
	return made


static func name_of(data: Dictionary, first: bool = false) -> String:
	var given: Variant = data.get("world_name", "")
	if given is String and not (given as String).strip_edges().is_empty():
		return (given as String).strip_escapes().strip_edges().left(12)
	return FIRST_NAME if first else "未命名"


static func twin(main: String, world_id: String) -> Dictionary:
	if world_id.is_empty():
		return {}
	var newest: Dictionary = {}
	for row: Dictionary in rows(main):
		if row["world_id"] == world_id and (newest.is_empty() or _stamp(row) > _stamp(newest)):
			newest = row
	return newest


static func add(main: String, world: Dictionary) -> Dictionary:
	if not SaveTransfer._shape_ok(world):
		return {"error": SaveTransfer.DAMAGED, "path": ""}
	if SaveStore.version_of(world) > SaveStore.VERSION:
		return {"error": SaveTransfer.NEWER, "path": ""}
	var made: Dictionary = world.duplicate(true)
	if not twin(main, str(world.get("world_id", ""))).is_empty():
		made["branch_of"] = world["world_id"]
		made["world_id"] = _fresh_id()
	elif str(made.get("world_id", "")).is_empty():
		made["world_id"] = _fresh_id()
	made["world_name"] = _free_label(main, name_of(world))
	var path: String = "%s/world_%s.json" % [folder(main), _fresh_id().left(12)]
	if not SaveStore.save_to(path, made) or not SaveStore.snapshot(path, 0.0):
		for leftover: String in [path, path + ".snap1", path + ".snap1.tmp", path + ".tmp"]:
			SaveTransfer._discard(leftover)
		return {"error": COPY_FAILED, "path": ""}
	return {"error": "", "path": path}


static func fitted(main: String, path: String, world: Dictionary, current: Dictionary) -> Dictionary:
	var made: Dictionary = world.duplicate(true)
	made.erase("world_name")
	if current.has("world_name"):
		made["world_name"] = current["world_name"]
	var id: String = str(world.get("world_id", ""))
	if not id.is_empty() and rows(main).any(func(row: Dictionary) -> bool: return row["path"] != path and row["world_id"] == id):
		made["branch_of"] = id
		made["world_id"] = _fresh_id()
	return made


static func activate(main: String, path: String) -> bool:
	if not paths(main).has(path) or _peek(path).is_empty():
		return false
	var target: String = "" if path == main else path.get_file()
	return SaveStore.save_to(_index(main), {"version": SaveStore.VERSION, "active": target})


static func _peek(path: String) -> Dictionary:
	for candidate: String in PackedStringArray([path, path + ".bak"]) + SaveStore.snapshots(path):
		var data: Variant = SaveStore._read_json_dict(candidate)
		if data is Dictionary:
			return data
	return {}


static func _slot_path(main: String, file_name: String) -> String:
	if file_name.get_file() != file_name or not file_name.begins_with("world_"):
		return ""
	var stop: int = file_name.find(".json")
	return "" if stop < 0 else folder(main) + "/" + file_name.left(stop + 5)


static func _index(main: String) -> String:
	return folder(main) + "/" + INDEX_NAME


static func _stamp(row: Dictionary) -> float:
	var at: Variant = row.get("saved_at", 0.0)
	return float(at) if at is float or at is int else 0.0


static func _free_label(main: String, wanted: String) -> String:
	var taken: Dictionary = {}
	for row: Dictionary in rows(main):
		taken[row["name"]] = true
	if wanted != "未命名" and not taken.has(wanted):
		return wanted
	var number: int = 2
	while taken.has("世界 %d" % number):
		number += 1
	return "世界 %d" % number


static func _fresh_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()
