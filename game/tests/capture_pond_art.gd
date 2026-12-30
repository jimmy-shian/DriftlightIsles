extends SceneTree

# 在不存檔的主島以同一台攝影機比對放養前後的池水。
var _scene: MilestoneOne
var _folder: String
var _failed := false


func _initialize() -> void:
	_run()


func _run() -> void:
	if OS.get_cmdline_user_args().is_empty() or DisplayServer.get_name() == "headless":
		push_error("請在圖形模式以 -- 指定實拍資料夾")
		quit(1)
		return
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	seed(7)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	var game := _scene.gameplay
	game.sky.time_choice = "day"
	game.sky.weather_choice = "clear"
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := _scene.follow.get_node("Camera3D") as Camera3D
	await _wait(55)
	var pond_count := 0
	var opaque_count := 0
	for group: String in ["water", "falls"]:
		for part: MeshInstance3D in _scene.world.get_node(group).find_children("*", "MeshInstance3D", true, false):
			for i: int in part.mesh.get_surface_count():
				var mat := part.get_active_material(i) as ShaderMaterial
				if mat == null:
					continue
				if str(part.name).begins_with("pond"):
					_require(mat.shader == preload("res://shaders/home_pond.gdshader"), "主島池塘有獨立的透明材質")
					pond_count += 1
				elif mat.shader == preload("res://shaders/soft_water.gdshader"):
					opaque_count += 1
				else:
					_require(mat.shader != preload("res://shaders/home_pond.gdshader"), "透明材質限於主島池塘")
	_require(pond_count > 0 and opaque_count > 0, "池塘和其他水體可分辨")
	print("WATER materials pond=", pond_count, " opaque=", opaque_count)
	var fishing: FishingSystem = game.fishing
	fishing.bag = {"fish_0": 2, "fish_1": 3, "fish_2": 2, "fish_3": 7}
	var bank := await _bank()
	if not bank.is_finite():
		push_error("主島岸邊無法放養")
		quit(1)
		return
	var school := fishing._school_center()
	var target := _scene.world.pond.to_global(school)
	var away := (bank - target).normalized()
	var side := away.cross(Vector3.UP).normalized()
	camera.fov = 43
	camera.look_at_from_position(bank + Vector3.UP * 3.65 + away * 1.75 + side * 3.55, target.lerp(bank, 0.48))
	camera.reset_physics_interpolation()
	await _wait(12)
	game.hud._open_page(game.hud._bag_panel)
	game.hud._bag_panel.show_category("fish")
	await _wait(10)
	var pictures: Array[Texture2D] = []
	for btn: Button in game.hud._bag_panel.stock_buttons.values():
		_require(btn.icon != null and not pictures.has(btn.icon), "魚種專屬插畫 " + btn.accessibility_name)
		_require(btn.text.is_empty() and "送回家園" in btn.accessibility_name, "圖像送回家園，保留輔助名稱")
		pictures.append(btn.icon)
		_require(btn.is_visible_in_tree() and btn.size.y >= 96 and btn.size.x >= 96, "魚種按鈕範圍 " + btn.accessibility_name)
		print("FISH BUTTON ", btn.accessibility_name, " rect=", btn.get_global_rect())
	_require(pictures.size() == FishingSystem.SPECIES.size(), "所有魚種都有插畫")
	await _shot("bag_fish")
	game.hud.go_back()
	for layer: CanvasLayer in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			layer.visible = false
	await _shot("empty_pond")
	for i: int in 6:
		_require(game.stock_home("fish_3"), "放入第 %d 尾" % [i + 1])
	await _wait(60)
	await _shot("pond")
	var school_view := fishing._schools["fish_3"] as FishSchool
	target = school_view.global_position
	camera.look_at_from_position(target + Vector3(1.0, 3.35, 2.25), target)
	camera.reset_physics_interpolation()
	await _shot("pond_detail")
	camera.look_at_from_position(bank + Vector3.UP * 1.7 + side * 1.25, target)
	camera.reset_physics_interpolation()
	await _shot("bank")
	for id: String in ["fish_0", "fish_1", "fish_2"]:
		_require(game.stock_home(id), "試放其他魚種 " + id)
	game.hud.visible = true
	var panel := game.hud._bag_panel
	game.hud._open_page(panel)
	panel.show_category("fish")
	await _wait(10)
	var viewport := panel._stock.get_parent().get_parent() as ScrollContainer
	for btn: Button in panel.stock_buttons.values():
		_require(btn.is_visible_in_tree() and viewport.get_global_rect().encloses(btn.get_global_rect()), "放養後按鈕仍完整可見 " + btn.accessibility_name)
	_require(panel._counts[1].text == "1\n2\n1\n1" and panel._counts[2].text == "1\n1\n1\n6", "袋內與池中數量分欄")
	await _shot("stocked")
	game.hud.go_back()
	for i: int in 600:
		if game.dig.pits.is_idle():
			break
		await process_frame
	print("POND ART ", "FAILED" if _failed else "PASSED")
	_scene.queue_free()
	await _wait(4)
	quit(1 if _failed else 0)


func _bank() -> Vector3:
	var game := _scene.gameplay
	var space := _scene.get_world_3d().direct_space_state
	for x: int in range(-28, 36, 3):
		for z: int in range(-46, 2, 3):
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -20, z), 1))
			if hit.is_empty():
				continue
			var at: Vector3 = hit["position"]
			if absf(at.y) > 0.6:
				continue
			game._place_player(at + Vector3.UP * 0.1, 0.0, false)
			await _wait(12)
			if game.fishing.at_home_bank() and game.fishing._school_center().is_finite():
				return _scene.player.global_position
	return Vector3.INF


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(label: String) -> void:
	await _wait(6)
	await RenderingServer.frame_post_draw
	_require(root.get_texture().get_image().save_png(_folder.path_join(label + ".png")) == OK, label)
	print("VIEW ", label)


func _require(passed: bool, label: String) -> void:
	if not passed:
		_failed = true
		push_error(label)
