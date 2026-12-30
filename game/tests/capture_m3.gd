extends SceneTree

const SIZE := Vector2i(1560, 720)

var _scene: MilestoneOne
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _wait(90)
	var game: Gameplay = _scene.gameplay
	var player: Player = _scene.player
	game.settings.put("weather", "clear")
	game.settings.put("time", "day")
	await _shot("01_spawn")
	var stand: Vector3 = game.hud.instrument_point
	_put(stand + Vector3(0.0, 0.3, 2.2))
	_look(stand)
	await _wait(60)
	await _shot("02_instrument_prompt")
	game.hud.open_instrument()
	await _wait(20)
	await _shot("03_instrument")
	game.hud.toggle_settings()
	await _wait(20)
	await _shot("04_settings")
	game.hud.toggle_settings()
	var pool: Vector3 = game.pool.global_position
	_put(pool + Vector3(-28.0, 9.0, -12.0))
	_look(pool)
	_scene.follow.pitch = -0.45
	await _wait(10)
	player.intent.request_takeoff()
	await _wait(90)
	await _shot("05_pool_from_air")
	_put(pool + Vector3(0.0, -0.9, 0.0))
	player.velocity = Vector3.ZERO
	_scene.follow.pitch = -0.3
	await _wait(90)
	await _shot("06_swim")
	player.intent.request_jump()
	player.intent.climb = -1.0
	await _wait(60)
	player.intent.climb = 0.0
	_scene.follow.distance = 4.0
	_scene.follow.pitch = 0.05
	await _wait(60)
	await _shot("07_underwater")
	player.intent.climb = 1.0
	await _wait(90)
	player.intent.climb = 0.0
	await _wait(30)
	player.intent.request_takeoff()
	await _wait(12)
	_scene.follow.pitch = -0.25
	_scene.follow.distance = 7.0
	await _shot("08_leap")
	await _wait(40)
	player.intent.request_toggle_wing()
	player.intent.move = Vector2(0.0, 0.3)
	await _wait(60)
	await _shot("09_glide")
	player.intent.release_all()
	_put(_scene.world.point("spawn"))
	_scene.follow.distance = 5.5
	await _wait(60)
	game.settings.put("time", "night")
	await _wait(300)
	await _shot("10_night")
	game.settings.put("time", "dusk")
	game.settings.put("weather", "rain")
	await _wait(300)
	await _shot("11_dusk_rain")
	game.settings.put("time", "day")
	game.settings.put("weather", "petals")
	await _wait(240)
	await _shot("12_petals")
	var probe := PhysicsRayQueryParameters3D.create(Vector3(6, 120, 34), Vector3(6, -90, 34), 1)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(probe)
	_put((hit["position"] as Vector3) + Vector3.UP * 0.4)
	_scene.follow.yaw = 0.0
	_scene.follow.distance = 9.0
	await _wait(60)
	player.camera_yaw = 0.0
	game.hud.toggle_build()
	for i: int in 6:
		game.inventory.add("wood")
		game.inventory.add("flower")
	game.build.begin("hut")
	await _wait(40)
	await _shot("13_build")
	game.build.confirm()
	game.build.cancel()
	game.build.select_group(1)
	await _wait(30)
	await _shot("14_build_selected")
	quit()


func _put(at: Vector3) -> void:
	var player: Player = _scene.player
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.reset_physics_interpolation()
	_scene.follow.snap()


func _look(target: Vector3) -> void:
	var way: Vector3 = target - _scene.player.global_position
	_scene.follow.yaw = atan2(-way.x, -way.z)
	_scene.player.camera_yaw = _scene.follow.yaw
	_scene.player.visual.global_rotation.y = _scene.follow.yaw


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(view: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
	print("VIEW ", view, " ", _scene.player.global_position, " ", _scene.player.state)
