extends SceneTree

var _scene: MilestoneOne
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1600, 900)
	root.content_scale_size = Vector2i(1600, 900)
	root.msaa_3d = Viewport.MSAA_4X
	var boot: Node = (load("res://scenes/boot/boot_screen.tscn") as PackedScene).instantiate()
	boot.set_process(false)
	root.add_child(boot)
	await process_frame
	boot.set_process(false)
	await _shot("boot")
	boot.free()
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	_scene.get_node("Meter").visible = false
	await _wait(60)
	var hud: Node = _scene.gameplay.hud
	hud.toggle_settings()
	await _wait(10)
	await _shot("settings")
	hud.toggle_settings()
	hud.toggle_build()
	await _wait(20)
	await _shot("build")
	hud.toggle_build()
	for phase: String in ["dusk", "night"]:
		_scene.gameplay.sky.time_choice = phase
		await _wait(400)
		await _shot(phase)
	_scene.gameplay.sky.time_choice = "day"
	await _wait(400)
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera3D = _scene.follow.get_node("Camera3D")
	var pool: Vector3 = _scene.world.point("isle_center")
	var fishing: FishingSystem = _scene.gameplay.fishing
	var center: Vector3 = fishing.spots[0]["center"]
	camera.look_at_from_position(center + Vector3(4, -0.6, 4), center + Vector3(0, -1.2, 0))
	_scene.gameplay.set_process(false)
	_scene.gameplay.set_physics_process(false)
	_scene.gameplay.sky.set_underwater(true)
	await _wait(40)
	await _shot("underwater")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(view: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("s_" + view + ".png"))
