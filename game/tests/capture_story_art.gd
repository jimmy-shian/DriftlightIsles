extends SceneTree

# 只在取景用場景中擺放三種採集物，不寫入遊戲存檔。
var _scene: MilestoneOne
var _camera: Camera3D
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	seed(7)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_scene.gameplay.sky.time_choice = "day"
	_scene.gameplay.sky.weather_choice = "clear"
	for i: int in 65:
		await process_frame
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_camera = _scene.follow.get_node("Camera3D")
	_camera.fov = 38.0
	var player := _scene.player
	var gather := _scene.gameplay.gather
	player.process_mode = Node.PROCESS_MODE_DISABLED
	gather.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: CanvasLayer in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			layer.visible = false
	var spot := player.global_position
	player.visual.global_rotation.y = 0.0
	player.reset_physics_interpolation()
	var target := spot + Vector3.UP * 0.88
	await _take("cape", target + Vector3(1.18, 0.33, 2.96), target)
	await _take("face", target + Vector3(-1.30, 0.28, -2.97), target)
	var samples := {}
	for node: Dictionary in gather.nodes:
		var kind: String = node["kind"]
		if not samples.has(kind):
			var view: MeshInstance3D = node["view"]
			samples[kind] = view
			print("ART ", kind, " triangles=", SoftMaterials.triangles(view.mesh))
	if samples.size() != 3:
		push_error("找不到三種採集物")
		quit(1)
		return
	player.visible = false
	var center: Vector3 = samples["flower"].global_position
	for kind: String in samples:
		var view: MeshInstance3D = samples[kind]
		var offset: float = {"stone": -0.55, "flower": 0.0, "wood": 0.64}[kind]
		var origin := center + Vector3(offset, 0.7, 0.01)
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 1.4, 1)
		var result := view.get_world_3d().direct_space_state.intersect_ray(ray)
		view.global_position = result.get("position", origin - Vector3.UP * 0.7)
		view.global_rotation.y = 0.56 if kind == "wood" else 0.0
		view.reset_physics_interpolation()
	target = center + Vector3(0.06, 0.20, 0.0)
	await _take("gather", target + Vector3(0.18, 0.65, 1.68), target)
	_scene.queue_free()
	await process_frame
	await process_frame
	quit()


func _take(label: String, eye: Vector3, target: Vector3) -> void:
	_camera.look_at_from_position(eye, target)
	_camera.reset_physics_interpolation()
	_scene.scenery.flora.thin(eye)
	for i: int in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	if result != OK:
		push_error("無法輸出圖片 " + label)
		quit(1)
