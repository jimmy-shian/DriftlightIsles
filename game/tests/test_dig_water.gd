extends SceneTree

## 可在 GL Compatibility 執行時以 -- 指定實拍目錄，無頭測試不寫圖。
var _scene: MilestoneOne
var _good: int = 0
var _failed: int = 0
var _camera: Camera3D
var _out: String = ""


func _initialize() -> void:
	_run()


func _check(value: bool, title: String) -> void:
	if value:
		_good += 1
		print("PASS ", title)
	else:
		_failed += 1
		print("FAIL ", title)


func _run() -> void:
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		_out = OS.get_cmdline_user_args()[0]
		root.size = Vector2i(1440, 810)
		root.content_scale_size = root.size
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	if not _scene.is_node_ready():
		await _scene.ready
	await _ticks(15)
	var game: Gameplay = _scene.gameplay
	var dig: DigSystem = game.dig
	var player: Player = _scene.player
	var pits: DigPits = dig.pits
	await _settle()
	_check(not pits._water_paint.shader.get_shader_uniform_list().is_empty(), "水窪材質可編譯")
	var spot := _find_spot()
	_check(spot.is_finite(), "找到可挖四層的地面")
	if not spot.is_finite():
		_finish()
		return
	var stance := spot + Vector3(0.0, 0.25, DigSystem.AHEAD)
	game._place_player(stance, 0.0, false)
	await _ticks(30)
	if _out != "":
		_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
		_scene.touch.visible = false
		_scene.get_node("Meter").visible = false
		game.hud.visible = false
		game.hints.visible = false
		_camera = _scene.follow.get_node("Camera3D")
		_camera.fov = 50.0
		_camera.look_at_from_position(spot + Vector3(3.4, 3.0, 3.2), spot + Vector3(0.0, 0.1, 0.4))
	_check(dig.dig() and dig._mark.visible and not dig.dig(), "第一鏟預覽，連點不重複")
	await _shot("dig_aim")
	player.global_position.x += 1.2
	await _ticks(55)
	_check(not dig.busy() and pits.pits.is_empty() and not dig._mark.visible, "收刀前走開不改地形")
	game._place_player(stance, 0.0, false)
	await _ticks(20)
	_check(dig.dig(), "取消後能再次挖地")
	game.hud.toggle_settings()
	await _ticks(50)
	_check(not dig.busy() and pits.pits.is_empty(), "開面板中止未落刀的操作")
	game.hud.go_back()
	await _ticks(10)
	_check(dig.dig(), "重新瞄準")
	game._place_player(stance, 0.0, false)
	await _ticks(55)
	_check(not dig.busy() and pits.pits.is_empty(), "傳送不留下延遲的挖地動作")
	_check(dig.dig(), "挖出窪地")
	await _settle()
	_check(pits._puddles.size() == 1 and WaterBody.find(self, spot) == null, "乾土不會觸發涉水")
	if pits._puddles.size() != 1:
		_finish()
		return
	var block := StaticBody3D.new()
	block.collision_layer = BuildSystem.PIECE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.25, 1.0)
	shape.shape = box
	block.add_child(shape)
	_scene.add_child(block)
	block.global_position = spot + Vector3.DOWN * 0.2
	await _ticks(4)
	_check(not dig.fill() and pits.pits.size() == 1, "回填不掩埋坑底建材")
	block.global_position = spot + Vector3.UP * 3.0
	await _ticks(4)
	pits.advance_water(15.0, true)
	_check(pits._puddles[0].volume == 0.0, "屋頂擋住雨水")
	block.queue_free()
	await _ticks(4)
	game.sky.weather_choice = "rain"
	await _ticks(50)
	pits.advance_water(5.0, true)
	await _ticks(35)
	_check(dig.water_changed and pits._puddles[0].volume > 0.0, "自然雨天積水並通知自動保存")
	var stored: float = pits._puddles[0].volume
	var line: float = pits._puddles[0].surface_y()
	_check(dig.dig(), "有水也能繼續往下挖")
	await _settle()
	_check(pits._puddles[0].volume >= stored and pits._puddles[0].surface_y() < line, "挖深保留水量且水位下降")
	game.sky.weather_choice = "clear"
	await _ticks(10)
	pits.advance_water(500.0, false)
	_check(pits._puddles[0].volume == 0.0 and WaterBody.find(self, spot) == null, "滲乾後解除涉水與水面")
	for i: int in 2:
		_check(dig.dig(), "加深至第 %d 層" % [i + 3])
		await _settle()
	game._place_player(spot + Vector3(0.0, 0.3, 2.15), 0.0, false)
	await _ticks(45)
	await _shot("dig_dry")
	game.sky.weather_choice = "rain"
	await _ticks(20)
	pits.advance_water(25.0, true)
	await _shot("dig_rain")
	var water: WaterBody = WaterBody.find(self, spot)
	_check(water != null and water.depth_at(spot) > 0.15, "積水範圍和深度由坑底決定")
	_check(WaterBody.find(self, spot + Vector3.RIGHT * 2.5) == null, "水面不溢到高處草地")
	_check(not game.fishing.is_near(), "無魚源水窪不列入釣點")
	pits.advance_water(500.0, true)
	_check(pits._puddles[0].surface_y() <= spot.y, "水位受最低坑緣限制")
	var full: float = pits._puddles[0].volume
	pits.advance_water(50.0, true)
	_check(is_equal_approx(full, pits._puddles[0].volume), "滿水後不再增加體積")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dig.export_state()))
	dig.import_state(saved)
	await _settle()
	_check(is_equal_approx(full, pits._puddles[0].volume) and WaterBody.find(self, spot) != null, "重讀存檔還原水量與實體範圍")
	(saved["pits"][0] as Array).resize(6)
	dig.import_state(saved)
	game.sky.weather_choice = "clear"
	await _settle()
	_check(pits._puddles[0].volume == 0.0, "舊版六欄存檔讀為乾土")
	pits.advance_water(20.0, true)
	var previous: float = pits._puddles[0].volume
	_check(dig.fill(), "濕地可填土")
	await _settle()
	_check(pits._puddles[0].volume > 0.0 and pits._puddles[0].volume <= previous, "回填不複製水量")
	for i: int in 3:
		_check(dig.fill(), "回填第 %d 層" % [3 - i])
		await _settle()
	_check(pits.pits.is_empty() and pits._puddles.is_empty() and WaterBody.find(self, spot) == null, "填平後清除地形、水面與涉水判定")
	_check(game.inventory.count("soil") + game.inventory.count("sand") == 0, "取消和回填後材料守恆")
	pits.set_level(pits.open(spot, "soil"), 4)
	await _settle()
	pits.set_level(pits.open(spot + Vector3.RIGHT * 2.3, "soil"), 4)
	await _settle()
	_check(pits._puddles.size() == 1 and pits._puddles[0].bed.members.size() == 2, "相接的坑口共用同一蓄水面")
	pits.advance_water(15.0, true)
	previous = pits._puddles[0].volume
	pits.set_level(1, 0)
	var kept: float = 0.0
	for row: Array in dig.export_state()["pits"]:
		kept += float(row[6])
	_check(is_equal_approx(kept, previous), "填平連通坑的同一刻存檔不漏水量")
	await _settle()
	_check(pits._puddles[0].bed.members.size() == 1 and pits._puddles[0].volume > previous * 0.8, "填回連通坑保留剩餘蓄水")
	pits.set_level(0, 0)
	await _settle()
	pits.set_level(pits.open(spot, "soil"), 1)
	await _settle()
	pits.set_level(pits.open(spot + Vector3.RIGHT * 1.7, "soil"), 4)
	await _settle()
	_check(pits._puddles.size() == 1 and pits._puddles[0].bed.members.size() == 2, "深淺坑相連")
	pits.advance_water(500.0, true)
	previous = pits._puddles[0].volume
	dig.import_state(JSON.parse_string(JSON.stringify(dig.export_state())))
	await _settle()
	_check(pits._puddles.size() == 1 and absf(pits._puddles[0].volume - previous) < previous * 0.01, "深淺相連的坑重讀後水量不變 %s %s" % [previous, pits._puddles[0].volume])
	_finish()


func _find_spot() -> Vector3:
	var spawn: Vector3 = _scene.world.point("spawn")
	for i: int in 200:
		var direction := Vector3(cos(i * 2.399), 0.0, sin(i * 2.399))
		var point := spawn + direction * (4.0 + sqrt(i) * 1.4)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 25.0, point + Vector3.DOWN * 30.0, 1)
		var hit := _scene.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and _scene.gameplay.dig.refusal(hit["position"], 4) == "":
			return hit["position"]
	return Vector3.INF


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _settle() -> void:
	var dig: DigSystem = _scene.gameplay.dig
	for i: int in 3000:
		if not dig.busy() and dig.pits.is_idle() and dig.pits.ready_at(_scene.player.global_position):
			break
		await process_frame
	await _ticks(6)


func _shot(title: String) -> void:
	if _out == "":
		return
	await _ticks(4)
	await RenderingServer.frame_post_draw
	var path: String = _out.path_join(title + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, path)


func _finish() -> void:
	print("DIG WATER passed ", _good, " failed ", _failed)
	quit(1 if _failed > 0 else 0)
