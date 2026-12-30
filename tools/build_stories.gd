extends SceneTree

const SOURCE: String = "assets/stories/"
const TARGET: String = "res://assets/stories/"
const PACKS: Array[String] = ["pack_driftlight_v02_chengguang_history.json", "pack_driftlight_v02_local_stories.json"]
const ISLANDS: Array[String] = ["home", "forest", "water", "sky", "cold"]
const LANDMARKS: Dictionary = {"poi.forest.stream": "溪哩糊塗", "poi.water.carved_stone": "水落石出", "poi.forest.great_tree": "樹不樹很神", "poi.sky.observatory": "雲來是你", "poi.cold.ancient_trace": ""}
const MAX_WIDTH: int = 960


func _initialize() -> void:
	var base: String = ProjectSettings.globalize_path("res://").path_join("..").simplify_path().path_join(SOURCE)
	var canon: Dictionary = _read(base + "text/stage2_canon_memories.json")
	var rows: Array[Dictionary] = []
	for memory: Dictionary in canon["memories"]:
		rows.append({
			"id": memory["memory_id"], "island": memory["island_id"], "title": memory["title"], "landmark": LANDMARKS[memory["poi_id"]],
			"kind": "", "culture": "", "text": memory["source_author_text"], "quote": memory["approved_quote"], "character": memory["character_name"],
			"note": memory["cultural_note"], "image": "d017_" + str(memory["memory_id"]).trim_prefix("story.").replace(".", "_"),
		})
	for pack: String in PACKS:
		for event: Dictionary in _read(base + "text/" + pack)["events"]:
			var named: bool = event["landmark_id"] != ""
			rows.append({
				"id": event["event_id"], "island": event["island_id"], "title": event["title"], "landmark": event["landmark_name"] if named else "",
				"kind": event["category"], "culture": event["culture_name"], "text": event["full_text"], "quote": "", "character": "",
				"note": event["narrator_line"], "image": str(event["illustration_path"]).get_file().get_basename(),
			})
	var ordered: Array[Dictionary] = []
	for island: String in ISLANDS:
		for row: Dictionary in rows:
			if row["island"] == island:
				ordered.append(row)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	for row: Dictionary in ordered:
		var source_png: String = _find_illustration(base + "illustrations/", str(row["image"]))
		var image := Image.load_from_file(source_png)
		if image.get_width() > MAX_WIDTH:
			image.resize(MAX_WIDTH, roundi(float(image.get_height()) * MAX_WIDTH / image.get_width()), Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		image.save_webp(TARGET + str(row["image"]) + ".webp", true, 0.86)
	_write_pack("driftlight_canon", ordered.filter(func(row: Dictionary) -> bool: return not str(row["id"]).begins_with("story.v02")), canon["world_summary"])
	_write_pack("driftlight_v02_history", ordered.filter(func(row: Dictionary) -> bool: return ".history." in str(row["id"])))
	_write_pack("driftlight_v02_local", ordered.filter(func(row: Dictionary) -> bool: return ".local." in str(row["id"]) or ".present." in str(row["id"])))
	print("STORIES ", ordered.size())
	quit()


func _write_pack(id: String, rows: Array, summary: Dictionary = {}) -> void:
	var data: Dictionary = {"stories": rows}
	if not summary.is_empty():
		data["summary"] = summary
	var file := FileAccess.open(TARGET + "packs/%s/stories.json" % id, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t", false) + "\n")
	file.close()


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _find_illustration(folder: String, id: String) -> String:
	var direct: String = folder + id + ".png"
	if FileAccess.file_exists(direct):
		return direct
	var root := DirAccess.open(folder)
	if root == null:
		return direct
	for sub: String in root.get_directories():
		var inside := DirAccess.open(folder + sub)
		if inside == null:
			continue
		for file_name: String in inside.get_files():
			if file_name.begins_with(id + "_") and file_name.ends_with(".png"):
				return folder + sub + "/" + file_name
	return direct
