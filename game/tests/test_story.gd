extends SceneTree

const SAVE: String = "user://test_story.json"
const SOURCE: String = "assets/stories/text/"
const CANON: String = "docs/Stage2/approved/WORLD_STORY_CANON_v1.0.md"
const BANNED: Array[String] = ["恐龍", "五行", "八卦", "化石", "中土", "東木", "北水", "南光", "西石"]
const COUNTS: Dictionary = {"home": 2, "forest": 9, "water": 12, "sky": 8, "cold": 4}

var _failures: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _player: Player


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	var old := FileAccess.open(SAVE, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 1, "build": [], "fish": {}, "hints": []}))
	old.close()
	await _open()
	_check("old save has nothing heard", _game.stories.heard_count() == 0)
	_texts()
	_places()
	await _reach()
	await _sites()
	await _panel()
	await _shows()
	var before: Dictionary = _game.stories.export_state()
	_check("save", _game.save())
	await _close()
	await _open()
	var after: Dictionary = _game.stories.export_state()
	var same: bool = true
	for key: String in before:
		var a: Array = before[key]
		var b: Array = after[key]
		a.sort()
		b.sort()
		same = same and a == b
	_check("restored", same and _game.stories.heard_count() == 35, [before, after])
	_check("restored stone looks heard", _game.stories.ruins.stones["story.mu_ling.leaves"]["halo"].get_shader_parameter("power") < 0.3)
	_game.stories.import_state({"heard": ["nope", 3], "sites": "x"})
	_check("bad data ignored", _game.stories.heard_count() == 0)
	await _close()
	_wipe()
	print("TEST_STORY ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _texts() -> void:
	var stories: StorySystem = _game.stories
	var base: String = ProjectSettings.globalize_path("res://").path_join("..").simplify_path() + "/"
	_check("35 stories", stories.order.size() == 35, stories.order.size())
	for island: String in COUNTS:
		_check("count " + island, stories.of_island(island).size() == COUNTS[island], stories.of_island(island).size())
	var expected: Dictionary = {}
	for memory: Dictionary in _read(base + SOURCE + "stage2_canon_memories.json")["memories"]:
		expected[memory["memory_id"]] = [memory["title"], memory["source_author_text"], memory["approved_quote"]]
	for pack: String in ["pack_driftlight_v02_chengguang_history.json", "pack_driftlight_v02_local_stories.json"]:
		for event: Dictionary in _read(base + SOURCE + pack)["events"]:
			expected[event["event_id"]] = [event["title"], event["full_text"], ""]
	var wrong: Array[String] = []
	var broken: Array[String] = []
	var bare: Array[String] = []
	var banned: Array[String] = []
	var tall: Array[String] = []
	for id: String in stories.order:
		var row: Dictionary = stories.story(id)
		if not expected.has(id) or [row["title"], row["text"], row["quote"]] != expected[id]:
			wrong.append(id)
		var pages: Array[String] = StoryPanel.paginate(row["text"])
		if "".join(PackedStringArray(pages)) != row["text"]:
			broken.append(id)
		for page: String in pages:
			if StoryPanel._tall(page) > StoryPanel.TEXT_SIZE.y:
				tall.append(id)
		var image: Texture2D = stories.picture(id)
		if image == null or image.get_width() < 900:
			bare.append(id)
		for word: String in BANNED:
			if word in JSON.stringify(row):
				banned.append(id)
	_check("text matches source", wrong.is_empty() and expected.size() == 35, wrong)
	_check("pages keep every character", broken.is_empty(), broken)
	_check("pages fit", tall.is_empty(), tall)
	_check("every story has a picture", bare.is_empty(), bare)
	_check("no banned words", banned.is_empty(), banned)
	var canon: String = _flat(FileAccess.get_file_as_string(base + CANON))
	for id: String in ["story.chen_shu.channel", "story.mu_ling.leaves", "story.lan_xu.clouds"]:
		_check("canon verbatim " + id, _flat(stories.story(id)["text"]) in canon and _flat(stories.story(id)["quote"]) in canon)
	var names: Array[String] = []
	for site: Dictionary in stories.ruins.sites:
		if site["title"] != "":
			names.append(site["title"])
	_check("twelve landmarks in canon", names.size() == 12 and names.all(func(title: String) -> bool: return "`%s`" % title in FileAccess.get_file_as_string(base + CANON)), names)


func _places() -> void:
	var ruins: Ruins = _game.stories.ruins
	var space: PhysicsDirectSpaceState3D = _scene.get_world_3d().direct_space_state
	_check("35 stones", ruins.stones.size() == 35 and _game.stories.order.all(func(id: String) -> bool: return ruins.stones.has(id)), ruins.stones.size())
	var floating: Array = []
	var wet: Array = []
	var roofed: Array = []
	var close: Array = []
	for id: String in ruins.stones:
		var at: Vector3 = ruins.stones[id]["at"]
		var skip: Array[RID] = [(ruins.stones[id]["node"] as StaticBody3D).get_rid()]
		var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 1.5, 1, skip)
		var hit: Dictionary = space.intersect_ray(down)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) > 0.12 or (hit["normal"] as Vector3).y < 0.85:
			floating.append([id, hit.get("position"), at])
		if WaterBody.find(self, at + Vector3.UP * 0.05) != null and at.y < WaterBody.find(self, at + Vector3.UP * 0.05).surface_y():
			wet.append(id)
		var up := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.UP * 40.0, 1, skip)
		if not space.intersect_ray(up).is_empty():
			roofed.append(id)
		for other: String in ruins.stones:
			if other < id and at.distance_to(ruins.stones[other]["at"]) < 3.0:
				close.append([id, other])
	_check("stones on ground", floating.is_empty(), floating)
	_check("stones dry", wet.is_empty(), wet)
	_check("stones under open sky", roofed.is_empty(), roofed)
	_check("stones apart", close.is_empty(), close)


func _reach() -> void:
	var stories: StorySystem = _game.stories
	var missed: Array = []
	for id: String in stories.order:
		var row: Dictionary = stories.ruins.stones[id]
		var way: Vector3 = Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, row["yaw"])
		var stood: bool = false
		for turn: float in [0.0, 0.9, -0.9, 1.8, -1.8, PI]:
			var from: Vector3 = row["at"] + way.rotated(Vector3.UP, turn) * 2.4
			_put(from + Vector3.UP * 1.4)
			await _steps(45)
			stories.scan()
			if _player.state == Player.State.GROUND and stories.near_id == id and stories.can_listen():
				stood = true
				break
		if not stood:
			missed.append([id, _player.global_position, row["at"], _player.state])
	_check("can stand beside all stones and listen", missed.is_empty(), missed)
	_put(_scene.world.point("spawn"))
	await _steps(20)
	stories.scan()
	_check("away from stones nothing to hear", stories.near_id == "" and not stories.can_listen())
	_check("standing near does not auto open", stories.heard_count() == 0)


func _sites() -> void:
	var stories: StorySystem = _game.stories
	var ruins: Ruins = stories.ruins
	var court: Dictionary = ruins.site("water_court")
	_put(court["at"] + Vector3(0.0, 6.0, 0.0))
	_check("flying over the lake does not count", not Ruins.holds(court, _player.global_position))
	var cave: Dictionary = ruins.site("cold_cave")
	_check("standing on the cave roof does not count", not Ruins.holds(cave, cave["at"] + Vector3(0.0, 9.5, -1.0)))
	_put(cave["at"] + Vector3(0.0, 1.2, 10.5))
	await _steps(30)
	for i: int in 420:
		var way: Vector3 = cave["at"] + Vector3(0.0, 0.0, -2.0) - _player.global_position
		way.y = 0.0
		if way.length() < 0.8:
			break
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		await physics_frame
	_player.intent.release_all()
	_check("walk into the cave", Ruins.holds(cave, _player.global_position), _player.global_position - (cave["at"] as Vector3))
	var up := PhysicsRayQueryParameters3D.create(_player.global_position + Vector3.UP, _player.global_position + Vector3.UP * 12.0, 1)
	_check("cave has a roof", not _scene.get_world_3d().direct_space_state.intersect_ray(up).is_empty())
	stories.scan()
	_check("cave recorded", "洞方不拜" in stories.landmarks("cold") and _game.discovery.known("site:cold_cave"), stories.landmarks("cold"))
	_check("unknown landmark hides its name", StorySystem.UNKNOWN in stories.landmarks("cold"), stories.landmarks("cold"))
	var through: Array = []
	for site: Dictionary in ruins.sites:
		if site["model"] == "" or site["id"] in ["water_court", "cold_trace", "cold_cave"]:
			continue
		_put(site["at"] + Vector3(0.0, 5.0, 0.0))
		await _steps(100)
		if _player.global_position.y < (site["at"] as Vector3).y - 1.2:
			through.append([site["id"], _player.global_position - (site["at"] as Vector3)])
	_check("ruins hold weight", through.is_empty(), through)


func _panel() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := StoryPanel.new()
	panel.setup(_game)
	layer.add_child(panel)
	await process_frame
	_check("panel starts closed", not panel.visible)
	panel.open()
	_check("overview hides unknown titles", panel.entries.all(func(entry: Button) -> bool: return not entry.visible or (entry.text.is_empty() and entry.accessibility_name == StorySystem.UNKNOWN and entry.icon == SoftTheme.glyph("lock_story") and entry.disabled)))
	for id: String in COUNTS:
		panel.show_island(id)
		_check("overview rows " + id, panel.entries.filter(func(entry: Button) -> bool: return entry.visible).size() == COUNTS[id])
	panel.show_island(StoryPanel.SUMMARY_TAB)
	_check("summary starts with the opening only", _game.stories.summary_parts().size() == 1)
	panel.close()
	_check("closes", not panel.visible and is_equal_approx(Engine.time_scale, 1.0))
	for id: String in _game.stories.order:
		panel.open_story(id)
		if not panel.visible or panel.picture.texture == null or panel.body.text == "":
			_check("open " + id, false)
		panel.turn(9)
		if panel.page != panel.pages.size() - 1:
			_check("last page " + id, false)
	await process_frame
	_check("panel fits 1280x720", panel.get_combined_minimum_size().x <= 1240.0 and panel.get_combined_minimum_size().y <= 700.0, panel.get_combined_minimum_size())
	panel.close_button.pressed.emit()
	_check("close at any page", not panel.visible)
	_check("all heard", _game.stories.heard_count() == 35)
	panel.open()
	panel.show_island("sky")
	_check("heard titles listed", panel.entries[0].text == "雲沒有答應每天同一個模樣" and not panel.entries[0].disabled, panel.entries[0].text)
	panel.entries[0].pressed.emit()
	_check("reread from overview", panel.current == "story.lan_xu.clouds" and panel.reader.visible)
	_check("no show away from the place", not panel.show_button.visible)
	_check("summary complete", _game.stories.summary_parts().size() == 7)
	panel.close()
	layer.queue_free()


func _shows() -> void:
	var stories: StorySystem = _game.stories
	_check("five shows", stories.ruins.shows.size() == 5)
	for id: String in stories.ruins.shows:
		var row: Dictionary = stories.ruins.stones[id]
		_put(row["at"] + Vector3(0.0, 0.8, 2.0).rotated(Vector3.UP, row["yaw"]))
		await _steps(50)
		stories.scan()
		_check(id + " not automatic", stories.performance == null)
		var before: String = _world_state()
		var nodes: int = stories.get_child_count()
		var started: bool = stories.play_show(id)
		_check(id + " starts", started and stories.presentation_seen(id), stories.near_id)
		await _steps(40)
		stories.stop_show()
		for i: int in 400:
			if stories.performance == null:
				break
			await physics_frame
		await process_frame
		_check(id + " leaves the world unchanged", stories.performance == null and stories.get_child_count() == nodes and _world_state() == before)


func _world_state() -> String:
	return JSON.stringify([_game.build.export_state(), _game.fishing.bag, _game.inventory.export_state(), _game.gather.export_state(), _game.sky.time_choice if _game.sky != null else "", _game.sky.weather_choice if _game.sky != null else "", _scene.get_node("Sun").light_energy])


func _flat(text: String) -> String:
	return text.replace("\r", "").replace("\n", "").replace(" ", "")


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	while not _scene.is_node_ready():
		await process_frame
	_game = _scene.gameplay
	_player = _scene.player
	if not _game.stories.ruins.is_settled:
		await _game.stories.ruins.settled
	await _steps(5)


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _put(at: Vector3) -> void:
	_player.intent.release_all()
	_player.velocity = Vector3.ZERO
	_player._set_state(Player.State.GROUND)
	_player.global_position = at


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail if not passed else "")
	if not passed:
		_failures += 1


func _wipe() -> void:
	for path: String in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
