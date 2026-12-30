extends SceneTree

const SIZE := Vector2i(1280, 720)
const WARM: int = 20
const SAMPLES: int = 90

var _scene: MilestoneOne
var _camera: Camera3D
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	seed(7)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_scene.get_node("Meter").visible = false
	var sky: DayWeather = _scene.gameplay.sky
	sky.time_choice = "day"
	sky.weather_choice = "clear"
	await _wait(60)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	_camera = _scene.follow.get_node("Camera3D")
	for layer: CanvasLayer in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			layer.visible = false
	var eye: Transform3D = _camera.global_transform
	var spawn: Vector3 = _scene.world.point("spawn")
	var isle: Vector3 = _scene.world.point("isle_center")
	var isles: OuterIsles = _scene.world.isles
	var cold: Vector3 = isles.center("coldland")
	var wet: Vector3 = isles.center("wetland")
	var core: Vector3 = _scene.world.core_room.spot("core")
	var pool: Vector3 = _scene.gameplay.pool.global_position
	await _shot("play", eye)
	_scene.player.visible = false
	var home: Vector3 = _scene.player.global_position
	_scene.player.global_position = home + Vector3.DOWN * 300.0
	_scene.player.reset_physics_interpolation()
	await _shot("near", _view(spawn + Vector3(2.2, 1.9, 0.6), spawn + Vector3(4.2, 0.6, -3.2)))
	await _shot("court", _view(Vector3(-28, 9, 2), Vector3(-44, 5, -28)))
	await _shot("creek", _view(Vector3(-4, 4.5, 30), Vector3(-26, 1, 40)))
	await _shot("terrace", _view(Vector3(20, 12, 25), Vector3(60, 8, -30)))
	await _shot("forest", _view(isle + Vector3(26, 5, 4), isle + Vector3(8, 3, -4)))
	await _shot("wetland", _view(wet + Vector3(-24, 5, -4), wet + Vector3(-10, 0.4, -14)))
	await _shot("coldland", _view(cold + Vector3(-10, 5, 20), cold + Vector3(4, 2, 4)))
	await _shot("core", _view(core + Vector3(1.5, 3.4, 10.5), core + Vector3(-1, 1.6, 0)))
	await _shot("fall", _view(Vector3(-8, 7, -6), Vector3(4, 8, -48)))
	await _shot("world", _view(Vector3(60, 110, 230), Vector3(0, 0, -60)))
	_scene.gameplay.set_process(false)
	sky.set_underwater(true)
	await _shot("underwater", _view(pool + Vector3(7, -1.2, 7), pool + Vector3(-2, -3.0, -2)))
	sky.set_underwater(false)
	_scene.gameplay.build.import_state(_hut(spawn))
	await _shot("hut", _view(spawn + Vector3(4.6, 3.2, 6.2), spawn + Vector3(0, 1.5, -3.4)))
	_scene.gameplay.build.import_state([])
	_scene.player.visible = true
	_scene.player.global_position = home
	_scene.player.reset_physics_interpolation()
	for phase: String in ["dawn", "dusk", "night", "rain"]:
		sky.time_choice = "day" if phase == "rain" else phase
		sky.weather_choice = "rain" if phase == "rain" else "clear"
		sky._process(30.0)
		await _shot(phase, eye)
	quit()


func _hut(at: Vector3) -> Array:
	var state: Array = []
	for part: Dictionary in BuildCatalog.parts("hut"):
		var spot: Vector3 = at + Vector3(0, 0.08, -3.4) + part["offset"]
		state.append({"id": part["id"], "x": spot.x, "y": spot.y, "z": spot.z, "turn": part["turn"], "group": 1})
	state.append({"id": "table", "x": at.x + 3.4, "y": at.y + 0.08, "z": at.z - 0.4, "turn": 0, "group": 2})
	return state


func _view(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(to - from), from)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(label: String, at: Transform3D) -> void:
	_camera.global_transform = at
	_camera.reset_physics_interpolation()
	_scene.scenery.flora.thin(at.origin)
	await _wait(WARM)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	var spent: Array[float] = []
	for i: int in SAMPLES:
		await process_frame
		spent.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	spent.sort()
	print("VIEW %s draws=%d prims=%d gpu=%.3f p95=%.3f" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), spent[SAMPLES / 2], spent[int(SAMPLES * 0.95)]])
