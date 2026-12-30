extends SceneTree

var _out: String = ""


func _initialize() -> void:
	_run()


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _shot(title: String) -> void:
	await _ticks(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(title + ".png"))


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	await _ticks(120)
	var game: Gameplay = scene.gameplay
	var isle: ShapeIsle = game.shape
	var land: LabIsland = isle.root_land()
	game._place_player(land.to_scene(Vector3(8, land.volume.top_at(Vector3(8, 0, 12)) + 0.2, 12)), 0.0, false)
	scene.follow.yaw = 0.5
	await _ticks(200)
	await _shot("01_isle")
	game.dig.dig()
	await _ticks(100)
	await _shot("02_dug")
	game._place_player(isle.landing_point(), 0.0, false)
	await _ticks(60)
	await _shot("03_core")
	game.hud._on_context_down()
	await _ticks(10)
	await _shot("04_panel")
	game.hud._shape.actions["preview"].pressed.emit()
	await _ticks(4)
	await _shot("05_preview")
	game.hud.go_back()
	game.hud._open_page(game.hud._map)
	game.hud._map.focus = Vector2(150, -40)
	game.hud._map.zoom = MapPanel.NEAR_ZOOM * 0.5
	await _ticks(10)
	await _shot("06_map")
	game.hud.go_back()
	var camera := Camera3D.new()
	camera.far = 1500.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(camera)
	camera.look_at_from_position(land.to_scene(Vector3(34, 26, 40)), land.to_scene(Vector3(0, -2, 0)))
	camera.make_current()
	await _shot("07_whole")
	scene.queue_free()
	await _ticks(3)
	var lab: LabScene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	await _ticks(100)
	(lab.follow.get_node("Camera3D") as Camera3D).make_current()
	await _shot("10_lab")
	lab.act("orbit")
	lab.follow.pitch = 0.25
	lab.follow.snap()
	lab.player.visual.visible = false
	await _shot("11_lab_sky")
	lab.act("hour")
	await _ticks(400)
	await _shot("12_lab_night")
	lab.act("hour")
	lab.player.visual.visible = true
	lab._put_player(lab.sky.landing_point() + Vector3.UP * 0.4)
	await _ticks(100)
	var middle: Vector3 = lab.world.space.to_scene(lab.sky.place)
	lab._put_player(lab.sky.surface_point(middle + Vector3(24, 116, 6)) + Vector3.UP * 0.6)
	await _ticks(200)
	lab.act("cut")
	await _ticks(60)
	lab.follow.pitch = -0.6
	lab.player.visual.global_rotation.y += 1.2
	lab.world.earn({LabVolume.STONE: 2550})
	lab.act("block")
	await _ticks(60)
	await _shot("13_sky_dug")
	quit()
