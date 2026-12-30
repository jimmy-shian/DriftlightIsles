extends SceneTree

var _scene: MilestoneOne
var _out: String


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 200000:
		quit(1)
	return false


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = ProjectSettings.globalize_path("res://").path_join("../build/capture/materials").simplify_path()
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	_scene.get_node("Meter").visible = false
	await _wait(90)
	var game: Gameplay = _scene.gameplay
	var build: BuildSystem = game.build
	var player: Player = _scene.player
	game.settings.put("time", "day")
	game.hints.visible = false
	var ray := PhysicsRayQueryParameters3D.create(Vector3(6, 120, 34), Vector3(6, -90, 34), 1)
	var yard: Vector3 = player.get_world_3d().direct_space_state.intersect_ray(ray)["position"]
	game._place_player(yard + Vector3.UP * 0.2, 0.0, false)
	_scene.follow.yaw = 0.0
	_scene.follow.distance = 8.0
	await _wait(60)
	player.camera_yaw = 0.0
	for i: int in 14:
		game.inventory.add("soil", {"origin": "home"})
	game.hud.toggle_build()
	game.hud._pick_tab(game.hud._raw_grid)
	build.begin("raw_soil")
	for column: int in 4:
		for level: int in column + 1:
			build._fixed = true
			build._fixed_point = Vector3(yard.x - 2.0 + column, yard.y, yard.z - 3.5)
			await _wait(3)
			print("SOIL ", column, " ", level, " ", build.confirm(), " ", build.placement_hint())
	build._fixed_point = Vector3(yard.x + 2.4, yard.y, yard.z - 3.5)
	await _wait(10)
	await _shot("soil_stack")
	build.begin("hut")
	build._fixed = true
	build._fixed_point = yard + Vector3(0.0, 0.0, -9.0)
	await _wait(10)
	await _shot("short")
	game.hud.confirm_build()
	await _wait(4)
	await _shot("short_pressed")
	for i: int in 6:
		game.inventory.add("wood", {"origin": "forest"})
		game.inventory.add("flower", {"origin": "home"})
	game.hud._toast.hide()
	build._fixed = true
	build._fixed_point = yard + Vector3(0.0, 0.0, -9.0)
	await _wait(10)
	await _shot("enough")
	print("HUT ", build.confirm(), " ", build.placement_hint())
	build.cancel()
	await _wait(10)
	await _shot("hut")
	build.select_group(int(build._entries[-1]["group"]))
	await _wait(6)
	await _shot("selected")
	build.save_plan()
	build.select_group(0)
	game.hud._pick_tab(game.hud._homes_grid)
	await _wait(6)
	await _shot("plans")
	game.hud.toggle_build()
	for i: int in 510:
		game.inventory.add("stone", {"origin": "forest" if i % 3 else "home"})
	game.hud._open_page(game.hud._bag_panel)
	game.hud._bag_panel.show_category("stone")
	await _wait(6)
	await _shot("bag")
	_scene.queue_free()
	await _wait(4)
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(view: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
