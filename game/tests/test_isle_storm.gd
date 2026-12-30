extends Persona

const MOVES: int = 160

var _isle: ShapeIsle
var _lands: LabWorld
var _random := RandomNumberGenerator.new()
var _now: float = 1.8e9
var _log: Array[String] = []


func _initialize() -> void:
	title = "TEST_ISLE_STORM"
	limit_ms = 540000
	_run()


func _run() -> void:
	wipe("user://persona/isle_storm.json")
	await open("user://persona/isle_storm.json")
	await _awake()
	var seeds: Array[int] = [71, 91]
	for part: String in OS.get_cmdline_user_args():
		if part.begins_with("--seeds="):
			seeds.clear()
			for one: int in range(int(part.get_slice("=", 1).get_slice("-", 0)), int(part.get_slice("-", 3)) + 1):
				seeds.append(one)
	for one: int in seeds:
		build.import_state([])
		game.life.garden.import_state({})
		_log.clear()
		_random.seed = one
		var wrong: String = ""
		for move: int in MOVES:
			_log.append(await _act())
			await _quiet()
			wrong = _broken()
			if wrong != "":
				wrong = "%d %s %s" % [move, wrong, _log.slice(-6)]
				break
		check("亂數操作 %d" % one, wrong == "", wrong)
	finish()


func _awake() -> void:
	for i: int in 1200:
		if game.life._awake:
			break
		await physics_frame
	game.life.now_call = func() -> float: return _now
	_isle = game.shape
	_lands = _isle.land_world


func _quiet() -> void:
	for i: int in 900:
		await physics_frame
		if i > 6 and _isle.is_quiet() and build._falls.is_empty() and build._lost.is_empty():
			break
	for i: int in 300:
		if _seated():
			break
		await physics_frame


func _seated() -> bool:
	var friends: Companions = game.life.companions
	for id: String in friends.bodies:
		var found: Companions.Body = friends.bodies[id]
		if found.animal.at.distance_to(player.global_position) < 80.0 and game.life.roster.row(id)["place"] == "stay" and friends._floor(found.animal.at + Vector3.UP * 0.8, 1.7).is_empty():
			return false
	return game.life.garden.rows().all(func(row: Dictionary) -> bool: return not _sunk(row))


func _sunk(row: Dictionary) -> bool:
	var at: Vector3 = row["at"]
	var land: LabIsland = _isle.land_at(at + Vector3.UP * 0.2)
	return land != null and at.distance_to(player.global_position) < 50.0 and land.volume.density(land.to_island(at + Vector3.UP * 0.7)) >= LabVolume.SOLID


func _spot() -> Vector3:
	var land: LabIsland = _lands.islands.values()[_random.randi_range(0, _lands.islands.size() - 1)]
	for i: int in 30:
		var at: Vector3 = land.middle + Vector3(_random.randf_range(-1.0, 1.0), 0.0, _random.randf_range(-1.0, 1.0)) * land.reach
		at.y = land.volume.top_at(at)
		if not is_nan(at.y) and land.water.depth_at(at) <= 0.0:
			return land.to_scene(at)
	return Vector3.INF


func _act() -> String:
	var at: Vector3 = _spot()
	if not at.is_finite():
		return "none"
	match _random.randi_range(0, 17):
		0, 1, 2, 3, 4:
			for i: int in _random.randi_range(1, 14):
				var hole: Vector3 = at + Vector3(_random.randf_range(-3.0, 3.0), -i * 0.7, _random.randf_range(-3.0, 3.0))
				if _isle.refusal(hole) == "":
					_isle.dig(hole)
			return "dig"
		5:
			game.inventory.add("soil", {"origin": "home"})
			return "fill " + _isle.fill(at) if _isle.refusal(at) == "" else "fill refused"
		6, 7:
			var hit: Dictionary = ground(at)
			if build.count() < 8 and not hit.is_empty() and (hit["position"] as Vector3).distance_to(at) < 0.8 and build.boxes_near(at, 1.2).is_empty():
				build._add_entry("raw_stone", hit["position"], 0, 1 + _random.randi())
				build.changed.emit()
				return "block"
			return "block none"
		8:
			build.import_state([])
			build.changed.emit()
			return "clear"
		9:
			game.inventory.add("flower", {"origin": "home"})
			return "plant %s" % game.life.garden.plant("meadow", at)
		10:
			game.life.garden.import_state({})
			return "pick"
		11:
			return "sail " + _isle.sail(ShapeIsle.BERTHS.keys()[_random.randi_range(0, 2)])
		12:
			var why: String = _isle.steer(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0))
			await steps(120)
			_isle.steer(0.0, 0.0, 0.0)
			return "steer " + why
		13:
			_isle.anchor()
			_isle.snap()
			return "snap"
		14:
			return "restore " + _isle.restore(_isle.preview())
		15:
			return "back " + _isle.take_back()
		16:
			_now += [5.0, 7200.0, 86400.0 * 40.0, -86400.0, -30.0][_random.randi_range(0, 4)]
			game.sky.time_choice = ["auto", "night", "day"][_random.randi_range(0, 2)]
			game.sky.weather_choice = ["auto", "rain", "petals"][_random.randi_range(0, 2)]
			await steps(330)
			return "time"
		17:
			await put(at + Vector3.UP * 0.2)
			var ids: Array[String] = game.life.roster.ids()
			if ids.size() < 3:
				ids.append(game.life.roster.add("sheep", "羊%d" % ids.size()))
			var id: String = ids[_random.randi_range(0, ids.size() - 1)]
			return "friend %s %s" % [id, game.life.companions.summon(id) and game.life.companions.order(id, ["stay", "follow", "stored"][_random.randi_range(0, 2)])]
	return ""


func _broken() -> String:
	if _isle.root_land() == null or not _isle.root_land().position.is_finite():
		return "主島失效"
	if _lands.helm.is_sailing() != (_isle.bound_for != ""):
		return "航向不一致 " + _isle.bound_for
	if build._falls.is_empty():
		for entry: Dictionary in build._entries:
			if not ground(entry["position"] + Vector3.DOWN * 3.2).is_empty() and not build._supported(build._members(build._cluster(entry["group"]))):
				return "建物懸空 %s" % entry["position"]
	if not _seated():
		return "夥伴懸空或植株被埋"
	var friends: Companions = game.life.companions
	for id: String in friends.bodies:
		var found: Companions.Body = friends.bodies[id]
		if not game.life.roster.has(id) or not found.animal.at.is_finite():
			return "夥伴引用錯誤 " + id
	var wild: Wildlife = friends.wildlife
	var total: int = 0
	for members: Array in wild._members:
		for i: int in members.size():
			if members[i].index != i:
				return "族群編號錯誤"
		total += members.size()
	if total != wild.animals.size() or wild.guests.size() != friends.bodies.size():
		return "動物數量不一致"
	for row: Dictionary in game.life.ecology.rows():
		if not is_finite(PopulationModel.total(row)) or PopulationModel.total(row) > maxf(float(row["capacity"]) * 1.6, 12.0):
			return "族群失控 " + str(row)
	return sound()
