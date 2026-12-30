class_name StoryRegistry
extends RefCounted

const ROOT: String = "res://assets/stories/packs"
const SCHEMA: int = 1
const FACTS: Dictionary = {
	"visited": ["id"], "at_site": ["id"], "heard": ["id"], "time": ["phase"], "weather": ["kind"],
	"home_fish": ["count"], "pieces_near": ["at", "reach", "count"], "water_near": ["at"], "event": ["id"],
}
const EFFECTS: Dictionary = {
	"plants": ["plant", "at", "reach", "count"], "butterflies": ["at", "count"], "glimmer": ["at", "box", "count", "tint"],
}
const STORY_KEYS: Array[String] = ["id", "island", "title", "landmark", "kind", "culture", "text", "quote", "character", "note", "image"]
const VECTORS: Array[String] = ["at", "box"]
const COUNT_LIMIT: int = 96

var packs: Dictionary[String, Dictionary] = {}
var problems: Dictionary[String, String] = {}
var stories: Dictionary[String, Dictionary] = {}
var order: Array[String] = []
var events: Dictionary[String, Dictionary] = {}
var clues: Dictionary[String, Dictionary] = {}
var summary: Dictionary = {}


func load_from(roots: Array[String]) -> void:
	var found: Array[Dictionary] = []
	for root: String in roots:
		for folder: String in DirAccess.get_directories_at(root):
			var pack: Dictionary = _read_pack(root.path_join(folder))
			if pack["problem"] != "":
				_reject(root.path_join(folder), pack["problem"])
			else:
				found.append(pack)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [a["order"], a["id"]] < [b["order"], b["id"]])
	var waiting: Array[Dictionary] = found
	while not waiting.is_empty():
		var later: Array[Dictionary] = []
		for pack: Dictionary in waiting:
			var ready: bool = true
			for need: String in pack["needs"]:
				ready = ready and packs.has(need)
			if ready:
				_admit(pack)
			else:
				later.append(pack)
		if later.size() == waiting.size():
			for pack: Dictionary in later:
				_reject(pack["path"], "缺少可用的依賴，或依賴互相循環")
			break
		waiting = later


func _reject(path: String, why: String) -> void:
	problems[path] = why
	push_warning("story pack skipped: %s %s" % [path, why])


func _admit(pack: Dictionary) -> void:
	var clash: String = ""
	if packs.has(pack["id"]):
		clash = pack["id"]
	for row: Dictionary in pack["stories"]:
		clash = row["id"] if stories.has(row["id"]) else clash
	for row: Dictionary in pack["events"]:
		clash = row["event_id"] if events.has(row["event_id"]) else clash
	for row: Dictionary in pack["clues"]:
		clash = row["clue_id"] if clues.has(row["clue_id"]) else clash
	if clash != "":
		_reject(pack["path"], "識別碼重複：" + clash)
		return
	var allowed: Array = pack["needs"] + [pack["id"]]
	var own: Array = pack["provided"]
	var definitions: Dictionary = events.duplicate()
	for row: Dictionary in pack["events"]:
		definitions[row["event_id"]] = row
		for need: String in _event_needs((row["conditions"] as Array) + (row["discover"] as Array)):
			if need not in own and not (events.has(need) and events[need]["pack"] in allowed):
				_reject(pack["path"], "事件前置不存在：" + need)
				return
	for row: Dictionary in pack["events"]:
		if not row["effects"].is_empty() and _requires_hearing(row, definitions):
			_reject(pack["path"], "聆聽故事不可改變世界：" + str(row["event_id"]))
			return
	for row: Dictionary in pack["clues"]:
		for id: String in (row["events"] as Array) + _event_needs(row["known"]):
			if id not in own and not (events.has(id) and events[id]["pack"] in allowed):
				_reject(pack["path"], "線索指向不存在的事件：" + id)
				return
	packs[pack["id"]] = {"title": pack["title"], "version": pack["version"], "path": pack["path"]}
	for row: Dictionary in pack["stories"]:
		row["pack"] = pack["id"]
		stories[row["id"]] = row
		order.append(row["id"])
	for row: Dictionary in pack["events"]:
		row["pack"] = pack["id"]
		row["pack_version"] = pack["version"]
		events[row["event_id"]] = row
	for row: Dictionary in pack["clues"]:
		clues[row["clue_id"]] = row
	if summary.is_empty():
		summary = pack["summary"]


func _requires_hearing(event: Dictionary, definitions: Dictionary) -> bool:
	var queue: Array[Dictionary] = [event]
	var seen: Dictionary = {}
	while not queue.is_empty():
		var row: Dictionary = queue.pop_back()
		if seen.has(row["event_id"]):
			continue
		seen[row["event_id"]] = true
		for group: Array in row["conditions"]:
			for test: Dictionary in group:
				if test["fact"] == "heard":
					return true
				if test["fact"] == "event":
					queue.append(definitions[test["id"]])
	return false


func _event_needs(groups: Array) -> Array[String]:
	var needs: Array[String] = []
	for group: Array in groups:
		for test: Dictionary in group:
			if test["fact"] == "event":
				needs.append(str(test["id"]))
	return needs


func _read_pack(path: String) -> Dictionary:
	var pack: Dictionary = {"path": path, "problem": "", "stories": [], "events": [], "clues": [], "summary": {}}
	var manifest: Dictionary = _read(path.path_join("manifest.json"))
	if not manifest.get("pack_id") is String or manifest["pack_id"] == "":
		pack["problem"] = "manifest 缺少 pack_id"
		return pack
	if not SaveStore.is_number(manifest.get("schema_version")) or manifest["schema_version"] != SCHEMA:
		pack["problem"] = "不支援的 schema_version"
		return pack
	if not manifest.get("content_version") is String or not manifest.get("title") is String:
		pack["problem"] = "manifest 缺少版本或名稱"
		return pack
	pack["id"] = manifest["pack_id"]
	pack["title"] = manifest["title"]
	pack["version"] = manifest["content_version"]
	pack["order"] = int(manifest["order"]) if SaveStore.is_number(manifest.get("order")) else 100
	for key: String in ["dependencies", "provided_event_ids"]:
		var names: Variant = manifest.get(key, [])
		if not _ids(names):
			pack["problem"] = "manifest 的 %s 格式錯誤" % key
			return pack
	pack["needs"] = manifest.get("dependencies", [])
	pack["provided"] = manifest.get("provided_event_ids", [])
	for part: String in ["stories", "events", "clues"]:
		var file: String = path.path_join(part + ".json")
		if not FileAccess.file_exists(file):
			continue
		var data: Dictionary = _read(file)
		if not data.get(part) is Array or not (data[part] as Array).all(func(row: Variant) -> bool: return row is Dictionary):
			pack["problem"] = part + ".json 無法讀取"
			return pack
		pack[part] = data[part]
		if data.get("summary") is Dictionary:
			pack["summary"] = data["summary"]
	pack["problem"] = _check_pack(pack)
	return pack


func _check_pack(pack: Dictionary) -> String:
	var seen: Dictionary = {}
	for row: Dictionary in pack["stories"]:
		for key: String in STORY_KEYS:
			if not row.get(key) is String:
				return "故事缺少欄位：" + key
		if row["id"] == "" or row["text"] == "" or not StorySystem.ISLANDS.has(row["island"]):
			return "故事內容不完整：" + str(row["id"])
		if row.has("stone") and not _stone(row["stone"]):
			return "故事石位置錯誤：" + str(row["id"])
		if seen.has(row["id"]):
			return "識別碼重複：" + str(row["id"])
		seen[row["id"]] = true
	var parts: Variant = (pack["summary"] as Dictionary).get("sections", [])
	if not pack["summary"].is_empty():
		if not pack["summary"].get("title") is String or not pack["summary"].get("theme") is String or not parts is Array:
			return "摘要格式錯誤"
		for part: Variant in parts:
			if not part is Dictionary or not part.get("title") is String or not part.get("text") is String or not _ids(part.get("requires")):
				return "摘要格式錯誤"
	var made: Array[String] = []
	var effect_ids: Dictionary = {}
	for row: Dictionary in pack["events"]:
		var why: String = _check_event(row, effect_ids)
		if why != "":
			return why
		if row["event_id"] in made:
			return "識別碼重複：" + str(row["event_id"])
		made.append(row["event_id"])
	var listed: Array = (pack["provided"] as Array).duplicate()
	listed.sort()
	var sorted_ids: Array = Array(made)
	sorted_ids.sort()
	if listed != sorted_ids:
		return "provided_event_ids 與事件不一致"
	if _loops(pack["events"]):
		return "事件前置互相循環"
	for row: Dictionary in pack["clues"]:
		if not row.get("clue_id") is String or not row.get("text") is String or not _ids(row.get("events")) or (row["events"] as Array).is_empty() or not _groups(row.get("known")):
			return "線索格式錯誤"
		if seen.has(row["clue_id"]):
			return "識別碼重複：" + str(row["clue_id"])
		seen[row["clue_id"]] = true
	return ""


func _check_event(row: Dictionary, effect_ids: Dictionary) -> String:
	if not row.get("event_id") is String or row["event_id"] == "" or not row.get("region") is String or not row.get("note") is String:
		return "事件缺少欄位"
	var id: String = row["event_id"]
	if not _positive_integer(row.get("version")):
		return "事件版本錯誤：" + id
	if not _groups(row.get("conditions")) or (row["conditions"] as Array).is_empty():
		return "條件格式錯誤：" + id
	if not row.has("discover"):
		row["discover"] = []
	if not _groups(row["discover"]):
		return "發現條件格式錯誤：" + id
	if not row.get("effects") is Array:
		return "效果格式錯誤：" + id
	for effect: Variant in row["effects"]:
		if not effect is Dictionary or not effect.get("effect_id") is String or effect["effect_id"] == "" or not EFFECTS.has(effect.get("kind")):
			return "未知的效果：" + id
		if effect_ids.has(id + "/" + str(effect["effect_id"])):
			return "效果識別碼重複：" + id
		effect_ids[id + "/" + str(effect["effect_id"])] = true
		if not _fields(effect, EFFECTS[effect["kind"]]) or effect["count"] > COUNT_LIMIT:
			return "效果欄位錯誤：" + id
		if effect["kind"] == "glimmer" and not Color.html_is_valid(effect["tint"]):
			return "微光顏色錯誤：" + id
	return ""


func _loops(rows: Array) -> bool:
	var needs: Dictionary = {}
	for row: Dictionary in rows:
		needs[row["event_id"]] = _event_needs((row["conditions"] as Array) + (row["discover"] as Array))
	while not needs.is_empty():
		var free: Array = needs.keys().filter(func(id: String) -> bool: return (needs[id] as Array).all(func(need: String) -> bool: return not needs.has(need)))
		if free.is_empty():
			return true
		for id: String in free:
			needs.erase(id)
	return false


func _groups(value: Variant) -> bool:
	if not value is Array:
		return false
	for group: Variant in value:
		if not group is Array or (group as Array).is_empty():
			return false
		for test: Variant in group:
			if not test is Dictionary or not FACTS.has(test.get("fact")) or not _fields(test, FACTS[test["fact"]]):
				return false
	return true


func _fields(row: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		var value: Variant = row.get(key)
		if key in VECTORS:
			if not _vector(value):
				return false
		elif key == "count":
			if not _positive_integer(value):
				return false
		elif key == "reach":
			if not SaveStore.is_number(value) or float(value) <= 0.0:
				return false
		elif not value is String or value == "":
			return false
	return true


func _stone(value: Variant) -> bool:
	return value is Dictionary and _vector(value.get("at")) and SaveStore.is_number(value.get("yaw"))


static func _ids(value: Variant) -> bool:
	return value is Array and (value as Array).all(func(id: Variant) -> bool: return id is String and id != "")


static func _positive_integer(value: Variant) -> bool:
	return SaveStore.is_number(value) and float(value) > 0.0 and float(value) == floorf(float(value))


static func _vector(value: Variant) -> bool:
	return value is Array and value.size() == 3 and (value as Array).all(func(part: Variant) -> bool: return SaveStore.is_number(part))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data
