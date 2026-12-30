extends SceneTree

const SAVE := "user://dig_test_save.json"

var _scene: MilestoneOne
var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _run() -> void:
	SaveStore.save_to(SAVE, {"version": 1})
	await _open()
	var dig: DigSystem = _scene.gameplay.dig
	var player: Player = _scene.player
	var bag: Inventory = _scene.gameplay.inventory
	var worst: float = 0.0
	var from: int = Time.get_ticks_msec()
	var slow: float = 0.0
	while not (dig.pits.is_idle() and dig.pits.ready_at(player.global_position)) and Time.get_ticks_msec() - from < 30000:
		var tick: int = Time.get_ticks_usec()
		await process_frame
		slow = maxf(slow, (Time.get_ticks_usec() - tick) / 1000.0)
	print("PREPARE ms ", Time.get_ticks_msec() - from, " longest frame ", slow)
	_check(dig.pits.ready_at(player.global_position), "home ground ready")
	_check(not dig.pits._paint.shader.get_shader_uniform_list().is_empty(), "pit shader compiles")
	while not dig.ores.grown:
		await physics_frame
	var by: Dictionary = {}
	for node: Dictionary in dig.ores.nodes:
		by[node["isle"]] = int(by.get(node["isle"], 0)) + 1
	print("ORES ", by)
	_check(by.size() == 6, "ores on six isles")
	var tried: Dictionary = {}
	var spot: Vector3 = Vector3.INF
	for i: int in 160:
		var turn: float = i * 2.399
		var at := Vector3(cos(turn), 0.0, sin(turn)) * sqrt(i) * 5.5
		var hit: Dictionary = _ground(at)
		if hit.is_empty():
			continue
		var why: String = dig.refusal(hit["position"], 1)
		tried[why] = int(tried.get(why, 0)) + 1
		if why == "" and not spot.is_finite() and dig.refusal(hit["position"], 4) == "":
			spot = hit["position"]
	print("REFUSALS ", tried)
	_check(spot.is_finite(), "found a place to dig")
	if not spot.is_finite():
		_finish()
		return
	player.velocity = Vector3.ZERO
	player.global_position = spot + Vector3(0.0, 0.3, 1.35)
	player.visual.global_rotation.y = 0.0
	await _ticks(30)
	var level: float = _ground(spot)["position"].y
	for i: int in 4:
		_check(dig.dig(), "dig %d" % (i + 1))
		await _done(dig)
		worst = maxf(worst, dig.pits.last_apply_ms)
		print("  level ", i + 1, " floor drop ", level - _ground(spot)["position"].y, " work ", dig.pits.last_work_ms, " apply ", dig.pits.last_apply_ms)
	_check(absf(level - _ground(spot)["position"].y - DigShape.DEPTHS[4]) < 0.12, "collision floor is 1.45 m down")
	_check(not dig.dig(), "no deeper than the limit")
	_check(bag.count("soil") + bag.count("sand") == 4, "four portions of earth in the bag")
	player.global_position = spot + Vector3(0.0, 0.3, 3.4)
	await _ticks(10)
	_scene.follow.yaw = 0.0
	player.camera_yaw = 0.0
	player.intent.move = Vector2(0.0, 1.0)
	await _ticks(38)
	player.intent.move = Vector2.ZERO
	await _ticks(20)
	print("  walked to ", player.global_position - spot)
	_check(player.global_position.y < level - 1.0, "walks into the pit")
	player.intent.move = Vector2(0.0, 1.0)
	player.intent.request_jump()
	await _ticks(70)
	player.intent.move = Vector2.ZERO
	print("  out at ", player.global_position - spot)
	_check(player.global_position.y > level - 0.6, "climbs out with a jump")
	player.global_position = spot + Vector3(0.0, -1.2, 0.0)
	await _ticks(30)
	_check(dig.fill(), "fill from inside")
	await _done(dig)
	await _ticks(20)
	print("  after fill ", player.global_position - spot)
	_check(player.global_position.y > spot.y - DigShape.DEPTHS[3] - 0.15 and player.global_position.y < spot.y, "stands on the raised floor")
	_check(bag.count("soil") + bag.count("sand") == 3, "filling spends earth")
	var ore: Dictionary = dig.ores.nodes[0]
	var normal: Vector3 = ore["view"].basis.y
	player.global_position = (ore["at"] as Vector3) + Vector3(normal.x, 0.1, normal.z).normalized() * 0.9 + Vector3.UP * 0.2
	await _ticks(30)
	_check(dig.context() == "mine", "vein is in reach")
	_check(dig.mine(), "mine")
	await _done(dig)
	_check(bag.count(ore["kind"]) == 1, "ore in the bag")
	_check(not dig.ores.collect(ore, bag), "vein is empty now")
	var kind: String = ore["kind"]
	_scene.gameplay.save()
	var pits_before: int = dig.pits.pits.size()
	_scene.free()
	await process_frame
	await _open()
	dig = _scene.gameplay.dig
	player = _scene.player
	bag = _scene.gameplay.inventory
	_check(dig.pits.pits.size() == pits_before and int(dig.pits.pits[0]["level"]) == 3, "pit restored from save")
	_check(bag.count(kind) == 1, "ore restored from save")
	while not dig.ores.grown:
		await physics_frame
	ore = dig.ores.nodes[0]
	_check(dig.ores.ripeness(ore) < 0.2, "vein still regrowing after load")
	player.global_position = spot + Vector3(0.0, 0.3, 3.4)
	await _settle(dig, spot)
	_check(absf(spot.y - _ground(spot)["position"].y - DigShape.DEPTHS[3]) < 0.12, "pit collision restored")
	dig.ores._state[ore["id"]]["until"] = Time.get_unix_time_from_system() - 1.0
	_check(dig.ores.collect(ore, bag) and bag.count(kind) == 2, "vein regrows and gives a new object")
	player.global_position = spot + Vector3(0.0, 0.3, 1.8)
	player.visual.global_rotation.y = 0.0
	await _ticks(20)
	for i: int in 3:
		dig.fill()
		await _done(dig)
	_check(dig.pits.pits.is_empty() and absf(_ground(spot)["position"].y - spot.y) < 0.02, "filled flat again")
	_check(bag.count("soil") + bag.count("sand") == 0, "earth is conserved")
	_check(not dig.fill(), "no pit left to fill")
	var spawn: Vector3 = _scene.world.point("spawn")
	_check(dig.refusal(spawn, 1) != "", "spawn is protected")
	_check(dig.refusal(_scene.world.point("altar"), 1) != "", "altar is protected")
	_check(dig.refusal(_scene.world.point("arch"), 1) != "", "arch is protected")
	_check(dig.refusal(_scene.world.core_room.spot("core"), 1) != "", "core room is protected")
	for point: Vector3 in _scene.world.core_room.way():
		var above: Dictionary = _ground(point)
		if not above.is_empty() and dig.refusal(above["position"], 1) == "":
			_check(false, "ground above the core way is protected")
	var made: int = 0
	var refused: Dictionary = {}
	worst = 0.0
	var work: float = 0.0
	for i: int in 900:
		if made >= DigPits.LIMIT:
			break
		var turn: float = i * 2.399
		var hit: Dictionary = _ground(spot + Vector3(cos(turn), 0.0, sin(turn)) * sqrt(i) * 1.6)
		if hit.is_empty() or dig.pits.find(hit["position"], 0.3) >= 0:
			continue
		var why: String = dig.refusal(hit["position"], 4)
		refused[why] = int(refused.get(why, 0)) + 1
		if why != "":
			continue
		dig.pits.set_level(dig.pits.open(hit["position"], "soil"), 4)
		await _settle(dig, spot)
		worst = maxf(worst, dig.pits.last_apply_ms)
		work = maxf(work, dig.pits.last_work_ms)
		made += 1
	print("MANY pits ", made, " worst apply ms ", worst, " worst work ms ", work, " ", refused, " ", dig.pits.apply_ms)
	_check(made == DigPits.LIMIT, "forty pits")
	_check(dig.refusal(_free_spot(dig, spot), 1) == "挖了好多坑，先填回一些吧", "pit count is limited")
	var tris: int = 0
	for plate: DigPlate in dig.pits.plates:
		for patch: MeshInstance3D in plate.patches.values():
			if patch.mesh != null:
				tris += (patch.mesh as ArrayMesh).surface_get_array_len(0) / 3
	var tick: int = Time.get_ticks_usec()
	for i: int in 120:
		await physics_frame
	print("PIT triangles ", tris, " physics ms ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_finish()


func _free_spot(dig: DigSystem, near: Vector3) -> Vector3:
	for i: int in 400:
		var turn: float = i * 2.399
		var hit: Dictionary = _ground(near + Vector3(cos(turn), 0.0, sin(turn)) * sqrt(i) * 3.0)
		if not hit.is_empty() and dig.pits.find(hit["position"], 1.0) < 0 and dig.pits.ready_at(hit["position"]):
			return hit["position"]
	return near


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	await _ticks(10)


func _finish() -> void:
	print("DIG passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _done(dig: DigSystem) -> void:
	while dig.busy():
		await process_frame
	while not dig.pits.is_idle():
		await process_frame
	await _ticks(4)


func _settle(dig: DigSystem, _at: Vector3) -> void:
	await _ticks(2)
	for i: int in 4000:
		if dig.pits.is_idle() and dig.pits.ready_at(_scene.player.global_position):
			break
		await process_frame
	await _ticks(2)


func _ground(at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, 60.0, at.z), Vector3(at.x, -30.0, at.z), 1)
	return _scene.get_world_3d().direct_space_state.intersect_ray(query)
