extends SceneTree

const DIR: String = "user://test_save_fuzz"
const SAVE: String = DIR + "/world.json"
const WRONG: Array = [null, "x", -1, 1e300, [], {}, true]
const LISTED: int = 2
const MOVES: Array[String] = ["/saved_at", "/sky/", "/player/y ", "/life/clock", "/life/ecology/rows/", "/life/garden/plants/0/age", "/life/garden/plants/1/age", "/life/power/", "/story_events/", "/islands/islands/0/water/", "/islands/islands/1/drift/", "/islands/islands/1/place/", "/islands/riders/0/place/1"]


class Ear:
	extends Logger
	var heard: PackedStringArray = []


	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind != Logger.ERROR_TYPE_SCRIPT:
			return
		var at: String = "%s:%d" % [file.get_file(), line]
		for trace: ScriptBacktrace in _traces:
			if trace.get_frame_count() > 0:
				at = "%s:%d" % [trace.get_frame_file(0).get_file(), trace.get_frame_line(0)]
				break
		heard.append("%s %s %s" % [at, code, rationale])


var _failures: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _ear := Ear.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe()
	await _open()
	await _fill()
	_check("存檔成功", _game.save())
	var first: Dictionary = SaveStore.load_from(SAVE)
	_check("匯出格式接受這份存檔", SaveTransfer._shape_ok(first))
	await _close()
	OS.add_logger(_ear)
	await _open()
	_check("讀檔沒有錯誤", _ear.heard.is_empty(), _ear.heard)
	_game.save()
	var second: Dictionary = SaveStore.load_from(SAVE)
	var changed: Array[String] = []
	_differ(first, second, "", changed)
	changed = changed.filter(func(line: String) -> bool: return not MOVES.any(func(part: String) -> bool: return line.begins_with(part)))
	_check("讀檔再存檔內容一致", changed.is_empty(), changed)
	_ear.heard.clear()
	_scene.process_mode = Node.PROCESS_MODE_DISABLED
	var told: Dictionary = {}
	var tried: int = 0
	var blocks: Dictionary = {}
	for node: Node in _game._blocks():
		blocks[node.save_key()] = node
	for key: String in first:
		if key in ["version", "saved_at", "world_id", "story_packs"]:
			continue
		var spots: Array[Array] = [[]]
		_walk(first[key], [], spots)
		for spot: Array in spots:
			for wrong: Variant in WRONG + ["erase"]:
				var data: Dictionary = {key: (first[key].duplicate(true) if first[key] is Dictionary or first[key] is Array else first[key])}
				_spoil(data, [key] + spot, wrong)
				tried += 1
				_ear.heard.clear()
				var made: Dictionary = {"version": 1, "build": [], "player": {}}
				if blocks.has(key):
					blocks[key].import_state(data.get(key))
					made[key] = blocks[key].export_state()
				else:
					_game._restore_core(data)
					made.merge(SaveKeep.merged(_game._core_state(), _game._kept), true)
				var fault: String = ""
				if key == "build" and not spot.is_empty() and made["build"].size() < first["build"].size() - 1:
					fault = "LOST build"
				elif not SaveStore._finite_tree(made) or not _scene.player.global_position.is_finite():
					fault = "ENDLESS " + key
				elif not SaveTransfer._fields_ok(made, key != "build"):
					fault = "SHAPE " + key
				if fault != "":
					told[fault + str(spot)] = "%s %s = %s" % [key, spot, wrong]
				for line: String in _ear.heard:
					if not told.has(line):
						told[line] = "%s %s = %s" % [key, spot, wrong]
	print("TRIED ", tried)
	for line: String in told:
		print("BAD ", line, "   <- ", told[line])
	_check("壞欄位不會中斷讀檔", told.is_empty(), told.size())
	OS.remove_logger(_ear)
	_scene.process_mode = Node.PROCESS_MODE_INHERIT
	_game.persist = false
	await _close()
	_wipe()
	print("TEST_SAVE_FUZZ ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _walk(value: Variant, at: Array, found: Array[Array]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			found.append(at + [key])
			_walk(value[key], at + [key], found)
	elif value is Array:
		for i: int in mini(value.size(), LISTED):
			found.append(at + [i])
			_walk(value[i], at + [i], found)


func _spoil(data: Variant, spot: Array, wrong: Variant) -> void:
	var holder: Variant = data
	for i: int in spot.size() - 1:
		holder = holder[spot[i]]
	if not (wrong is String and wrong == "erase"):
		holder[spot.back()] = wrong.duplicate() if wrong is Array or wrong is Dictionary else wrong
	elif holder is Dictionary:
		holder.erase(spot.back())
	else:
		holder.remove_at(spot.back())


func _differ(a: Variant, b: Variant, at: String, found: Array[String]) -> void:
	if a is Dictionary and b is Dictionary:
		for key: Variant in a:
			if b.has(key):
				_differ(a[key], b[key], at + "/" + str(key), found)
			else:
				found.append(at + "/" + str(key) + " gone")
		for key: Variant in b:
			if not a.has(key):
				found.append(at + "/" + str(key) + " new " + str(b[key]).left(80))
	elif a is Array and b is Array and a.size() == b.size():
		for i: int in a.size():
			_differ(a[i], b[i], at + "/" + str(i), found)
	elif typeof(a) != typeof(b) or a != b:
		found.append("%s %s -> %s" % [at, str(a).left(90), str(b).left(90)])


func _fill() -> void:
	while _game.life == null or not _game.life._awake or not _game.gather._grown or not _game.discovery.entries.has("home"):
		await physics_frame
	var spawn: Vector3 = _scene.world.point("spawn")
	_game.build.import_state([
		{"id": "bench", "x": spawn.x + 6.0, "y": spawn.y, "z": spawn.z, "turn": 1, "group": 3, "glow": 2, "mats": [{"id": "plank#900", "kind": "plank", "category": "wood", "meta": {"origin": "home"}}]},
		{"id": "raw_stone", "x": spawn.x + 6.0, "y": spawn.y, "z": spawn.z + 6.0, "turn": 0, "group": 4, "mats": [{"id": "stone#901", "kind": "stone", "category": "stone", "meta": {}}]},
		{"id": "raw_stone", "x": spawn.x + 9.0, "y": spawn.y + 30.0, "z": spawn.z + 6.0, "turn": 0, "group": 5, "adrift": 1.5, "mats": [{"id": "stone#902", "kind": "stone", "category": "stone", "meta": {}}]},
	])
	_game.build.set_active(true)
	_game.build.select_group(4)
	_game.build.start_cut()
	_check("切削", _game.build.confirm_cut())
	_game.build.select_group(4)
	_game.build.save_plan()
	_game.build.set_active(false)
	for kind: String in ["flower", "stone", "wood", "soil", "quartz"]:
		_game.inventory.add(kind, {"origin": "home"})
	_game.inventory.hold("flower#%d" % (_game.inventory._next - 5))
	_game.gather.collect(_game.gather.nodes[0])
	_game.fishing.bag["fish_1"] = 3
	_game.fishing.restore_home({"fish_1": {"count": 2, "x": 0.0, "z": 0.0}})
	_game.stories.mark_heard(_game.stories.order[0])
	_game.stories.events._ledger[_game.stories.registry.events.keys()[0]] = {"found_at": 5, "pack": "p", "pack_version": 1, "version": 1, "effects": [], "status": "found"}
	for i: int in 2:
		var pit: int = _game.dig.pits.open(spawn + Vector3(12.0 + i * 5.0, 0.0, 12.0), "soil")
		_game.dig.pits.pits[pit]["water"] = 0.1
		_game.dig.pits.set_level(pit, 1)
	_game.life.garden.import_state({"next": 9, "plants": [{"id": 2, "kind": "fern", "x": spawn.x + 14.0, "y": spawn.y, "z": spawn.z, "home": spawn.y, "age": 20.0, "blocked": false}, {"id": 3, "kind": "reed", "x": spawn.x + 18.0, "y": spawn.y, "z": spawn.z, "home": spawn.y, "age": 20.0, "blocked": false}]})
	_game.life.power.import_state({"ice": [{"x": 1.0, "y": 2.0, "z": 3.0, "left": 60.0}], "burnt": [{"kind": "fern", "x": 1.0, "z": 2.0, "left": 500.0, "drop": 0.0}]})
	for species: String in ["sheep", "fish_1"]:
		var id: String = _game.life.roster.add(species, "阿" + species, {"place": "stored"})
		_game.life.companions.remember(id, "home", spawn)
	var marks: MapMarks = null
	for node: Node in _game._blocks():
		if node is MapMarks:
			marks = node
	marks.add("家", spawn)
	var lands: LabWorld = _game.shape.land_world
	var root_land: LabIsland = lands.island("clay")
	_game.shape.dig(root_land.to_scene(Vector3(10.0, root_land.volume.top_at(Vector3(10.0, 0.0, 6.0)), 6.0)))
	lands.sever(root_land, root_land.to_scene(root_land.middle + Vector3(13.0, 0.0, 0.0)), Vector3(0.0, 0.0, 1.0))
	var parted: LabIsland = lands.island("clay/1")
	_check("切出分島", parted != null)
	lands.links.tie(LabLinks.ROPE, "clay", root_land.middle, "clay/1", parted.middle)
	lands.growth.near["clay|clay/1"] = {"a": "clay", "b": "clay/1", "at_a": Vector3.ONE, "at_b": Vector3.ONE, "time": 0.0, "lay": 0.0, "laid": 0}
	_game.shape.snap()
	await physics_frame


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	_game = _scene.gameplay
	for i: int in 10:
		await physics_frame


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1
