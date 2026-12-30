extends SceneTree

const SAVE: String = "user://test_home_life.json"

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	await _open()
	await _air_build()
	await _stocking()
	_wipe()
	print("TEST_HOME_LIFE ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = true
	_scene.save_path = SAVE
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	await _steps(45)


func _wipe() -> void:
	for path: String in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _air_build() -> void:
	var build: BuildSystem = _game.build
	_game._place_player(_scene.world.point("spawn") + Vector3.UP * 0.1, 0.0, false)
	await _steps(30)
	_game.inventory.add("plank")
	_game.hud.toggle_build()
	build.begin("floor_wood")
	await _steps(3)
	_player.intent.request_takeoff()
	await _steps(20)
	_player.intent.climb = 1.0
	await _steps(150)
	_player.intent.climb = 0.0
	await _steps(90)
	_check("升空後懸停", _player.state == Player.State.CLOSED_HOVER and _player.global_position.y > _scene.world.point("spawn").y + 7.0, [_player.state, _player.global_position])
	_check("起飛與懸停不取消手上的建材", build.active and build.current == "floor_wood", build.current)
	_check("在高處也找得到下方地面", build.valid and build._anchor.y < _player.global_position.y - 5.0, [build.placement_hint(), build._anchor])
	_check("懸停時可以放下", build.confirm() and build.count() == 1, build.count())
	_player.intent.climb = -1.0
	await _steps(30)
	_player.intent.climb = 0.0
	_player.intent.request_toggle_wing()
	await _steps(5)
	_check("展開斗篷保留手上的建材", _player.state == Player.State.OPEN_WING and build.current == "floor_wood" and build._ghost.get_child_count() > 0, [_player.state, build.current])
	await _steps(40)
	_player.intent.request_toggle_wing()
	await _steps(120)
	_check("收翼懸停後還是同一件建材", _player.state == Player.State.CLOSED_HOVER and build.current == "floor_wood", [_player.state, build.current])
	build.cancel()
	build.select_group(int(build._entries[0]["group"]))
	build.move_selected()
	_player.intent.request_toggle_wing()
	await _steps(20)
	_check("搬移中展翼不會把建材放回原處", _player.state == Player.State.OPEN_WING and build.current == "moving" and build.count() == 0, [_player.state, build.current, build.count()])
	_check("搬移中存檔仍保有建材", build.export_state().size() == 1)
	build.cancel()
	_check("取消搬移會放回原處", build.count() == 1, build.count())
	_game.hud.toggle_build()
	await _steps(5)
	_check("完成建造", not build.active)
	_game.hud.toggle_build()
	await _steps(10)
	_check("滑翔中開始建造會先收起斗篷", build.active and _player.is_flying() and _player.state != Player.State.OPEN_WING, _player.state)
	build.begin("bench")
	await _steps(120)
	_check("減速懸停後預覽還在", _player.state == Player.State.CLOSED_HOVER and build.current == "bench", [_player.state, build.current])
	_game.hud.toggle_build()
	build.import_state([])


func _pausing() -> void:
	var fishing: FishingSystem = _game.fishing
	_check("岸邊可以拋竿", fishing.cast())
	fishing.species = FishingSystem.SPECIES[0]
	fishing._enter(FishingSystem.Phase.BITE)
	_game.hud._open_page(_game.hud._bag_panel)
	await _steps(200)
	_check("開背包時咬鉤會等待", fishing.phase == FishingSystem.Phase.BITE)
	_game.hud.go_back()
	fishing.press()
	fishing.progress = 0.4
	_game.hud._open_page(_game.hud._bag_panel)
	await _steps(125)
	_check("開背包時收線不倒退", fishing.phase == FishingSystem.Phase.REELING and is_equal_approx(fishing.progress, 0.4), fishing.progress)
	_game.hud.go_back()
	await _steps(5)
	_check("關背包後繼續計時", fishing.progress < 0.4)
	fishing.cancel()
	await _steps(15)
	_check("水面露出時顯示釣魚", fishing.is_near())
	var lid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(15.0, 0.1, 15.0)
	shape.shape = box
	lid.add_child(shape)
	_scene.add_child(lid)
	lid.global_position = _player.global_position + Vector3.UP * 2.6
	await _steps(20)
	_check("水面全被蓋住時不顯示釣魚", not fishing.is_near())
	_game.hud._toast.hide()
	_check("硬拋會說明原因", not fishing.cast() and _game.hud._toast.visible)
	lid.queue_free()
	await _steps(20)
	_check("移開後恢復釣魚", fishing.is_near())
	var build: BuildSystem = _game.build
	build.set_active(true)
	build.begin("bench")
	_game.hud._toast.hide()
	_scene.follow.pitch = deg_to_rad(50.0)
	await _steps(10)
	build.aim_at(Vector2(root.size.x * 0.5, 2.0))
	_check("點天空會提示建材沒有移動", _game.hud._toast.visible and not build._fixed)
	build.set_active(false)
	var panel: SettingsPanel = _game.hud._settings_panel
	_game.settings.put("invert_pitch", true)
	panel.show_page(0)
	_check("俯仰反轉後說明跟著換", "俯衝爬升" in panel._help.text or "上推俯衝" in panel._help.text)
	_game.settings.put("invert_pitch", false)


func _bank() -> bool:
	for row: Array in _shore():
		_game._place_player(row[0], 0.0, false)
		await _steps(12)
		if _game.fishing.at_home_bank():
			return true
	return false


func _shore() -> Array:
	var spots: Array = []
	for x: int in range(-28, 36, 3):
		for z: int in range(-46, 2, 3):
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -20.0, z), 1)
			var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and (hit["position"] as Vector3).y > -0.6 and (hit["position"] as Vector3).y < 0.6:
				spots.append([(hit["position"] as Vector3) + Vector3.UP * 0.1])
	return spots


func _total(id: String) -> int:
	return int(_game.fishing.bag.get(id, 0)) + _game.fishing.home_count(id)


func _stocking() -> void:
	var fishing: FishingSystem = _game.fishing
	fishing.bag = {"fish_2": 3, "fish_0": 1}
	_game._place_player(_scene.world.point("spawn") + Vector3.UP * 0.1, 0.0, false)
	await _steps(20)
	_game._place_player(_scene.world.isles.spot("coldland", "landing") + Vector3.UP * 0.3, 0.0, false)
	await _steps(60)
	fishing.species = FishingSystem.SPECIES[3]
	fishing._enter(FishingSystem.Phase.CAUGHT)
	await _steps(2)
	_check("釣到時有養在家園的選項", _game.hud._house.is_visible_in_tree())
	_game.hud._house.pressed.emit()
	_game.hud._house.pressed.emit()
	_check("在外島直接送回家園，連點只送一尾", fishing.home_count("fish_3") == 1 and not fishing.is_busy() and not fishing.bag.has("fish_3"), fishing.export_home())
	fishing._hooked_home = "fish_3"
	fishing._enter(FishingSystem.Phase.CAUGHT)
	fishing.send_home()
	_check("家園的魚釣起再送回不增加", fishing.home_count("fish_3") == 1)
	_check("在外島也能從背包送回", _game.stock_home("fish_0") and fishing.home_count("fish_0") == 1 and _total("fish_0") == 1)
	var near: bool = await _bank()
	_check("找到池塘岸邊", near, _player.global_position)
	if not near:
		return
	_game.hud._open_page(_game.hud._bag_panel)
	_game.hud._bag_panel.show_category("fish")
	await _steps(2)
	_check("背包顯示放養按鈕", (_game.hud._bag_panel.stock_buttons["fish_2"] as Button).is_visible_in_tree() and not (_game.hud._bag_panel.stock_buttons["fish_1"] as Button).is_visible_in_tree())
	for i: int in 3:
		(_game.hud._bag_panel.stock_buttons["fish_2"] as Button).pressed.emit()
	_check("放養後總數不變", fishing.home_count("fish_2") == 3 and _total("fish_2") == 3 and _total("fish_0") == 1, [fishing.bag, fishing.export_home()])
	_check("沒有魚時不能再放", not _game.stock_home("fish_2") and fishing.home_count("fish_2") == 3)
	_game.hud.go_back()
	var pond: PondWater = _scene.world.pond
	await _steps(240)
	var dry: int = 0
	for school: FishSchool in fishing._schools.values():
		for at: Vector3 in school._at:
			var spot: Vector3 = school.to_global(at)
			if not pond.over_water(spot) or spot.y > pond.surface_y() - 0.2 or pond.depth_at(spot) < pond.surface_y() - spot.y:
				dry += 1
	_check("魚群留在水面以下", fishing._schools.size() == 3 and dry == 0, dry)
	fishing.bobber_target = fishing._schools["fish_2"].global_position
	fishing.species = FishingSystem.SPECIES[2]
	_check("放養的魚能在池塘咬鉤", fishing._weight(fishing.species, "pond") > 0.0)
	fishing._hooked_home = "fish_2"
	fishing._enter(FishingSystem.Phase.CAUGHT)
	fishing.let_go()
	_check("釣起再放回不改變數量", fishing.home_count("fish_2") == 3 and _total("fish_2") == 3)
	fishing._hooked_home = "fish_2"
	fishing._enter(FishingSystem.Phase.CAUGHT)
	fishing.keep()
	_check("釣起收納只移動一尾", fishing.home_count("fish_2") == 2 and _total("fish_2") == 3, [fishing.bag, fishing.export_home()])
	await _pausing()
	_check("存檔", _game.save())
	_scene.queue_free()
	await _steps(5)
	await _open()
	_check("重讀後魚還在池塘", _game.fishing.home_count("fish_2") == 2 and _total("fish_2") == 3 and _game.fishing._schools.size() == 3, [_game.fishing.bag, _game.fishing.export_home()])
