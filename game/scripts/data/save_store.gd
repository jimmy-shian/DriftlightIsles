class_name SaveStore
extends RefCounted

enum Source { NONE, MAIN, BACKUP, SNAPSHOT, LOST, NEWER }

const DEFAULT_PATH: String = "user://driftlight_save.json"
const VERSION: int = 1
const SNAPSHOT_SLOTS: int = 3
const SNAPSHOT_SECONDS: float = 300.0
const PACK_MARK: String = "DLB1"
const PACK_HEAD: int = 40
const PACK_FROM: int = 4096
const PACK_LIMIT: int = 128 * 1024 * 1024

static var _known: Dictionary = {}
static var _gate := Mutex.new()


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
	if path.is_empty() or not _valid(data) or not _finite_tree(data):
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
	var sound: bool = _trusted(path)
	if not sound:
		var current: Variant = _read_json_dict(path)
		if current is Dictionary and version_of(current) > VERSION:
			return false
		sound = current is Dictionary
	if not _write_checked(tmp_path, JSON.stringify(data, "", true, true)):
		return false
	var rotated: bool = false
	if FileAccess.file_exists(path):
		if sound:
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
	_trust(path)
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
		if absf(now - FileAccess.get_modified_time(recent)) < interval and _readable(recent):
			return false
	if not _readable(path):
		return false
	var slot: String = kept[kept.size() - 1] if kept.size() >= SNAPSHOT_SLOTS else ""
	if slot.is_empty():
		for i: int in SNAPSHOT_SLOTS:
			slot = "%s.snap%d" % [path, i + 1]
			if not FileAccess.file_exists(slot):
				break
	if not _write_bytes(slot + ".tmp", FileAccess.get_file_as_bytes(path)):
		return false
	if DirAccess.rename_absolute(_absolute(slot + ".tmp"), _absolute(slot)) != OK:
		return false
	_trust(slot)
	return true


static func _trust(path: String) -> void:
	var mark: Array = [FileAccess.get_modified_time(path), FileAccess.get_size(path)]
	_gate.lock()
	_known[path] = mark
	_gate.unlock()


static func _trusted(path: String) -> bool:
	_gate.lock()
	var mark: Variant = _known.get(path)
	_gate.unlock()
	return mark is Array and FileAccess.file_exists(path) and mark == [FileAccess.get_modified_time(path), FileAccess.get_size(path)]


static func _readable(path: String) -> bool:
	if _trusted(path):
		return true
	if not _read_json_dict(path) is Dictionary:
		return false
	_trust(path)
	return true


static func _packed(payload: String) -> PackedByteArray:
	var parser := JSON.new()
	if parser.parse(payload) != OK:
		return PackedByteArray()
	var plain: PackedByteArray = payload.to_utf8_buffer()
	if plain.size() < PACK_FROM:
		return plain
	var raw: PackedByteArray = var_to_bytes(parser.data)
	if raw.size() > PACK_LIMIT:
		return plain
	var body: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var made: PackedByteArray = PACK_MARK.to_ascii_buffer()
	made.resize(8)
	made.encode_u32(4, raw.size())
	made.append_array(_digest(body))
	made.append_array(body)
	return made


static func _is_packed(bytes: PackedByteArray) -> bool:
	return bytes.size() > PACK_HEAD and bytes.slice(0, 4) == PACK_MARK.to_ascii_buffer()


static func _unpacked(bytes: PackedByteArray) -> Variant:
	var size: int = bytes.decode_u32(4)
	var body: PackedByteArray = bytes.slice(PACK_HEAD)
	if size > PACK_LIMIT or _digest(body) != bytes.slice(8, PACK_HEAD):
		return null
	return bytes_to_var(body.decompress(size, FileAccess.COMPRESSION_ZSTD))


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(bytes)
	return hasher.finish()


static func _write_checked(path: String, payload: String) -> bool:
	return _write_bytes(path, _packed(payload))


static func _write_bytes(path: String, payload: PackedByteArray) -> bool:
	if payload.is_empty():
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote: bool = file.store_buffer(payload)
	file.flush()
	wrote = wrote and file.get_error() == OK
	file.close()
	if wrote and FileAccess.get_file_as_bytes(path) == payload:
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
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if _is_packed(bytes):
		var made: Variant = _unpacked(bytes)
		return made if made is Dictionary and _valid(made) else null
	var text: String = bytes.get_string_from_utf8()
	if text.is_empty():
		return null
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return null
	if not parser.data is Dictionary or not _valid(parser.data):
		return null
	if version_of(parser.data) <= VERSION and not _finite_tree(parser.data):
		return null
	return parser.data


static func _valid(data: Dictionary) -> bool:
	var version: Variant = data.get("version", 0)
	return not data.is_empty() and is_number(version) and version >= 0 and floorf(version) == version


static func is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
