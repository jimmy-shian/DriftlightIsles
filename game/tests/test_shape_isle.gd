extends SceneTree

const LIMIT_MS: int = 150000
const PATH: String = "user://shape_test/save.json"

var _failed: int = 0
var _checks: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _isle: ShapeIsle
var _player: Player


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMIT_MS:
		print("TEST_SHAPE_ISLE FAILED timeout")
		quit(1)
	return false


func _check(what: String, good: bool, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failed += 1
		print("FAIL ", what, " ", detail)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = PATH
	root.add_child(_scene)
	await _ticks(40)
	_game = _scene.gameplay
	_game.snapshot_seconds = 0.0
	_isle = _game.shape
	_player = _scene.player


func _stand(local: Vector3) -> void:
	var land: LabIsland = _isle.root_land()
	land.finish_now()
	local.y = land.volume.top_at(local) + 0.15
	_game._place_player(land.to_scene(local), 0.0, false)
	await _ticks(30)


func _work(fill: bool) -> bool:
	var started: bool = _game.dig.fill() if fill else _game.dig.dig()
	for i: int in 90:
		await physics_frame
		if not _game.dig.busy():
			break
	for i: int in 120:
		await physics_frame
		if _player.state == Player.State.GROUND and _player.is_on_floor():
			break
	await _ticks(10)
	return started


func _mass() -> int:
	var total: int = _isle.land_world.earth_total()
	for kind: String in ShapeIsle.EARTH.values():
		total += _game.inventory.count(kind) * ShapeIsle.LUMP
	return total


func _run() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	for name: String in DirAccess.get_files_at(PATH.get_base_dir()):
		DirAccess.remove_absolute(PATH.get_base_dir().path_join(name))
	await _open()
	await _place()
	await _digging()
	await _water()
	await _panel()
	await _sailing()
	await _saving()
	_scene.queue_free()
	await _ticks(3)
	print("TEST_SHAPE_ISLE ", "PASSED " if _failed == 0 else "FAILED ", _checks, " failures=", _failed)
	quit(1 if _failed > 0 else 0)


func _place() -> void:
	var land: LabIsland = _isle.root_land()
	var edge: float = 0.0
	for i: int in 24:
		var out: float = 40.0
		while out > 0.0 and is_nan(land.volume.top_at(Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 24.0) * out)):
			out -= 0.5
		edge += out / 12.0
	_check("試驗島直徑約 50 公尺", edge > 42.0 and edge < 56.0, edge)
	_check("主島仍是原本的網格", _scene.world.get_node_or_null("solid_home") != null)
	for berth: String in ShapeIsle.BERTHS:
		var at: Vector3 = ShapeIsle.BERTHS[berth]["at"] + land.middle
		for fence: Vector4 in _isle.land_world.fences:
			_check("泊位與其他島保持距離 " + berth, at.distance_to(Vector3(fence.x, fence.y, fence.z)) > fence.w + land.reach, [berth, fence])
		_check("泊位在飛行範圍內 " + berth, Vector2(at.x, at.z).length() + land.reach < ShapeIsle.BOUND)
	await _stand(Vector3(6, 0, 6))
	_check("旅人站在試驗島", _player.is_on_floor() and _isle.land_world.riders[0]["island"] == ShapeIsle.ROOT)
	_check("發現試驗島", _game.discovery.known(ShapeIsle.RECORD))


func _digging() -> void:
	var land: LabIsland = _isle.root_land()
	var mass: int = _mass()
	var had: int = _game.inventory.count("soil")
	_game.dig.refused.connect(func(why: String) -> void: print("REFUSED ", why, " ", _player.state, " ", _isle.root_land().to_island(_player.global_position)))
	_check("試驗島提供挖地", _game.dig.context() == "dig")
	for i: int in 3:
		_check("挖地", await _work(false))
		_player.visual.global_rotation.y += 1.3
	_check("土進背包", _game.inventory.count("soil") > had, _game.inventory.count("soil"))
	_check("不產生固定島的坑", _game.dig.pits.pits.is_empty())
	_check("土量守恆", _mass() == mass, [_mass(), mass])
	_check("可以填回", _game.dig.can_fill(), [_player.state, _isle.earth_ready(), _isle.land_at(_player.global_position)])
	_check("填回", await _work(true))
	_check("填回後土量守恆", _mass() == mass, [_mass(), mass])
	await _stand(Vector3(land.core_at.x + 3.0, 0, land.core_at.z))
	_player.visual.global_rotation.y = PI * 0.5
	_check("核心旁不能挖", not _game.dig.dig() and _isle.refusal(land.to_scene(land.core_at)) == ShapeIsle.NO_DIG)


func _water() -> void:
	var land: LabIsland = _isle.root_land()
	for i: int in 240:
		land.water.step()
	land.water._drawn_at = -1
	land.water.redraw()
	land.pool.refresh()
	var deep: Vector3 = land.to_scene(land.pool.deepest)
	_game._place_player(deep + Vector3.DOWN * 0.8, 0.0, false)
	await _ticks(40)
	_check("可以在島上的湖游泳", _player.in_water() and _player.water == land.pool, _player.state)
	var bank := Vector3.INF
	for step_at: int in range(0, 60):
		var spot: Vector3 = land.pool.deepest + Vector3(step_at * 0.25, 0, 0)
		if land.water.depth_at(spot) <= 0.0:
			bank = spot + Vector3(0.7, 0, 0)
			break
	await _stand(bank)
	await _ticks(12)
	_player.camera_yaw = PI * 0.5
	_check("湖邊可以釣魚", _game.fishing.is_near() and _game.fishing.cast(), [_player.state, bank, _game.fishing.near_spot()])
	_game.fishing.cancel()
	_check("魚群在湖裡", land.pool.school != null)


func _panel() -> void:
	var land: LabIsland = _isle.root_land()
	await _stand(Vector3(land.core_at.x + 2.6, 0, land.core_at.z))
	await _ticks(4)
	_check("核心旁顯示駕駛", _game.hud.context_kind == "helm", _game.hud.context_kind)
	_game.hud._on_context_down()
	await _ticks(3)
	var panel: ShapePanel = _game.hud._shape
	_check("開啟駕駛頁", panel.visible and _game.hud.overlay_open())
	var frame := Rect2(Vector2.ZERO, _game.get_viewport().get_visible_rect().size)
	_check("駕駛頁在畫面內", frame.encloses(panel.get_global_rect()), panel.get_global_rect())
	_check("還原前要先預覽", panel.actions["restore"].disabled)
	var before: PackedByteArray = land.volume.data.duplicate()
	panel.actions["preview"].pressed.emit()
	_check("預覽說明還原量", panel.note.text.contains("補回") and not panel.actions["restore"].disabled, panel.note.text)
	panel.actions["restore"].pressed.emit()
	land = _isle.root_land()
	_check("還原地貌", land.volume.data != before and panel.note.text == "已還原", panel.note.text)
	_check("可取消還原", not panel.actions["undo"].disabled)
	panel.actions["undo"].pressed.emit()
	land = _isle.root_land()
	_check("取消還原", land.volume.data == before and panel.note.text == "已取消還原", panel.note.text)
	panel.actions["forward"].button_down.emit()
	await _ticks(90)
	_check("按住前進時島會移動", _isle.root_land().drift.length() > 0.5)
	panel.actions["forward"].button_up.emit()
	panel.actions["anchor"].pressed.emit()
	await _ticks(2)
	_check("停駐", _isle.root_land().drift == Vector3.ZERO)
	_check("離開泊位後各地都可選", not panel.actions["sail_east"].disabled)
	panel.actions["sail_wetland"].pressed.emit()
	_check("選擇目的地後出航", _isle.land_world.helm.is_sailing() and panel.note.text == "航向濕地島旁", panel.note.text)
	_game.hud.go_back()
	await _ticks(2)


func _sailing() -> void:
	await _ticks(20)
	var spot: Vector3 = _isle.root_land().to_island(_player.global_position)
	var closest: float = INF
	var slip: float = 0.0
	for i: int in 60 * 70:
		await physics_frame
		var land: LabIsland = _isle.root_land()
		var middle: Vector3 = land.to_scene(land.middle)
		for fence: Vector4 in _isle.land_world.fences:
			closest = minf(closest, middle.distance_to(Vector3(fence.x, fence.y, fence.z)) - fence.w - land.reach)
		slip = maxf(slip, land.to_island(_player.global_position).distance_to(spot))
		if _isle.berth != "":
			break
	print("SAIL closest ", closest, " slip ", slip)
	_check("抵達濕地島旁", _isle.berth == "wetland", [_isle.berth, _isle.bound_for, _isle.root_land().place])
	_check("航行中不碰到其他島", closest > 0.0, closest)
	_check("航行中旅人留在原位", slip < 0.3 and _player.is_on_floor(), slip)
	var before: Vector3 = _isle.root_land().to_scene(Vector3.ZERO)
	_isle.land_world.helm.take(ShapeIsle.ROOT)
	var toward: Vector3 = _scene.world.isles.center("wetland") - before
	_isle.land_world.helm.sail_to(LabSpace.far(before.x + toward.x, before.y + toward.y, before.z + toward.z))
	for i: int in 60 * 40:
		await physics_frame
		if not _isle.land_world.helm.is_sailing():
			break
	var land: LabIsland = _isle.root_land()
	_check("固定島擋住時停下", not _isle.land_world.helm.is_sailing() and land.to_scene(land.middle).distance_to(_scene.world.isles.center("wetland")) > 54.0 + land.reach - 2.0, land.to_scene(land.middle).distance_to(_scene.world.isles.center("wetland")))
	_game.build._add_entry("raw_stone", land.to_scene(Vector3(6, land.volume.top_at(Vector3(6, 0, 6)), 6)), 0, 1)
	_check("有建物時不出航", _isle.loaded() and _isle.sail("east") == ShapeIsle.LOADED and not _isle.land_world.helm.is_sailing())
	_game.build._restore([])


func _saving() -> void:
	var land: LabIsland = _isle.root_land()
	var place: PackedFloat64Array = land.place.duplicate()
	var shape: PackedByteArray = land.volume.data.duplicate()
	var water: int = _isle.land_world.water_total()
	await _ticks(30)
	var spot: Vector3 = land.to_island(_player.global_position)
	_check("存檔", _game.save())
	var text: String = FileAccess.get_file_as_string(PATH)
	print("SAVE bytes ", text.length(), " islands ", JSON.stringify(_isle.export_state()).length())
	var broken: Dictionary = JSON.parse_string(JSON.stringify(_isle.export_state()))
	broken["islands"][0]["terrain"]["data"] = "AAAA"
	_isle.import_state(broken)
	_isle.import_state([])
	_check("壞資料不影響試驗島", _isle.root_land() == land and land.volume.data == shape)
	var problem: String = SaveTransfer.write_world("user://shape_test/out.json", _game._raw)
	var read: Dictionary = SaveTransfer.read_world("user://shape_test/out.json")
	_check("匯出匯入保留試驗島", problem == "" and read["error"] == "" and (read["world"] as Dictionary).has("islands"), [problem, read["error"]])
	_scene.queue_free()
	await _ticks(4)
	await _open()
	land = _isle.root_land()
	_check("讀檔後位置相同", LabSpace.distance(land.place, place) < 0.01, [land.place, place])
	_check("讀檔後地形與水量相同", land.volume.data == shape and _isle.land_world.water_total() == water)
	_check("讀檔後旅人在島上原位", land.to_island(_player.global_position).distance_to(spot) < 0.5 and _player.is_on_floor(), [land.to_island(_player.global_position), spot])
