class_name SaveStore
extends RefCounted

enum Source { NONE, MAIN, BACKUP, SNAPSHOT, LOST, NEWER }

const DEFAULT_PATH: String = "user://driftlight_save.json"
const VERSION: int = 1
const SNAPSHOT_SLOTS: int = 3
const SNAPSHOT_SECONDS: float = 300.0


static func version_of(data: Dictionary) -> int:
	var found: Variant = data.get("version", 0)
	return int(found) if found is int or found is float else 0


static func migrate(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	while version_of(result) < VERSION:
		match version_of(result):
			_:
				result["version"] = VERSION
	return result


static func save_to(path: String, data: Dictionary) -> bool:
	if path.is_empty() or not _finite_tree(data):
		return false
	var base_dir: String = _absolute(path).get_base_dir()
	if not base_dir.is_empty():
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(base_dir)
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			return false
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	if not FileAccess.file_exists(path):
		var pending: Variant = _read_json_dict(tmp_path)
		if pending is Dictionary:
			if version_of(pending) > VERSION or DirAccess.rename_absolute(_absolute(tmp_path), _absolute(path)) != OK:
				return false
	var current: Variant = _read_json_dict(path)
	if current is Dictionary and version_of(current) > VERSION:
		return false
	if not _write_checked(tmp_path, JSON.stringify(data, "", true, true)):
		return false
	var rotated: bool = false
	if FileAccess.file_exists(path):
		if current is Dictionary:
			if DirAccess.rename_absolute(_absolute(path), _absolute(bak_path)) != OK:
				DirAccess.remove_absolute(_absolute(tmp_path))
				return false
			rotated = true
		elif keep_copy(path, "damaged").is_empty():
			DirAccess.remove_absolute(_absolute(tmp_path))
			return false
	if DirAccess.rename_absolute(_absolute(tmp_path), _absolute(path)) != OK:
		if rotated and not FileAccess.file_exists(path):
			DirAccess.copy_absolute(_absolute(bak_path), _absolute(path))
		return false
	return true


static func load_from(path: String) -> Dictionary:
	return open(path)["data"]


static func open(path: String) -> Dictionary:
	var result: Dictionary = {"data": {}, "source": Source.NONE, "kept": PackedStringArray(), "safe": true, "path": ""}
	if path.is_empty():
		return result
	var candidates: Array[Array] = [[path, Source.MAIN]]
	if not FileAccess.file_exists(path):
		candidates.append([path + ".tmp", Source.BACKUP])
	candidates.append([path + ".bak", Source.BACKUP])
	for slot: String in snapshots(path):
		candidates.append([slot, Source.SNAPSHOT])
	var broken: bool = false
	for candidate: Array in candidates:
		var file_path: String = candidate[0]
		if not FileAccess.file_exists(file_path):
			continue
		var parsed: Variant = _read_json_dict(file_path)
		if parsed is Dictionary:
			result["data"] = parsed
			result["path"] = file_path
			result["source"] = Source.NEWER if version_of(parsed) > VERSION else candidate[1]
			return result
		if file_path.ends_with(".tmp"):
			continue
		broken = true
		var kept: String = keep_copy(file_path, "damaged")
		if kept.is_empty():
			result["safe"] = false
		else:
			(result["kept"] as PackedStringArray).append(kept)
	if broken:
		result["source"] = Source.LOST
	return result


static func keep_copy(path: String, tag: String) -> String:
	var digest: String = FileAccess.get_sha256(path)
	if digest.is_empty():
		return ""
	var target: String = "%s.%s-%s" % [path, tag, digest.left(12)]
	if FileAccess.file_exists(target) and FileAccess.get_sha256(target) == digest:
		return target
	if DirAccess.copy_absolute(_absolute(path), _absolute(target)) != OK:
		return ""
	return target if FileAccess.get_sha256(target) == digest else ""


static func snapshots(path: String) -> PackedStringArray:
	var found: Array[String] = []
	for i: int in SNAPSHOT_SLOTS:
		var slot: String = "%s.snap%d" % [path, i + 1]
		if FileAccess.file_exists(slot):
			found.append(slot)
	var limit: float = Time.get_unix_time_from_system() + SNAPSHOT_SECONDS
	found.sort_custom(func(a: String, b: String) -> bool:
		var early: bool = FileAccess.get_modified_time(a) > limit
		return not early if early != (FileAccess.get_modified_time(b) > limit) else _newer_file(a, b))
	return PackedStringArray(found)


static func _newer_file(a: String, b: String) -> bool:
	var first: int = FileAccess.get_modified_time(a)
	var second: int = FileAccess.get_modified_time(b)
	return first > second if first != second else _saved_at(a) > _saved_at(b)


static func _saved_at(path: String) -> float:
	var data: Variant = _read_json_dict(path)
	var stamp: Variant = (data as Dictionary).get("saved_at", 0.0) if data is Dictionary else 0.0
	return float(stamp) if stamp is int or stamp is float else 0.0


static func snapshot(path: String, interval: float = SNAPSHOT_SECONDS) -> bool:
	var kept: PackedStringArray = snapshots(path)
	var now: float = Time.get_unix_time_from_system()
	for recent: String in kept:
		if absf(now - FileAccess.get_modified_time(recent)) < interval and _read_json_dict(recent) is Dictionary:
			return false
	if not _read_json_dict(path) is Dictionary:
		return false
	var slot: String = kept[kept.size() - 1] if kept.size() >= SNAPSHOT_SLOTS else ""
	if slot.is_empty():
		for i: int in SNAPSHOT_SLOTS:
			slot = "%s.snap%d" % [path, i + 1]
			if not FileAccess.file_exists(slot):
				break
	if not _write_checked(slot + ".tmp", FileAccess.get_file_as_string(path)):
		return false
	return DirAccess.rename_absolute(_absolute(slot + ".tmp"), _absolute(slot)) == OK


static func _write_checked(path: String, payload: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote: bool = file.store_string(payload)
	file.flush()
	wrote = wrote and file.get_error() == OK
	file.close()
	if wrote and FileAccess.get_file_as_string(path) == payload and _read_json_dict(path) is Dictionary:
		return true
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(_absolute(path))
	return false


static func _absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path)


static func _finite_tree(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Array:
		for item: Variant in value:
			if not _finite_tree(item):
				return false
	elif value is Dictionary:
		for key: Variant in value:
			if not _finite_tree(value[key]):
				return false
	return true


static func _read_json_dict(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return null
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return null
	if not parser.data is Dictionary or parser.data.is_empty():
		return null
	var version: Variant = parser.data.get("version", 0)
	if not (version is int or version is float) or not is_finite(version) or version < 0 or floorf(version) != version:
		return null
	if version <= VERSION and not _finite_tree(parser.data):
		return null
	return parser.data


static func is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
