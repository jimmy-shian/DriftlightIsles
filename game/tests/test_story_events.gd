extends SceneTree

const SAVE: String = "user://test_story_events.json"
const PACKS: String = "user://test_story_packs"
const REAL: Array[String] = ["restore.home.pond", "restore.forest.stream", "restore.water.shore", "restore.sky.terrace", "restore.cold.pool"]

var _failures: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _commits: Array[String] = []
var _both: Array[String] = [StoryRegistry.ROOT, PACKS]
var _only: Array[String] = [StoryRegistry.ROOT]


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 120000:
		print("TEST_STORY_EVENTS FAILED 等待場景逾時")
		quit(1)
	return false


func _run() -> void:
	_wipe()
	_packs()
	_isolation()
	StorySystem.pack_roots = _both
	_write(SAVE, {"version": 1, "build": [], "fish": {}, "hints": [], "stories": {"heard": ["story.mu_ling.leaves", "story.gone.one"], "presented": [], "sites": []}})
	await _open()
	var events: StoryEvents = _game.stories.events
	_check("舊存檔聽過的紀錄保留", _game.stories.heard("story.mu_ling.leaves") and _game.stories.heard_count() == 1)
	_check("壞包不影響 35 篇故事", _game.stories.order.size() == 35, _game.stories.order.size())
	for id: String in _game.stories.order:
		_game.stories.mark_heard(id)
	await _steps(60)
	_check("只聽故事不會讓世界復甦", REAL.all(func(id: String) -> bool: return not events.completed(id)))
	await _regions(events)
	_game.discovery.add("t:c", "測試丙", "洞穴")
	await _steps(60)
	_check("先完成丙", events.completed("t.c") and events.effects_of("t.c") == ["glow"], events.export_state())
	_check("甲乙保持原狀", not events.found("t.a") and not events.completed("t.b"))
	_check("需要丙的事件承認丙", events.completed("t.after") and not events.completed("t.a"))
	_game.discovery.add("t:a", "測試甲", "洞穴")
	await _steps(60)
	_check("之後甲獨立完成", events.completed("t.a") and not events.completed("t.b"))
	var guarded: Array[Node] = get_nodes_in_group(Ruins.KEEPOUT)
	_check("古蹟與故事石禁挖", guarded.size() == 35 + _game.stories.ruins.sites.filter(func(site: Dictionary) -> bool: return site["model"] != "").size() and guarded.all(func(node: Node) -> bool: return float(node.get_meta("keepout_radius")) >= 5.0), guarded.size())
	await _homes()
	events.evaluate()
	events.touch_all()
	events.evaluate()
	events.commit_pending()
	var once: Dictionary = {}
	for name: String in _commits:
		once[name] = int(once.get(name, 0)) + 1
	_check("每個效果只提交一次", once.values().all(func(count: int) -> bool: return count == 1) and once.size() == _commits.size(), once)
	var before: Dictionary = events.export_state()
	_check("存檔", _game.save())
	await _close()
	for round_index: int in 2:
		await _open()
		await _steps(120)
		events = _game.stories.events
		_check("重讀 %d 不重發效果" % round_index, _commits.is_empty(), _commits)
		_check("重讀 %d 紀錄相同" % round_index, _same(events.export_state(), before))
		_check("重讀 %d 仍看得到復甦" % round_index, REAL.all(_all_shown), REAL.filter(func(id: String) -> bool: return not _all_shown(id)))
		_check("重讀 %d 族群容量不疊加" % round_index, _roomier("wetland") and _game.life.ecology.rows().all(func(row: Dictionary) -> bool: return row["water"] or float(row["capacity"]) <= maxf(_game.life.ecology._bases[row["id"]] * Ecology.BLOOM, _game.life.ecology._bases[row["id"]] + 1.0) + 0.001))
		_check("重讀 %d 再存" % round_index, _game.save())
		await _close()
	StorySystem.pack_roots = _only
	await _open()
	await _steps(40)
	_check("缺包時事件不載入", not _game.stories.registry.events.has("t.c"))
	_check("缺包時保留進度", _game.stories.events.export_state().has("t.c"))
	_check("缺包時存檔", _game.save())
	await _close()
	StorySystem.pack_roots = []
	await _open()
	var stories: StorySystem = _game.stories
	_check("缺包時族群容量回到原值", _game.life.ecology.bloomed().is_empty() and not _roomier("wetland"))
	_check("全部缺包時沒有空的故事石或演出", stories.ruins.stones.is_empty() and stories.ruins.shows.is_empty())
	_game.hud._story.show_island(StoryPanel.SUMMARY_TAB)
	_check("缺少摘要時仍可開啟回顧", not _game.hud._story.title.text.is_empty() and stories.summary_parts().is_empty())
	_check("全部缺包時重存保留事件與聆聽紀錄", _game.save() and stories.heard("story.mu_ling.leaves") and _same(stories.events.export_state(), before))
	await _close()
	StorySystem.pack_roots = _both
	await _open()
	await _steps(60)
	_check("補回後進度仍在", _game.stories.events.completed("t.c") and _game.stories.events.completed("t.a") and _commits.is_empty(), _commits)
	_check("補回後還原聆聽紀錄與所有故事石", _game.stories.heard_count() == 35 and _game.stories.ruins.stones.size() == 35)
	_check("不認得的聆聽紀錄保留", "story.gone.one" in _game.stories.export_state()["heard"])
	_game.stories.events.import_state({"t.c": {"status": "done", "version": [], "effects": []}})
	_game.stories.events.commit_pending()
	_check("事件版本無法讀取時保留資料，不重發效果", _commits.is_empty() and _game.stories.events.export_state()["t.c"]["version"] == [])
	_game.stories.events.import_state({"t.c": 5, "t.a": {"status": "done", "effects": "x"}})
	_game.stories.events.import_state("bad")
	_check("壞紀錄不崩潰", not _game.stories.events.completed("t.c"))
	await _close()
	StorySystem.pack_roots = _only
	_wipe()
	print("TEST_STORY_EVENTS ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _summary_icons() -> Array:
	var page: StoryPanel = _game.hud._story
	page.show_island(StoryPanel.SUMMARY_TAB)
	return page._changes.find_children("*", "TextureRect", true, false).map(func(mark: TextureRect) -> Texture2D: return mark.texture)


func _regions(events: StoryEvents) -> void:
	_check("只有聆聽紀錄時沒有復甦圖示", _summary_icons().is_empty())
	_game.discovery.add("site:forest_stream", "溪哩糊塗", "古蹟")
	await _steps(60)
	_check("只到一處是發現，不是完成", events.found("restore.forest.stream") and not events.completed("restore.forest.stream"))
	_check("線索不含未發現的名稱", events.known_clues("forest").size() == 1 and "樹不樹很神" not in events.known_clues("forest")[0], events.known_clues("forest"))
	_check("線索圖示只跟著已知線索", _summary_icons() == [SoftTheme.glyph("story_clue")])
	_game.discovery.add("site:forest_tree", "樹不樹很神", "古蹟")
	await _steps(60)
	_check("森林先復甦，其他區不受影響", events.completed("restore.forest.stream") and not events.completed("restore.cold.pool") and not events.completed("restore.home.pond"))
	_check("復甦後事件圖示取代線索", _summary_icons() == [SoftTheme.glyph("story_event")])
	_check("只有復甦的區域提高族群容量", _game.life.ecology.bloomed() == ["forest"] and _roomier("home_isle") and not _roomier("coldland") and not _roomier("caveland"), _game.life.ecology.bloomed())
	for id: String in ["site:cold_cave", "site:cold_pool", "site:water_court", "site:sky_terrace", "site:sky_cliff"]:
		_game.discovery.add(id, id, "古蹟")
	_game.fishing.bag["fish_0"] = 1
	_check("放養普通魚符合復甦條件", _game.fishing.stock_home("fish_0") and events.facts.holds({"fact": "home_fish", "count": 1}))
	var fish: String = _game.life.name_fish("fish_0", "小溪", true)
	_check("家園魚命名後仍符合復甦條件，數量只算一次", fish != "" and _game.fishing.home_count("fish_0") == 0 and events.facts.holds({"fact": "home_fish", "count": 1}) and not events.facts.holds({"fact": "home_fish", "count": 2}))
	await _steps(120)
	for id: String in REAL:
		_check(id + " 完成並提交全部效果", events.completed(id) and events.pending(id).is_empty() and _all_shown(id), [events.export_state().get(id), events.pending(id)])
		for effect: Dictionary in _game.stories.registry.events[id]["effects"]:
			if effect["kind"] == "plants":
				var grown: int = _game.stories.restoration.visible_plants(id, effect["effect_id"])
				_check("%s %s 種得下 %d／%d" % [id, effect["effect_id"], grown, int(effect["count"])], grown * 2 >= int(effect["count"]))
	_check("復甦不回填已命名的普通魚", _game.fishing.home_count("fish_0") == 0 and _game.life.home_fish_count() == 1)


func _roomier(isle: String) -> bool:
	var ecology: Ecology = _game.life.ecology
	var rows: Array = ecology.rows().filter(func(row: Dictionary) -> bool: return not row["water"] and PopulationModel.isle_of(row["id"]) == isle)
	return not rows.is_empty() and rows.all(func(row: Dictionary) -> bool: return float(row["capacity"]) > ecology._bases[row["id"]])


func _homes() -> void:
	var restoration: Restoration = _game.stories.restoration
	var row: Array = restoration.plots["restore.home.pond/flowers"]["rows"][6]
	var before: int = restoration.visible_plants("restore.home.pond", "flowers")
	_game.build.import_state([{"id": "floor_wood", "x": row[0], "y": float(row[1]) + 0.05, "z": row[2], "turn": 0, "group": 1}])
	_game.build.changed.emit()
	await _steps(60)
	var covered: int = restoration.visible_plants("restore.home.pond", "flowers")
	_check("建物蓋上後花讓開，建物保留", covered < before and _game.build.export_state().size() == 1, [before, covered])
	_game.build.import_state([])
	_game.build.changed.emit()
	await _steps(60)
	_check("拆除後花回來", restoration.visible_plants("restore.home.pond", "flowers") == before, restoration.visible_plants("restore.home.pond", "flowers"))


func _all_shown(id: String) -> bool:
	return (_game.stories.registry.events[id]["effects"] as Array).all(func(effect: Dictionary) -> bool: return _game.stories.restoration.shown(id, effect["effect_id"]))


func _same(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(JSON.parse_string(JSON.stringify(a, "", true)), "", true) == JSON.stringify(JSON.parse_string(JSON.stringify(b, "", true)), "", true)


func _isolation() -> void:
	var made := StoryRegistry.new()
	made.load_from(_both)
	_check("好的包載入", made.packs.has("t_good") and made.packs.has("t_needs"), made.packs.keys())
	_check("內建四包都通過驗證", made.packs.has("driftlight_canon") and made.packs.has("driftlight_v02_history") and made.packs.has("driftlight_v02_local") and made.packs.has("driftlight_restoration"), made.problems)
	var invalid: Array[String] = ["bad_json", "bad_schema", "bad_effect", "bad_heard", "bad_indirect", "bad_external", "bad_loop", "bad_need", "bad_twin", "bad_list", "bad_count", "bad_summary", "bad_clue"]
	for folder: String in invalid:
		_check("隔離 " + folder, made.problems.has(PACKS.path_join(folder)), made.problems.keys())
	_check("只隔離壞包", made.problems.size() == invalid.size() and made.events.has("t.memory"), made.problems)


func _event(id: String, conditions: Array, effects: Array = []) -> Dictionary:
	return {"event_id": id, "region": "home", "version": 1, "note": "測試", "discover": [], "conditions": conditions, "effects": effects}


func _pack(folder: String, events: Array, change: Dictionary = {}) -> void:
	var manifest: Dictionary = {"pack_id": folder, "schema_version": 1, "content_version": "1.0.0", "title": folder, "order": 90, "dependencies": [], "provided_event_ids": events.map(func(row: Dictionary) -> String: return row["event_id"])}
	manifest.merge(change, true)
	_write(PACKS.path_join(folder) + "/manifest.json", manifest)
	_write(PACKS.path_join(folder) + "/events.json", {"events": events})


func _packs() -> void:
	var glow: Dictionary = {"effect_id": "glow", "kind": "glimmer", "at": [20.0, 5.0, 20.0], "box": [1.0, 1.0, 1.0], "count": 8, "tint": "ffe2a4"}
	_pack("t_good", [
		_event("t.a", [[{"fact": "visited", "id": "t:a"}]]), _event("t.b", [[{"fact": "visited", "id": "t:b"}]]),
		_event("t.c", [[{"fact": "visited", "id": "t:c"}], [{"fact": "pieces_near", "at": [900.0, 0.0, 0.0], "reach": 2.0, "count": 1}]], [glow]),
	])
	_pack("t_needs", [_event("t.after", [[{"fact": "event", "id": "t.c"}]])], {"dependencies": ["t_good"]})
	_pack("bad_schema", [_event("x.schema", [[{"fact": "visited", "id": "x"}]])], {"schema_version": 99})
	_pack("bad_effect", [_event("x.effect", [[{"fact": "visited", "id": "x"}]], [{"effect_id": "e", "kind": "explode"}])])
	_pack("bad_heard", [_event("x.heard", [[{"fact": "heard", "id": "x"}]], [glow])])
	_pack("bad_indirect", [
		_event("x.echo", [[{"fact": "event", "id": "x.heard"}]], [glow]),
		_event("x.heard", [[{"fact": "heard", "id": "story.mu_ling.leaves"}]]),
	])
	_pack("memory", [_event("t.memory", [[{"fact": "heard", "id": "story.gone.two"}]])])
	_pack("bad_external", [_event("x.echo", [[{"fact": "event", "id": "t.memory"}]], [glow])], {"dependencies": ["memory"]})
	_pack("bad_count", [_event("x.count", [[{"fact": "home_fish", "count": 0.5}]], [glow])])
	_pack("bad_summary", [])
	_write(PACKS + "/bad_summary/stories.json", {"stories": [], "summary": {"title": "測試", "theme": "", "sections": [{"title": "", "text": "", "requires": [7]}]}})
	_pack("bad_clue", [])
	_write(PACKS + "/bad_clue/clues.json", {"clues": [{"clue_id": "bad", "text": "測試", "known": [[{"fact": "event", "id": "missing"}]], "events": ["t.c"]}]})
	_pack("bad_loop", [_event("x.one", [[{"fact": "event", "id": "x.two"}]]), _event("x.two", [[{"fact": "event", "id": "x.one"}]])])
	_pack("bad_need", [_event("x.need", [[{"fact": "visited", "id": "x"}]])], {"dependencies": ["nowhere"]})
	_pack("bad_twin", [_event("t.a", [[{"fact": "visited", "id": "x"}]])], {"order": 95})
	_pack("bad_list", [_event("x.list", [[{"fact": "visited", "id": "x"}]])], {"provided_event_ids": []})
	_pack("bad_json", [])
	var file := FileAccess.open(PACKS + "/bad_json/events.json", FileAccess.WRITE)
	file.store_string("{oops")
	file.close()


func _write(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _open() -> void:
	_commits.clear()
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	while not _scene.is_node_ready():
		await process_frame
	_game = _scene.gameplay
	_game.stories.events.effect_committed.connect(func(event: String, effect: String) -> void: _commits.append(event + "/" + effect))
	if not _game.stories.ruins.is_settled:
		await _game.stories.ruins.settled
	await _steps(20)


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail if not passed else "")
	if not passed:
		_failures += 1


func _wipe() -> void:
	for path: String in [SAVE, SAVE + ".bak", SAVE + ".tmp"] + Array(SaveStore.snapshots(SAVE)):
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
