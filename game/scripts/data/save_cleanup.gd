class_name SaveCleanup
extends RefCounted

const DRAFT: String = "draft"
const BACKUP: String = "backup"
const BACKUP_TAGS: Array[String] = [".damaged-", ".before-import-", ".history-"]


static func scan(main: String) -> Dictionary:
	var found: Dictionary = {DRAFT: [], BACKUP: []}
	for path: String in WorldShelf.paths(main):
		if not SaveStore._read_json_dict(path) is Dictionary:
			continue
		var home: String = path.get_base_dir()
		for file_name: String in DirAccess.get_files_at(home):
			var kind: String = _kind(file_name, path.get_file())
			if kind.is_empty():
				continue
			var full: String = home.path_join(file_name)
			(found[kind] as Array).append({"path": full, "bytes": FileAccess.get_size(full), "sha": FileAccess.get_sha256(full)})
	return found


static func total(rows: Array) -> int:
	var bytes: int = 0
	for row: Dictionary in rows:
		bytes += int(row["bytes"])
	return bytes


static func clear(main: String, kind: String, agreed: Array) -> Dictionary:
	var allowed: Dictionary = {}
	for row: Dictionary in scan(main).get(kind, []):
		allowed[row["path"]] = row["sha"]
	var result: Dictionary = {"removed": 0, "bytes": 0, "kept": 0}
	for row: Dictionary in agreed:
		if allowed.get(row["path"], "") != row["sha"] or DirAccess.remove_absolute(ProjectSettings.globalize_path(row["path"])) != OK:
			result["kept"] += 1
			continue
		result["removed"] += 1
		result["bytes"] += int(row["bytes"])
	return result


static func _kind(file_name: String, owner: String) -> String:
	if not file_name.begins_with(owner + "."):
		return ""
	var tail: String = file_name.substr(owner.length())
	if tail == ".tmp" or tail in [".snap1.tmp", ".snap2.tmp", ".snap3.tmp"]:
		return DRAFT
	for tag: String in BACKUP_TAGS:
		if tail.contains(tag):
			return BACKUP
	var version := RegEx.create_from_string("^\\.v[0-9]+-[0-9a-f]{12}$")
	return BACKUP if version.search(tail) != null else ""
