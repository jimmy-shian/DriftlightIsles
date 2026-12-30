extends SceneTree

var _scene: LabScene
var _world: LabWorld
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 280000:
		print("FAIL timeout")
		quit(1)
	return false


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	_checks += 1
	print("ok   " if passed else "FAIL ", label, "" if passed else " " + str(detail))
	if not passed:
		_failures += 1


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _key(code: Key, times: int = 1) -> void:
	for i: int in times:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.keycode = code
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
	await _steps(2)


func _kinds() -> Dictionary:
	var found: Dictionary = {}
	for link: Dictionary in _world.links.links.values():
		found[link["kind"]] = int(found.get(link["kind"], 0)) + 1
	return found


func _shape() -> Dictionary:
	var found: Dictionary = {}
	for id: String in _world.islands:
		found[id] = hash(_world.island(id).volume.data)
	return found


func _run() -> void:
	root.size = Vector2i(1280, 720)
	if FileAccess.file_exists(LabScene.SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LabScene.SAVE))
	_scene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _steps(40)
	_world = _scene.world
	await _connect()
	await _cut()
	await _restore()
	await _files()
	await _together()
	for seed_value: int in [11, 23, 47]:
		await _mash(seed_value)
	_scene.queue_free()
	await _steps(3)
	print("TEST_PERSONA_SHAPER checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _connect() -> void:
	await _key(KEY_4, 4)
	_check("架橋鍵連按四次只有一座橋", _kinds().get(LabLinks.BRIDGE, 0) == 1, _kinds())
	await _key(KEY_5, 4)
	_check("繫繩鍵連按四次只有一條繩", _kinds().get(LabLinks.ROPE, 0) == 1, _kinds())
	_check("橋把兩座島編成一組", _world.links.group_of("home")["members"].size() == 2, _world.links.group_of("home")["members"].size())
	var gap: float = _world.island("home").to_scene(Vector3.ZERO).distance_to(_world.island("isle").to_scene(Vector3.ZERO))
	await _key(KEY_H)
	for i: int in 240:
		_world.helm.throttle = 1.0
		await physics_frame
	var moved: float = _world.island("home").to_scene(Vector3.ZERO).distance_to(_world.island("isle").to_scene(Vector3.ZERO))
	_check("關聯島嶼一起航行，間距不變", absf(gap - moved) < 0.05, [gap, moved])
	_check("駕駛中旅人留在島上", _world.riders[0]["island"] == "home", _world.riders[0]["island"])
	await _key(KEY_BACKSPACE, 3)
	await _steps(120)
	_check("停駐鍵連按後停止", _world.island("home").drift.length() < 0.05, _world.island("home").drift)
	await _key(KEY_U, 2)
	_check("解除鍵兩次清掉橋與繩", _world.links.links.is_empty(), _world.links.links.keys())
	await _key(KEY_U)
	_check("沒有連接時解除不出錯", _scene.note == "沒有可解除的連接", _scene.note)


func _cut() -> void:
	var earth: int = _world.earth_total()
	var water: int = _world.water_total()
	var count: int = _world.islands.size()
	var land: LabIsland = _world.island("home")
	_scene.player.global_position = land.to_scene(Vector3(0, land.volume.top_at(Vector3(0, 0, 6)) + 0.2, 6))
	_scene.player.visual.global_rotation.y = PI
	await _steps(20)
	await _key(KEY_V, 3)
	var after: int = _world.islands.size()
	_check("切島成功", after > count, [after, count, _scene.note])
	var names: Dictionary = {}
	for id: String in _world.islands:
		names[_world.island(id).name] = true
	_check("連按切島不產生重複島", names.size() == after and _world.links.groups.size() <= after, [names.size(), after])
	_check("切島後土量守恆", _world.earth_total() == earth, [_world.earth_total(), earth])
	_check("切島後水量守恆", _world.water_total() == water, [_world.water_total(), water])
	await _steps(200)
	for lap: int in 3:
		var shape: Dictionary = _shape()
		await _key(KEY_Z)
		await _key(KEY_X)
		_check("第 %d 輪復原加重做回到相同島形" % (lap + 1), _shape() == shape, _scene.note)
	_check("反覆復原後土量守恆", _world.earth_total() == earth, [_world.earth_total(), earth])
	await _key(KEY_Z, 8)
	_check("連按復原回到切割前", _world.islands.size() == count, [_world.islands.size(), _scene.note])
	_check("復原到底後土量守恆", _world.earth_total() == earth)


func _restore() -> void:
	await _key(KEY_6, 3)
	_check("快照連按只有一份同名快照", _world.history.snapshots.size() == 2, _world.history.snapshots.keys())
	var shape: Dictionary = _shape()
	await _key(KEY_1, 3)
	_check("挖掘改變地形", _shape() != shape)
	await _key(KEY_7, 2)
	await _key(KEY_8, 3)
	_check("還原連按後地形等於快照", _shape() == shape, _scene.note)
	var once: Dictionary = _shape()
	await _key(KEY_7)
	await _key(KEY_8)
	_check("再還原一次結果相同", _shape() == once)


func _files() -> void:
	await _key(KEY_F5, 2)
	var shape: Dictionary = _shape()
	var earth: int = _world.earth_total()
	var water: int = _world.water_total()
	await _key(KEY_F9, 3)
	_check("讀檔連按三次結果相同", _shape() == shape and _world.earth_total() == earth, [_world.earth_total(), earth])
	_check("讀檔後水量不變", _world.water_total() == water, [_world.water_total(), water])
	_check("讀檔後旅人數不變", _world.riders.size() == 1)


func _together() -> void:
	var was: String = _scene.weather.time_choice
	await _key(KEY_N, 2)
	_check("日夜鍵按兩次回到原狀", _scene.weather.time_choice == was)
	for id: String in DayWeather.WEATHERS + ["rain"]:
		_scene.weather.weather_choice = id
		await _steps(3)
		_check("試做場景天氣 " + id, _scene.weather.weather == id and _scene.weather._rain.emitting == (id == "rain"))


func _mash(seed_value: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var keys: Array = LabScene.KEYS.keys()
	keys.erase(KEY_3)
	keys.erase(KEY_9)
	var bad: Array = []
	for i: int in 220:
		var code: Key = keys[random.randi() % keys.size()]
		var earth: int = _world.earth_total()
		var grown: int = _world.growth.grown
		var steps: Array = _world.history.undo_list + _world.history.redo_list
		var whole: bool = steps.any(func(op: Dictionary) -> bool: return op["kind"] == "restore")
		await _key(code, random.randi_range(1, 3))
		var changed: int = _world.earth_total() - earth - (_world.growth.grown - grown)
		var action: String = LabScene.KEYS[code]
		if changed != 0 and (action in ["cut", "fill", "separate", "bridge", "rope", "link", "untie"] or (action in ["undo", "redo"] and not whole)):
			bad.append([i, action, changed])
		if not _scene.player.global_position.is_finite():
			bad.append([i, action, "座標失效"])
			break
		var pairs: Dictionary = {}
		for link: Dictionary in _world.links.links.values():
			var ends: Array = [link["a"], link["b"]]
			ends.sort()
			var name: String = "%s %s" % [link["kind"], ends]
			if pairs.has(name):
				bad.append([i, action, "重複連接 " + name])
			pairs[name] = true
			if not _world.islands.has(link["a"]) or not _world.islands.has(link["b"]):
				bad.append([i, action, "連到不存在的島"])
		if bad.size() > 5:
			break
	_check("種子 %d 亂按 220 次後守恆且連接正常" % seed_value, bad.is_empty(), bad)
