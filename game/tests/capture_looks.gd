extends SceneTree


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1600, 900)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	await process_frame
	scene.get_node("Meter").visible = false
	var sky: DayWeather = scene.gameplay.sky
	sky.time_choice = "day"
	sky.weather_choice = "clear"
	for i in 45:
		await process_frame
	paused = true
	for view in ["play", "court"]:
		if view == "court":
			scene.touch.visible = false
			var camera: Camera3D = scene.follow.get_node("Camera3D")
			camera.fov = 50.0
			camera.look_at_from_position(Vector3(-28, 9, 2), Vector3(-44, 5, -28))
			camera.reset_physics_interpolation()
			scene.scenery.flora.thin(camera.global_position)
			scene.gameplay.hud.visible = false
			scene.gameplay.hints.visible = false
		for key in ["original", "A", "B", "C", "D"]:
			sky.set_look(key)
			for i in 5:
				await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(out.path_join(view + "_" + key + ".png")) != OK:
				quit(1)
				return
	# 同一機位比較日夜，固定玩家，讓天氣單獨走到各時段。
	var lens: Camera3D = scene.follow.get_node("Camera3D")
	for phase: String in ["day", "dawn", "dusk", "night", "rain"]:
		sky.time_choice = "day" if phase == "rain" else phase
		sky.weather_choice = "rain" if phase == "rain" else "clear"
		sky._process(24.0)
		lens.look_at_from_position(Vector3(20, 12, 25), Vector3(60, 8, -30))
		lens.reset_physics_interpolation()
		scene.scenery.flora.thin(lens.global_position)
		for i in 6:
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join("terrace_" + phase + ".png")) != OK:
			quit(1)
			return
	paused = false
	scene.queue_free()
	for i in 5:
		await process_frame
	quit()
