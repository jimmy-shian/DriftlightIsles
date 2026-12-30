extends SceneTree

const SIZE := Vector2i(1560, 720)


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = SIZE
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	scene.get_node("Meter").visible = false
	await _wait(60)
	var player: Player = scene.player
	player.intent.request_takeoff()
	await _wait(90)
	scene.gameplay.hud.toggle_build()
	await _wait(20)
	await _shot(out, "phone_build_flying")
	scene.gameplay.hud.toggle_build()
	scene.gameplay.hud._toggle_panel(false)
	await _wait(20)
	await _shot(out, "phone_help")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(out: String, view: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("m2_" + view + ".png"))
	print("VIEW ", view, " ", root.get_texture().get_image().get_size())
