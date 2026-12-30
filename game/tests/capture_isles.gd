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
	camera.fov = 55.0
	var isles: OuterIsles = scene.world.isles
	for id: String in ["wetland", "windland", "caveland", "coldland"]:
		var center: Vector3 = isles.center(id)
		var landing: Vector3 = isles.spot(id, "landing")
		scene.player.global_position = landing
		var toward: Vector3 = (center - landing) * Vector3(1, 0, 1)
		var views: Dictionary = {
			"air": [center + Vector3(75, 48, 95), center + Vector3(0, -6, 0)],
			"ground": [landing - toward.normalized() * 4.0 + Vector3(0, 3.0, 0), center + Vector3(0, 3, 0)],
		}
		if id == "caveland":
			views["mouth"] = [center + Vector3(2.5, 4.0, 27.0), center + Vector3(0, 4.0, 0)]
		for view: String in views:
			camera.look_at_from_position(views[view][0], views[view][1])
			await _shot(out, id + "_" + view)
	camera.look_at_from_position(Vector3(60, 110, 230), Vector3(0, 0, -60))
	await _shot(out, "world_overview")
	quit()


func _shot(out: String, view: String) -> void:
	for i: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("isle_" + view + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
