extends SceneTree

const SIZE := Vector2i(1280, 720)


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	for i: int in 20:
		await process_frame
	scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	scene.touch.visible = false
	scene.gameplay.hud.visible = false
	scene.gameplay.hints.layer = -100
	scene.gameplay.hints.visible = false
	var camera: Camera3D = scene.follow.get_node("Camera3D")
	camera.fov = 60.0
	var room: CoreRoom = scene.world.core_room
	var core: Vector3 = room.spot("core")
	var views: Dictionary = {
		"front": [core + Vector3(-4, 9, 46), core + Vector3(4, 1, 0)],
		"side": [core + Vector3(52, 12, 22), core + Vector3(4, 0, -2)],
		"stair_top": [room.spot("entry") + Vector3(3.5, 3.0, -3.5), room.way()[2] + Vector3(2, 0, 0)],
		"stair_inside": [room.way()[1].lerp(room.way()[2], 0.25) + Vector3(0, 2.0, 0), room.way()[2] + Vector3(0, 0.8, 0)],
		"inside": [core + Vector3(1.5, 3.4, 10.5), core + Vector3(-1, 1.6, 0)],
		"helm": [core + Vector3(-1.5, 3.0, -2.8), core + Vector3(0.5, 1.4, 8)],
		"map": [room.spot("table") + Vector3(1.0, 3.6, 3.4), room.spot("table") + Vector3(0, 0.9, 0)],
	}
	for view: String in views:
		scene.player.global_position = core + Vector3(3.5, 0.0, 6.0)
		camera.look_at_from_position(views[view][0], views[view][1])
		for i: int in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("core_" + view + ".png"))
		print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
