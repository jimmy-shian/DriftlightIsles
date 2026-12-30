class_name SaveTransfer
extends RefCounted

const FORMAT_VERSION: int = 1
const KIND: String = "driftlight_isles_world"
const MAX_BYTES: int = 32 * 1024 * 1024
const CHUNK: int = 65536
const URI: String = "content://"
const NO_WORLD: String = "目前沒有可以匯出的世界。"
const WRITE_FAILED: String = "匯出沒有成功：無法完整寫入選定的位置。請確認空間足夠，或換一個位置再試。"
const READ_FAILED: String = "無法讀取這個檔案。請確認檔案還在，雲端檔案請先下載到裝置。"
const TOO_LARGE: String = "這個檔案太大，不是可以匯入的世界備份。"
const NOT_BACKUP: String = "這不是《浮光群島》的世界備份檔。"
const DAMAGED: String = "這份備份不完整或已損壞，沒有匯入。請改用另一份備份。"
const NEWER: String = "這份備份來自較新版本的遊戲。請先更新遊戲再匯入。"
const KEEP_FAILED: String = "無法先備份目前的世界，所以沒有匯入。請確認儲存空間足夠後再試。"
const REPLACE_FAILED: String = "匯入沒有成功，原本的世界保持不變。請確認儲存空間足夠後再試。"
const SHAPES: Dictionary = {
	"build": [TYPE_ARRAY],
	"fish": [TYPE_DICTIONARY],
	"home_fish": [TYPE_DICTIONARY],
	"hints": [TYPE_ARRAY],
	"player": [TYPE_DICTIONARY],
	"discovery": [TYPE_DICTIONARY],
	"inventory": [TYPE_DICTIONARY],
	"gather": [TYPE_DICTIONARY],
	"stories": [TYPE_DICTIONARY],
	"dig": [TYPE_DICTIONARY],
	"world_id": [TYPE_STRING],
	"story_packs": [TYPE_DICTIONARY],
	"sky": [TYPE_DICTIONARY],
	"blueprints": [TYPE_DICTIONARY],
	"life": [TYPE_DICTIONARY],
	"story_events": [TYPE_DICTIONARY],
	"map_marks": [TYPE_DICTIONARY],
	"islands": [TYPE_DICTIONARY],
}


static func suggested_name() -> String:
	return "DriftlightIsles_%s.json" % _stamp()


static func write_world(target: String, world: Dictionary) -> String:
	if target.is_empty():
		return WRITE_FAILED
	if not _shape_ok(world):
		return NO_WORLD
	var content: String = JSON.stringify(world, "", true, true)
	var package: String = JSON.stringify({
		"kind": KIND,
		"backup_format_version": FORMAT_VERSION,
		"world_schema_version": SaveStore.version_of(world),
		"world_id": str(world.get("world_id", "")),
		"exported_at": Time.get_datetime_string_from_system(true) + "Z",
		"content_length": content.to_utf8_buffer().size(),
		"sha256": content.sha256_text(),
		"content": content,
	}, "\t", false)
	if package.to_utf8_buffer().size() > MAX_BYTES:
		return "這個世界太大，超過備份檔的大小上限，沒有匯出。"
	if target.begins_with(URI):
		return "" if _write_checked(target, package) else WRITE_FAILED
	var draft: String = _free_name(target + ".part")
	if not _write_checked(draft, package):
		_discard(draft)
		return WRITE_FAILED
	if DirAccess.rename_absolute(_absolute(draft), _absolute(target)) != OK:
		_discard(draft)
		return WRITE_FAILED
	return "" if _matches(target, package) else WRITE_FAILED


static func read_world(source: String) -> Dictionary:
	var loaded: Dictionary = _read_bytes(source)
	if loaded["error"] != "":
		return _refuse(loaded["error"])
	var package: Variant = _parse((loaded["bytes"] as PackedByteArray).get_string_from_utf8())
	if not package is Dictionary:
		return _refuse(DAMAGED if (loaded["bytes"] as PackedByteArray).get_string_from_utf8().contains(KIND) else NOT_BACKUP)
	if package.get("kind") is not String or package["kind"] != KIND or not _is_count(package.get("backup_format_version")):
		return _refuse(NOT_BACKUP)
	if int(package["backup_format_version"]) > FORMAT_VERSION:
		return _refuse(NEWER)
	if not package.get("content") is String or not package.get("sha256") is String or not package.get("world_id") is String or not package.get("exported_at") is String or not _is_count(package.get("content_length")) or not _is_count(package.get("world_schema_version")):
		return _refuse(DAMAGED)
	var content: String = package["content"]
	if content.to_utf8_buffer().size() != int(package["content_length"]) or content.sha256_text() != package["sha256"]:
		return _refuse(DAMAGED)
	if int(package["world_schema_version"]) > SaveStore.VERSION:
		return _refuse(NEWER)
	var world: Variant = _parse(content)
	if not world is Dictionary:
		return _refuse(DAMAGED)
	if SaveStore.version_of(world) > SaveStore.VERSION:
		return _refuse(NEWER)
	if not _shape_ok(world) or SaveStore.version_of(world) != int(package["world_schema_version"]) or str(world.get("world_id", "")) != package["world_id"]:
		return _refuse(DAMAGED)
	var info: Dictionary = {
		"backup_format_version": int(package["backup_format_version"]),
		"world_schema_version": int(package["world_schema_version"]),
		"world_id": package["world_id"],
		"exported_at": package["exported_at"],
		"saved_at": world.get("saved_at", ""),
		"story_packs": world.get("story_packs", {}),
	}
	return {"error": "", "world": SaveStore.migrate(world), "info": info}


static func replace_save(save_path: String, world: Dictionary) -> String:
	if save_path.is_empty() or not _shape_ok(world):
		return DAMAGED
	if SaveStore.version_of(world) > SaveStore.VERSION:
		return NEWER
	var report: Dictionary = SaveStore.open(save_path)
	if report["source"] == SaveStore.Source.NEWER:
		return NEWER
	if not report["safe"]:
		return KEEP_FAILED
	var current: String = report["path"]
	if FileAccess.file_exists(current):
		var digest: String = FileAccess.get_sha256(current)
		var kept: String = _free_name("%s.before-import-%s" % [save_path, _stamp()])
		if kept.get_file().length() > 255 or digest.is_empty():
			return KEEP_FAILED
		if DirAccess.copy_absolute(_absolute(current), _absolute(kept)) != OK or FileAccess.get_sha256(kept) != digest:
			_discard(kept)
			return KEEP_FAILED
	var draft: String = save_path + ".tmp"
	var checkpoint: String = save_path + ".snap1"
	var payload: String = JSON.stringify(world, "", true, true)
	if not SaveStore._write_checked(draft, payload):
		return REPLACE_FAILED
	if not SaveStore._write_checked(checkpoint + ".tmp", payload):
		_discard(draft)
		return REPLACE_FAILED
	var archived: Dictionary[String, String] = {}
	var older: PackedStringArray = SaveStore.snapshots(save_path)
	if FileAccess.file_exists(save_path + ".bak"):
		older.append(save_path + ".bak")
	for old: String in older:
		var target: String = _free_name(old + ".history-" + _stamp())
		if DirAccess.rename_absolute(_absolute(old), _absolute(target)) != OK:
			_rollback(save_path, archived)
			return KEEP_FAILED
		archived[old] = target
	if DirAccess.rename_absolute(_absolute(checkpoint + ".tmp"), _absolute(checkpoint)) != OK:
		_rollback(save_path, archived)
		return REPLACE_FAILED
	if DirAccess.rename_absolute(_absolute(draft), _absolute(save_path)) != OK:
		_discard(checkpoint)
		_rollback(save_path, archived)
		return REPLACE_FAILED
	return ""


static func _rollback(path: String, archived: Dictionary[String, String]) -> void:
	for original: String in archived:
		DirAccess.rename_absolute(_absolute(archived[original]), _absolute(original))
	_discard(path + ".tmp")
	_discard(path + ".snap1.tmp")


static func pick(save_mode: bool, suggested: String, done: Callable) -> bool:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var mode: DisplayServer.FileDialogMode = DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if save_mode else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
		if DisplayServer.file_dialog_show(_pick_title(save_mode), _start_folder(), suggested if save_mode else "", false, mode, _filters(save_mode), _on_native.bind(done)) == OK:
			return true
	return _pick_with_node(save_mode, suggested, done)


static func _pick_with_node(save_mode: bool, suggested: String, done: Callable) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save_mode else FileDialog.FILE_MODE_OPEN_FILE
	dialog.title = _pick_title(save_mode)
	dialog.filters = PackedStringArray(["*.json;世界備份"])
	var folder: String = _start_folder()
	if not folder.is_empty():
		dialog.current_dir = folder
	if save_mode:
		dialog.current_file = suggested
	dialog.file_selected.connect(func(path: String) -> void: _finish(dialog, path, done))
	dialog.canceled.connect(func() -> void: _finish(dialog, "", done))
	tree.root.add_child(dialog)
	dialog.popup_centered_ratio.call_deferred(0.8)
	return true


static func _finish(dialog: FileDialog, path: String, done: Callable) -> void:
	dialog.queue_free()
	if done.is_valid():
		done.call(path)


static func _on_native(ok: bool, paths: PackedStringArray, _filter: int, done: Callable) -> void:
	if done.is_valid():
		done.call(paths[0] if ok and not paths.is_empty() else "")


static func _pick_title(save_mode: bool) -> String:
	return "匯出存檔" if save_mode else "匯入存檔"


static func _filters(save_mode: bool) -> PackedStringArray:
	if OS.has_feature("android") and not save_mode:
		return PackedStringArray()
	return PackedStringArray(["*.json;世界備份;application/json"])


static func _start_folder() -> String:
	return "" if OS.has_feature("android") else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)


static func _refuse(message: String) -> Dictionary:
	return {"error": message, "world": {}, "info": {}}


static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 1.0 and float(value) == floorf(float(value))


static func _shape_ok(world: Dictionary) -> bool:
	return _is_count(world.get("version")) and world.has("build") and world.has("player") and _fields_ok(world)


static func _fields_ok(world: Dictionary, strict: bool = true) -> bool:
	for key: String in SHAPES:
		if world.has(key) and not (SHAPES[key] as Array).has(typeof(world[key])):
			return false
	if not _numeric_fields(world, ["saved_at"]) or not _numeric_fields(world.get("player", {}), ["x", "y", "z", "yaw"]):
		return false
	var inventory: Dictionary = world.get("inventory", {})
	var owners: Variant = {} if strict else null
	if not _numeric_fields(inventory, ["next"]) or not _unique_rows(inventory.get("items", []), owners, true):
		return false
	for piece: Variant in world.get("build", []):
		if not strict and not piece is Dictionary:
			continue
		if not piece is Dictionary or not piece.get("id") is String or piece["id"].is_empty():
			return false
		if not _numeric_fields(piece, ["x", "y", "z", "turn", "group", "adrift"]) or not _unique_rows(piece.get("mats", []), owners, true):
			return false
	var roster: Variant = world.get("life", {}).get("roster", {})
	if not roster is Dictionary or not _unique_rows(roster.get("rows", []), {} if strict else null, false):
		return false
	var dig: Dictionary = world.get("dig", {})
	if not _numeric_fields(dig, ["digs"]) or not dig.get("pits", []) is Array:
		return false
	for pit: Variant in dig.get("pits", []):
		if not pit is Array or pit.size() < 6 or not pit[5] is String:
			return false
		for i: int in 5:
			if not SaveStore.is_number(pit[i]):
				return false
	for source: Variant in [world.get("gather", {}), dig.get("ores", {})]:
		if not source is Dictionary:
			return false
		for row: Variant in source.values():
			if not row is Dictionary or not _numeric_fields(row, ["turn", "until"]):
				return false
	return true


static func _numeric_fields(data: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		if data.has(key) and not SaveStore.is_number(data[key]):
			return false
	return true


static func _unique_rows(rows: Variant, seen: Variant, material: bool) -> bool:
	if not rows is Array:
		return false
	for row: Variant in rows:
		if not row is Dictionary or not row.get("id") is String or row["id"].is_empty() or (seen != null and seen.has(row["id"])):
			return false
		if material and (not row.get("kind") is String or row["kind"].is_empty()):
			return false
		if seen != null:
			seen[row["id"]] = true
	return true


static func _parse(text: String) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK else null


static func _read_bytes(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ) if not path.is_empty() else null
	if file == null:
		return {"error": READ_FAILED, "bytes": PackedByteArray()}
	var bytes := PackedByteArray()
	while bytes.size() <= MAX_BYTES:
		var part: PackedByteArray = file.get_buffer(CHUNK)
		if part.is_empty():
			break
		bytes.append_array(part)
	var problem: String = ""
	if bytes.size() > MAX_BYTES:
		problem = TOO_LARGE
	elif bytes.is_empty() or not file.get_error() in [OK, ERR_FILE_EOF]:
		problem = READ_FAILED
	return {"error": problem, "bytes": bytes}


static func _matches(path: String, text: String) -> bool:
	var loaded: Dictionary = _read_bytes(path)
	return loaded["error"] == "" and loaded["bytes"] == text.to_utf8_buffer() and read_world(path)["error"] == ""


static func _write_checked(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote: bool = file.store_buffer(text.to_utf8_buffer())
	file.flush()
	wrote = wrote and file.get_error() == OK
	file.close()
	return wrote and _matches(path, text)


static func _free_name(wanted: String) -> String:
	var found: String = wanted
	var turn: int = 2
	while FileAccess.file_exists(found):
		found = "%s-%d" % [wanted, turn]
		turn += 1
	return found


static func _discard(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(_absolute(path))


static func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace("T", "_").replace(":", "")


static func _absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path)
