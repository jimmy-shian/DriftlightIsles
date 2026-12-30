extends SceneTree

const DT: float = 1.0 / 60.0

var _failed: int = 0
var _world := Node3D.new()
var _player := Player.new()
var _fishing := FishingSystem.new()
var _view := FishingView.new()
var _sky := DayWeather.new()


func _initialize() -> void:
	await process_frame
	root.add_child(_world)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_fishing.player = _player
	_fishing.sky = _sky
	_world.add_child(_fishing)
	_fishing.set_physics_process(false)
	_view.player = _player
	_view.fishing = _fishing
	_world.add_child(_view)
	_view.set_process(false)
	_fishing._random.seed = 4
	for test: String in ["_banks", "_habitats", "_line", "_choice"]:
		if await call(test) != true:
			_check(false, test + " 未執行完")
		if _failed > 0:
			break
	_sky.free()
	_world.queue_free()
	await process_frame
	print("TEST_FISHING_WATER ", "PASSED" if _failed == 0 else "FAILED %d" % _failed)
	quit(mini(_failed, 1))


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_failed += 1


func _banks() -> bool:
	var puddle := WaterBody.new()
	puddle.built = false
	puddle.radius = 2.0
	_world.add_child(puddle)
	_check(not _fishing.cast(), "沒有種源的封閉水窪不能釣魚")
	_fishing.load_spots({"fishing_spots": [{"center": [0, 0, -2], "radius": 1.0}]})
	_player.position.y = -1.5
	_check(not _fishing.cast(), "已知釣點不允許站在深水下拋竿")
	_player.position.y = 0.2
	_player.camera_yaw = deg_to_rad(FishingSystem.CAST_SIDE_DEGREES)
	_fishing._add_water(Vector3(0, 0, -2), "pond")
	_fishing._add_water(Vector3(0, 0, -4.5), "stream")
	_fishing._add_water(Vector3(0, 0, -3.5), "stream")
	_check(_fishing.cast() and _fishing.spot["habitat"] == "stream", "池岸拋到溪口採用落水處棲地")
	_fishing.cancel()
	var bank := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	bank.add_child(shape)
	bank.position = Vector3(0, 0, -4.5)
	_world.add_child(bank)
	await physics_frame
	await physics_frame
	_check(_fishing.cast() and _fishing.bobber_target.z == -3.5, "避開藏在岸下的水面")
	_fishing.cancel()
	bank.position.z = -3.0
	await physics_frame
	await physics_frame
	_check(_fishing.cast() and _fishing.reel_target.z < -3.5, "收線遇到中間的堤岸先停下")
	_fishing.cancel()
	bank.queue_free()
	await physics_frame
	return true


func _habitats() -> bool:
	var orange: Dictionary = FishingSystem.SPECIES[1]
	var green: Dictionary = FishingSystem.SPECIES[2]
	var violet: Dictionary = FishingSystem.SPECIES[3]
	_sky.time_choice = "day"
	_sky.weather = "clear"
	var orange_day: float = _fishing._weight(orange, "pond")
	var violet_day: float = _fishing._weight(violet, "pond")
	var green_clear: float = _fishing._weight(green, "spring")
	_sky.time_choice = "dusk"
	_sky.weather = "rain"
	_check(_fishing._weight(orange, "pond") < orange_day and _fishing._weight(violet, "pond") > violet_day, "日夜改變魚種比重")
	_check(_fishing._weight(green, "spring") > green_clear and _fishing._weight(green, "pond") == 0.0, "降雨不跨越棲地限制")
	var school := FishSchool.new()
	school.mesh_path = FishingView.DIR + "fish_2.glb"
	school.position = _fishing.bobber_target + Vector3.DOWN
	_world.add_child(school)
	var nearby: float = _fishing._weight(green, "stream")
	school.position.x += 100.0
	_check(nearby > _fishing._weight(green, "stream"), "附近同種魚群會提高咬鉤比重")
	return true


func _line() -> bool:
	_check(_fishing.cast(), "可以重新拋竿")
	_fishing._physics_process(FishingSystem.CAST_TIME)
	_view._process(DT)
	_check(_view._ripple.visible and not _view._fish.visible, "落水後只有漣漪")
	_fishing._physics_process(6.0)
	_view._process(DT)
	_check(_fishing.phase == FishingSystem.Phase.BITE and _view._fish.visible and _view._fish.mesh != null, "咬鉤可見魚身")
	_fishing._physics_process(FishingSystem.BITE_WINDOW)
	_fishing.press()
	_check(_fishing.phase == FishingSystem.Phase.WAITING and not _view._fish.visible, "剛錯過咬鉤的點按不誤收竿")
	_fishing._physics_process(5.0)
	_fishing.press()
	_fishing._physics_process(0.8)
	var taut: float = _fishing.tension
	_fishing.release_press()
	_fishing._physics_process(0.25)
	_check(not _fishing.reeling and _fishing.tension < taut, "鬆開時魚線張力下降")
	for i: int in 1000:
		if _fishing.phase != FishingSystem.Phase.REELING:
			break
		if _fishing.surging():
			_fishing.release_press()
		else:
			_fishing.press()
		_fishing._physics_process(DT)
	_view._process(0.6)
	_check(_fishing.phase == FishingSystem.Phase.CAUGHT and not _view._rod.visible, "完成收線並收好釣具")
	return true


func _choice() -> bool:
	_fishing.release_press()
	_fishing.cancel()
	_check(_fishing.phase == FishingSystem.Phase.CAUGHT and _fishing.bag.is_empty(), "鬆手或取消不代替玩家選擇")
	_fishing.let_go()
	_view._process(0.2)
	_check(not _fishing.is_busy() and _view._fish.visible and _fishing.bag.is_empty(), "放生立刻解鎖，不增加收納數")
	_view._process(0.4)
	_check(not _view._fish.visible and _view._ripple.visible, "魚回到水面後留下漣漪")
	_check(_fishing.cast() and not _view._ripple.visible, "放生動畫途中可立即再拋竿")
	_fishing._enter(FishingSystem.Phase.CAUGHT)
	_fishing.keep()
	_fishing.keep()
	_fishing.let_go()
	_check(_fishing.bag == {_fishing.species["id"]: 1} and not _view._returning, "多指連按只收納一次，沒有額外放生動畫")
	return true
