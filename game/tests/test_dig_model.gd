extends Persona

const SEEDS: Array[int] = [21, 22]
const ROUNDS: int = 130

var _random := RandomNumberGenerator.new()
var _log: Array[String] = []
var _fish: int = 0
var _found: Dictionary = {}
var _start: Dictionary = {}
var _spots: Array[Vector3] = []
var _pond: Vector3 = Vector3.INF


func _initialize() -> void:
	title = "TEST_DIG_MODEL"
	_run()


func _run() -> void:
	wipe("user://persona/dig_model.json")
	await open("user://persona/dig_model.json")
	for i: int in 3000:
		if game.dig.pits.is_idle() and game.dig.pits.ready_at(player.global_position) and game.dig.ores.grown:
			break
		await process_frame
	for i: int in 160:
		var hit: Dictionary = ground(Vector3(cos(i * 2.399), 1.0, sin(i * 2.399)) * Vector3(sqrt(i) * 5.5, 4.0, sqrt(i) * 5.5))
		if not hit.is_empty() and game.dig.refusal(hit["position"], 1) == "" and _spots.size() < 14:
			_spots.append(hit["position"])
	check("找到可挖的地面", _spots.size() >= 3, _spots.size())
	for kind: String in ["flower", "stone", "soil"]:
		for i: int in 5:
			game.inventory.add(kind, {"origin": "home"})
	game.gather.gathered.connect(_note)
	game.dig.mined.connect(_note)
	_start = _held()
	for user: int in SEEDS:
		_random.seed = user
		_log.clear()
		var bad: String = ""
		for step: int in ROUNDS:
			await _act()
			bad = _problem()
			if bad != "":
				bad = "種子 %d 第 %d 步 %s 最近 %s" % [user, step, bad, _log.slice(-12)]
				break
		check("亂數操作 %d 數量守恆" % user, bad == "", bad)
		print("OPS ", _tally(), " pits ", game.dig.pits.pits.size(), " plants ", game.life.garden.count(), " fish ", _fish)
	await _idle()
	_check_reload(await _reload())
	finish()


func _note(kind: String) -> void:
	_found[kind] = int(_found.get(kind, 0)) + 1


func _held() -> Dictionary:
	var total: Dictionary = {"flower": game.life.garden.count()}
	for kind: String in game.inventory._totals:
		if kind not in ItemCatalog.INSTRUMENTS:
			total[kind] = int(total.get(kind, 0)) + game.inventory.count(kind)
	var earth: int = int(total.get("soil", 0)) + int(total.get("sand", 0))
	total.erase("soil")
	total.erase("sand")
	for pit: Dictionary in game.dig.pits.pits:
		earth -= int(pit["level"])
	total["earth"] = earth
	total.erase("ore_chip")
	return total


func _problem() -> String:
	var want: Dictionary = _start.duplicate()
	for kind: String in _found:
		if kind != "ore_chip":
			want[kind] = int(want.get(kind, 0)) + int(_found[kind])
	var have: Dictionary = _held()
	for kind: String in want.merged(have):
		if int(want.get(kind, 0)) != int(have.get(kind, 0)):
			return "%s 有 %d 應為 %d" % [kind, have.get(kind, 0), want.get(kind, 0)]
	for i: int in game.dig.pits.pits.size():
		var pit: Dictionary = game.dig.pits.pits[i]
		if int(pit["level"]) < 1 or int(pit["level"]) > DigShape.TOP_LEVEL:
			return "坑的層數錯誤"
	if game.dig.pits.pits.size() > DigPits.LIMIT:
		return "坑數超過上限"
	var fish: int = 0
	for id: String in game.fishing.bag:
		fish += int(game.fishing.bag[id])
	for id: String in SpeciesBook.FISH:
		fish += game.fishing.home_count(id)
	if fish != _fish:
		return "魚有 %d 應為 %d" % [fish, _fish]
	return sound()


func _tally() -> Dictionary:
	var made: Dictionary = {}
	for row: String in _log:
		made[row] = int(made.get(row, 0)) + 1
	return made


func _idle() -> void:
	for i: int in 600:
		await steps(1)
		if not game.dig.busy() and game.dig.pits.is_idle():
			return


func _near_spot() -> void:
	var spot: Vector3 = _spots[_random.randi() % _spots.size()]
	var yaw: float = _random.randf() * TAU
	await put(spot + Vector3(sin(yaw), 0.0, cos(yaw)) * _random.randf_range(0.0, 1.6) + Vector3.UP * 0.4, yaw)


func _act() -> void:
	match _random.randi() % 12:
		0, 1, 2:
			await _near_spot()
			var begun: bool = game.dig.dig()
			if _random.randf() < 0.3:
				game.dig.dig()
			await _disturb(begun)
			_log.append("dig %s" % begun)
		3, 4:
			if not game.dig.pits.pits.is_empty():
				await put((game.dig.pits.pits[_random.randi() % game.dig.pits.pits.size()]["at"] as Vector3) + Vector3.DOWN * 0.3, _random.randf() * TAU)
				await steps(30)
			var begun: bool = game.dig.fill()
			if _random.randf() < 0.3:
				game.dig.fill()
			await _disturb(begun)
			_log.append("fill %s" % begun)
		5:
			var node: Dictionary = game.dig.ores.nodes[_random.randi() % game.dig.ores.nodes.size()]
			var normal: Vector3 = (node["view"] as Node3D).basis.y
			await put((node["at"] as Vector3) + Vector3(normal.x, 0.1, normal.z).normalized() * 0.9 + Vector3.UP * 0.2)
			var begun: bool = game.dig.mine()
			await _disturb(begun)
			_log.append("mine %s" % begun)
		6:
			var node: Dictionary = game.gather.nodes[_random.randi() % game.gather.nodes.size()]
			var done: bool = game.gather.collect(node)
			game.gather.collect(node)
			_log.append("collect %s" % done)
		7, 8:
			var garden: Garden = game.life.garden
			var kinds: Array = Garden.PLANTS.keys()
			if _random.randf() < 0.6:
				await _near_spot()
			_log.append("plant %s" % garden.plant(kinds[_random.randi() % kinds.size()], garden.spot_ahead(player)))
		9:
			_log.append("pick %s" % game.life.garden.pick_near(player.global_position))
		10:
			await _fishing()
		11:
			var ids: Array = Array(SpeciesBook.FISH.keys())
			var id: String = ids[_random.randi() % ids.size()]
			if _random.randf() < 0.5:
				_log.append("stock %s" % game.stock_home(id))
			else:
				var from: bool = _random.randf() < 0.5
				var took: bool = game.fishing.take_one(id, from)
				_fish -= int(took)
				_log.append("take %s" % took)


func _disturb(begun: bool) -> void:
	if not begun:
		return
	await steps(_random.randi_range(0, 55))
	match _random.randi() % 6:
		0:
			hud.toggle_build()
			await steps(2)
			if build.active:
				hud.toggle_build()
		1:
			await key(KEY_I, 2)
		2:
			game.dig.cancel()
		3:
			game.save()
	await _idle()


func _fishing() -> void:
	for x: int in range(-28, 36, 3):
		for z: int in range(-46, 2, 3):
			if _pond.is_finite():
				break
			var hit: Dictionary = ground(Vector3(x, 10.0, z))
			if hit.is_empty() or absf((hit["position"] as Vector3).y) > 0.6:
				continue
			await put((hit["position"] as Vector3) + Vector3.UP * 0.1)
			if game.fishing.at_home_bank():
				_pond = player.global_position
	await put(_pond + Vector3.UP * 0.3, _random.randf() * TAU)
	player.camera_yaw = _random.randf() * TAU
	var cast: bool = game.fishing.cast()
	var caught: bool = false
	for i: int in 1500:
		await physics_frame
		match game.fishing.phase:
			FishingSystem.Phase.IDLE:
				break
			FishingSystem.Phase.BITE:
				game.fishing.press()
				game.fishing.press()
			FishingSystem.Phase.REELING:
				game.fishing.reeling = game.fishing.tension < 0.7
			FishingSystem.Phase.CAUGHT:
				caught = true
				break
	if caught:
		var wild: bool = game.fishing._hooked_home == ""
		match _random.randi() % 3:
			0:
				game.fishing.keep()
				game.fishing.keep()
				_fish += int(wild)
			1:
				if game.fishing.send_home():
					_fish += int(wild)
				else:
					game.fishing.let_go()
				game.fishing.send_home()
			2:
				game.fishing.let_go()
	game.fishing.cancel()
	_log.append("fish %s %s" % [cast, caught])


func _reload() -> Array:
	var before: Array = [_held(), _fish]
	game.save()
	await reopen()
	return before


func _check_reload(before: Array) -> void:
	check("重開後數量相同", _held() == before[0], [_held(), before[0]])
