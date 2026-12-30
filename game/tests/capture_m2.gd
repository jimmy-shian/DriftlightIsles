extends SceneTree

const SIZE := Vector2i(1600, 900)

var _scene: MilestoneOne
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	_scene.get_node("Meter").visible = false
	await _wait(90)
	await _shot("play")
	var player: Player = _scene.player
	var build: BuildSystem = _scene.gameplay.build
	var spawn: Vector3 = _scene.world.point("spawn")
	var yard: Vector3 = Vector3(6.0, 0.0, 34.0)
	var probe := PhysicsRayQueryParameters3D.create(Vector3(yard.x, 120, yard.z), Vector3(yard.x, -90, yard.z), 1)
	var floor_hit := player.get_world_3d().direct_space_state.intersect_ray(probe)
	if floor_hit:
		yard = floor_hit.position
	player.global_position = yard + Vector3.UP * 0.5
	_scene.follow.snap()
	_scene.follow.yaw = 0.0
	_scene.follow.distance = 9.0
	await _wait(60)
	player.camera_yaw = 0.0
	build.set_active(true)
	for i: int in 6:
		_scene.gameplay.inventory.add("wood")
		_scene.gameplay.inventory.add("flower")
	build.begin("hut")
	await _wait(20)
	await _shot("build_preview")
	build.confirm()
	build.cancel()
	await _wait(20)
	await _shot("build_done")
	build.set_active(false)
	_scene.follow.distance = 5.5
	var fishing: FishingSystem = _scene.gameplay.fishing
	if not fishing.spots.is_empty():
		var spot: Dictionary = fishing.spots[0]
		var center: Vector3 = spot["center"]
		for step: int in 24:
			var at: Vector3 = center + Vector3(sin(step * TAU / 24.0), 0, cos(step * TAU / 24.0)) * (float(spot["radius"]) + 1.2)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120, at.z), Vector3(at.x, -90, at.z), 1)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit and hit.position.y > center.y - 0.3 and hit.position.y < center.y + 1.5:
				player.velocity = Vector3.ZERO
				player.global_position = hit.position + Vector3.UP * 0.2
				_scene.follow.snap()
				var toward: Vector3 = center - player.global_position
				_scene.follow.yaw = atan2(-toward.x, -toward.z)
				player.camera_yaw = _scene.follow.yaw
				player.visual.global_rotation.y = _scene.follow.yaw
				break
		await _wait(60)
		fishing.cast()
		await _wait(100)
		await _shot("fishing")
		for i in 900:
			if fishing.phase == FishingSystem.Phase.BITE:
				break
			await physics_frame
		fishing.press()
		await _wait(40)
		await _shot("reeling")
		fishing.progress = 0.99
		fishing.tension = 0.0
		fishing.press()
		await _wait(60)
		await _shot("caught")
		fishing.keep()
	player.intent.release_all()
	player.global_position = spawn + Vector3(0, 12, 0)
	player.intent.request_takeoff()
	await _wait(5)
	player.global_position = spawn + Vector3(0, 1, 0)
	player.intent.request_takeoff()
	await _wait(30)
	player.intent.climb = 1.0
	await _wait(150)
	player.intent.climb = 0.0
	player.intent.request_toggle_wing()
	player.intent.move = Vector2(0, 0.1)
	await _wait(60)
	await _shot("glide")
	player.intent.release_all()
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.touch.visible = false
	_scene.gameplay.hud.visible = false
	_scene.gameplay.hints.visible = false
	var camera: Camera3D = _scene.follow.get_node("Camera3D")
	camera.fov = 50.0
	var isle: Vector3 = _scene.world.point("isle_center")
	var views := {
		"home_air": [Vector3(30, 75, 190), Vector3(0, 0, 0)],
		"far": [Vector3(150, 130, 330), Vector3(-90, -10, -30)],
		"isle_air": [isle + Vector3(70, 45, 95), isle + Vector3(0, -2, 0)],
		"court": [Vector3(-28, 9, 2), Vector3(-44, 5, -28)],
		"near": [spawn + Vector3(14, 5, 12), spawn + Vector3(9, 1, 2)],
	}
	for view: String in views:
		camera.look_at_from_position(views[view][0], views[view][1])
		await _shot(view)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(view: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("m2_" + view + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
