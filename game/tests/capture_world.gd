extends SceneTree

const SIZE := Vector2i(1600, 900)


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 30:
		await process_frame
	await _shot(out, "play")
	scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	scene.touch.visible = false
	scene.get_node("Meter").visible = false
	var camera: Camera3D = scene.follow.get_node("Camera3D")
	camera.fov = 50.0
	var isle := scene.world.point("isle_center")
	var views := {
		"home_air": [Vector3(30, 75, 190), Vector3(0, 0, 0)],
		"home_side": [Vector3(-190, 30, 40), Vector3(0, -5, 0)],
		"isle_air": [isle + Vector3(70, 45, 95), isle + Vector3(0, -2, 0)],
		"isle_ground": [scene.world.point("isle_landing") + Vector3(5, 4, 10), isle + Vector3(8, 6, -8)],
		"home_fall": [Vector3(-60, 10, 125), Vector3(-28, -4, 90)],
		"isle_under": [isle + Vector3(80, -20, 60), isle + Vector3(0, -20, 0)],
		"terrace": [Vector3(20, 12, 25), Vector3(60, 8, -30)],
		"court": [Vector3(-28, 9, 2), Vector3(-44, 5, -28)],
	}
	for view: String in views:
		camera.look_at_from_position(views[view][0], views[view][1])
		await _shot(out, view)
	quit()


func _shot(out: String, view: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("world_" + view + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
