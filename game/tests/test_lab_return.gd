extends SceneTree

var _failed: int = 0
var _passed: int = 0
var _world: LabWorld


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _shift(land: LabIsland, place: PackedFloat64Array, turn: float, rider: Node3D) -> void:
	var local: Vector3 = land.to_island(rider.global_position)
	land.place = place
	land.yaw = turn
	land.settle_transform(_world.space)
	rider.global_position = land.to_scene(local)


func _run() -> void:
	await physics_frame
	_world = LabWorld.new()
	root.add_child(_world)
	var home: LabIsland = _world.found("home", LabVolume.island(7, 22.0, 11.0), LabSpace.far(0, 0, 0))
	var tow: LabIsland = _world.found("tow", LabVolume.island(11, 10.0, 6.0), LabSpace.far(0, 0, 60))
	_world.helm.take("home")
	_world.finish_meshes()
	var rider := Node3D.new()
	var loose := Node3D.new()
	root.add_child(rider)
	root.add_child(loose)
	var spot := Vector3(3, home.volume.top_at(Vector3(3, 0, 5)) + 0.1, 5)
	rider.global_position = home.to_scene(spot)
	loose.global_position = Vector3(0, 90, 0)
	_world.ride(rider)
	_world.ride(loose)
	await _ticks(4)
	_check(_world.riders[0]["island"] == "home" and _world.riders[1]["island"] == "", "旅人站在主島，另一位在空中")
	_world.running = false
	_check(_world.history.take("起點", "home"), "建立快照")
	_shift(home, LabSpace.far(0, 0, -90), 0.8, rider)
	tow.place = LabSpace.far(5, 3, -4)
	tow.settle_transform(_world.space)
	var plan: Dictionary = _world.history.preview("起點", true)
	_check((plan.get("blocked_by", []) as Array).has("tow"), "預覽指出原位被南島占住")
	_check(LabSpace.distance(home.place, LabSpace.far(0, 0, -90)) < 0.001, "預覽不移動主島")
	_world.helm.throttle = 1.0
	_world.helm.sail_to(LabSpace.far(0, 0, -400))
	var done: Dictionary = _world.history.restore("起點", true)
	home = _world.island("home")
	_check(done["refuse"] == "" and not _world.impact._contact(tow, home).is_finite(), "還原後兩座島不重疊")
	_check(LabSpace.distance(tow.place, LabSpace.far(5, 3, -4)) < 0.001, "快照外的島不被移動")
	_check(LabSpace.distance(home.place, LabSpace.far(0, 0, 0)) < 60.0 and absf(home.yaw) < 0.001, "主島停在原位附近")
	_check(home.to_island(rider.global_position).distance_to(spot) < 0.2, "旅人跟主島一起還原")
	_check(loose.global_position.distance_to(Vector3(0, 90, 0)) < 0.001, "空中的旅人不被帶走")
	_check(not _world.helm.is_sailing() and _world.helm.throttle == 0.0, "還原位置後不再沿舊航線前進")
	_check(_world.history.undo() == "", "可以取消完整還原")
	home = _world.island("home")
	_check(LabSpace.distance(home.place, LabSpace.far(0, 0, -90)) < 0.001 and home.to_island(rider.global_position).distance_to(spot) < 0.2, "取消後主島與旅人一起回去")
	tow.place = LabSpace.far(0, 0, 60)
	tow.settle_transform(_world.space)
	done = _world.history.restore("起點", true)
	home = _world.island("home")
	_check((done.get("blocked_by", ["?"]) as Array).is_empty() and LabSpace.distance(home.place, LabSpace.far(0, 0, 0)) < 0.001, "原位空著時回到準確位置")
	_check(home.to_island(rider.global_position).distance_to(spot) < 0.2, "回到準確位置時旅人仍在島上")
	_check(_world.history.restore("起點")["refuse"] == "", "只還原地貌")
	_shift(home, LabSpace.far(120, 4, 0), -0.5, rider)
	_check(_world.history.undo() == "", "開走後取消地貌還原")
	home = _world.island("home")
	_check(LabSpace.distance(home.place, LabSpace.far(120, 4, 0)) < 0.01 and absf(home.yaw + 0.5) < 0.001, "取消地貌還原不會把島拉回舊位置")
	_check(home.to_island(rider.global_position).distance_to(spot) < 0.2, "取消地貌還原時旅人仍在島上")
	_world.queue_free()
	rider.queue_free()
	loose.queue_free()
	await _ticks(2)
	_check(await _walker() == true, "真正的旅人驗證執行到最後")
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _walker() -> bool:
	var scene: LabScene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_world = scene.world
	await _ticks(90)
	var walker: Player = scene.player
	var home: LabIsland = _world.island("home")
	_check(walker.is_on_floor() and _world.riders[0]["island"] == "home", "旅人站穩在主島")
	var spot: Vector3 = home.to_island(walker.global_position)
	_shift(home, LabSpace.far(0, 8, -120), 0.4, walker)
	await _ticks(30)
	_check(_world.history.restore("起點", true)["refuse"] == "", "完整還原試做場景")
	var lowest: float = INF
	for i: int in 90:
		await physics_frame
		lowest = minf(lowest, _world.island("home").to_island(walker.global_position).y)
	home = _world.island("home")
	print("WALKER restore low ", lowest - spot.y, " off ", home.to_island(walker.global_position).distance_to(spot))
	_check(walker.is_on_floor() and _world.riders[0]["island"] == "home" and home.to_island(walker.global_position).distance_to(spot) < 0.6, "還原後旅人仍站在原來的位置")
	_check(_world.history.undo() == "", "取消完整還原試做場景")
	lowest = INF
	for i: int in 90:
		await physics_frame
		lowest = minf(lowest, _world.island("home").to_island(walker.global_position).y)
	home = _world.island("home")
	print("WALKER undo ms ", snappedf(_world.history.last_ms, 0.1), " low ", lowest - spot.y, " off ", home.to_island(walker.global_position).distance_to(spot))
	_check(walker.is_on_floor() and _world.riders[0]["island"] == "home" and home.to_island(walker.global_position).distance_to(spot) < 0.6, "取消後旅人仍站在原來的位置")
	_check(lowest > spot.y - 0.3, "取消後旅人不會先穿過地面")
	scene.queue_free()
	await _ticks(2)
	return true
