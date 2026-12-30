extends SceneTree

const LIMIT_MS: int = 100000

var _failed: int = 0
var _passed: int = 0
var _scene: LabScene


func _initialize() -> void:
	_run()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMIT_MS:
		print("RESULT timeout")
		quit(1)
	return false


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


func _press(action: String) -> void:
	(_scene.panel.buttons[action] as Button).pressed.emit()


func _earth() -> int:
	var total: int = 0
	for kind: int in _scene.world.store:
		total += int(_scene.world.store[kind])
	return total


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_scene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _ticks(60)
	await _buttons()
	await _surface()
	_scene.queue_free()
	await _ticks(3)
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _buttons() -> void:
	var world: LabWorld = _scene.world
	var worn: Dictionary = {}
	var frame := Rect2(Vector2.ZERO, _scene.get_viewport().get_visible_rect().size)
	var inside: bool = true
	for action: String in _scene.panel.buttons:
		var button: Button = _scene.panel.buttons[action]
		worn[button.get_meta(&"glyph")] = true
		inside = inside and button.is_visible_in_tree() and frame.encloses(button.get_global_rect()) and button.accessibility_name != ""
	var missing: Array = SoftTheme.INDEX.REGIONS.keys().filter(func(id: String) -> bool: return id.begins_with("lab_") and id != "lab_day" and not worn.has(id))
	_check(missing.is_empty(), "20 枚實驗島圖示都有可按的按鈕 " + str(missing))
	_check(inside, "按鈕都在畫面內，並有名稱")
	_press("hour")
	_check(_scene.weather.phase() == "night" and _scene.panel.buttons["hour"].get_meta(&"glyph") == "lab_day", "入夜後換成天亮按鈕")
	await _ticks(2)
	_check(is_equal_approx(_scene.sky.light_energy, LabSkyBody.NIGHT["energy"]), "天體跟著日夜改變光照")
	_press("hour")
	await _ticks(2)
	_check(is_equal_approx(_scene.sky.light_energy, LabSkyBody.DAY["energy"]), "天亮後天體變回日間光照")
	var land: LabIsland = world.island("home")
	var wet: int = world.water_total()
	_scene.player.global_position = land.to_scene(Vector3(-9, land.volume.top_at(Vector3(-9, 0, 4)) + 3.0, 4))
	_press("spill")
	_check(_scene.note.begins_with("排掉") and world.water_total() == wet, "排水扣湖水，總量不變")
	_press("core")
	await _ticks(30)
	_check(land.to_island(_scene.player.global_position).distance_to(land.core_at) < 5.0 and _scene.player.is_on_floor(), "回到核心旁站穩")
	_scene.chart.selected = "isle"
	_press("link")
	_check(world.links.links.size() == 1 and _scene.note.contains("已連接"), "連接目的島")
	_press("untie")
	_check(world.links.links.is_empty(), "解除連接")
	_press("bridge")
	_press("rope")
	_check(world.links.links.size() == 2, "架橋與繫繩")
	_press("untie")
	_press("untie")
	_press("helm")
	_check(_scene.driving, "駕駛")
	_press("sail")
	_check(world.helm.is_sailing() and not _scene.driving, "出航")
	_press("anchor")
	_check(not world.helm.is_sailing(), "停駐")
	_press("drift")
	_check(world.helm.home == "", "漂移時放開駕駛")
	_press("helm")
	_check(world.helm.home == "home" and _scene.driving, "再次駕駛")
	_press("anchor")
	_press("fuse")
	_check(_scene.note.contains("靠近"), "距離不足時不融合")
	var isle: LabIsland = world.island("isle")
	var ends: Array[Vector3] = world.growth.closest(land, isle)
	isle.place = LabSpace.moved(isle.place, (ends[0] - ends[1]).normalized() * maxf(ends[0].distance_to(ends[1]) - 5.0, 0.0))
	isle.settle_transform(world.space)
	_press("fuse")
	_check(world.growth.near.size() == 1 and _scene.note == "開始融合", "靠近後開始融合")
	_press("snapshot")
	_press("preview")
	_check(_scene.note.contains("我的快照"), "預覽快照")
	_press("restore")
	_check(_scene.note.contains("已還原"), "確認還原")
	_press("cut")
	_check(_earth() > 0, "挖掘取得材料")
	_press("fill")
	_press("separate")
	_check(world.islands.size() == 5, "切成兩島")
	_press("land")
	_check(_scene.note == "先飛到天體上" and not _scene.on_sky(), "未到訪前不能直接登陸")
	_press("orbit")
	_check(_scene.note.begins_with("天體距離"), "面向天體")


func _surface() -> void:
	var sky: LabSkyBody = _scene.sky
	var player: Player = _scene.player
	_scene._put_player(sky.landing_point() + Vector3.UP * 0.4)
	await _ticks(60)
	_check(sky.reached and player.is_on_floor() and _scene.on_sky(), "飛抵後站上天體並解鎖固定點")
	_press("cut")
	_check(_scene.note == LabSkyBody.KEPT and sky.dents.is_empty(), "降落點不能挖")
	var middle: Vector3 = _scene.world.space.to_scene(sky.place)
	var spot: Vector3 = sky.surface_point(middle + Vector3(24.0, 116.0, 6.0))
	_scene._put_player(spot + Vector3.UP * 0.6)
	await _settled()
	await _ticks(30)
	var aim: Vector3 = _scene._aim()
	var before: Vector3 = sky.surface_point(aim)
	var had: int = _earth()
	_press("cut")
	_check(_scene.note == "" and _earth() - had == LabSkyBody.dent_units(LabScene.DENT, LabSkyBody.DENT_STEP), "挖天體取得等量材料")
	await _settled()
	_check(_hit(aim).distance_to(before) > 1.0 and _hit(aim).distance_to(sky.surface_point(aim)) < 0.5, "挖過的地面與碰撞一起下陷")
	_press("fill")
	_check(sky.dents.is_empty() and _earth() == had, "填回後材料與地面都復原")
	await _settled()
	_check(_hit(aim).distance_to(before) < 0.3, "填回後碰撞恢復")
	_scene.world.earn({LabVolume.STONE: LabScene.BLOCK_UNITS})
	had = _earth()
	aim = _scene._aim()
	_scene.act("block")
	_check(sky.pieces.size() == 1 and _earth() == had - LabScene.BLOCK_UNITS, "放石塊會用掉材料")
	await _ticks(2)
	_check(_hit(aim).distance_to(middle) > sky.surface_point(aim).distance_to(middle) + 0.3, "石塊有碰撞")
	_check(sky.dig(aim, LabScene.DENT)["refuse"] == "這裡有建物", "有建物的地方不能挖")
	var other: Vector3 = sky.surface_point(middle + Vector3(10.0, 116.0, 24.0))
	_check(sky.dig(other, 2.4)["refuse"] == "", "另挖一處")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_scene.world.export_state()))
	sky.unbuild(sky.pieces.keys()[0])
	_check(sky.fill(other, 2.4, 1000000)["refuse"] == "" and sky.dents.is_empty(), "清空後再讀檔")
	_check(_scene.world.import_state(saved) and sky.pieces.size() == 1 and sky.dents.size() == 1, "讀檔後坑與建物都在")
	_check(not sky.import_state({"body_id": sky.body_id, "reached": true, "place": [0, 0, 0], "dents": [["x"]]}) and sky.dents.size() == 1, "壞資料不影響原本內容")
	_press("core")
	await _ticks(30)
	_check(not _scene.on_sky(), "回到主島核心")
	_press("land")
	await _settled()
	await _ticks(30)
	_check(_scene.on_sky() and player.is_on_floor(), "到訪後可直接登陸固定點")


func _settled() -> void:
	for i: int in 400:
		await physics_frame
		if _scene.sky.is_settled() and _scene.sky._chunks.size() > 0:
			break
	await _ticks(2)


func _hit(at: Vector3) -> Vector3:
	var up: Vector3 = _scene.sky.up_at(at)
	var query := PhysicsRayQueryParameters3D.create(at + up * 5.0, at - up * 6.0, 1, [_scene.player.get_rid()])
	return root.world_3d.direct_space_state.intersect_ray(query).get("position", Vector3.INF)
