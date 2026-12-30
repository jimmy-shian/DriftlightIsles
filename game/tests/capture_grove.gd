extends SceneTree

const SIZE := Vector2i(1280, 720)
const VIEWS: Dictionary = {
	"home_n": ["", Vector3(34, 3.0, 20), Vector3(20, 3.0, -30)],
	"home_e": ["", Vector3(20, 3.0, 26), Vector3(60, 3.0, 20)],
	"home_s": ["", Vector3(30, 3.0, 22), Vector3(26, 2.0, 70)],
	"home_w": ["", Vector3(24, 3.0, 24), Vector3(-30, 3.0, 24)],
	"home_grove": ["", Vector3(-30, 3.0, 40), Vector3(-66, 3.0, 24)],
	"home_court": ["", Vector3(-24, 3.0, 4), Vector3(-47, 4.0, -32)],
	"home_ancient": ["", Vector3(14, 3.0, 40), Vector3(-4, 4.0, 62)],
	"home_vine": ["", Vector3(28, 2.6, 34), Vector3(40, 1.6, 44)],
	"home_top": ["", Vector3(46, 3.0, -20), Vector3(80, 3.0, -50)],
	"home_air": ["", Vector3(60, 60, 130), Vector3(0, 0, 0)],
	"home_air_w": ["", Vector3(-130, 55, 60), Vector3(0, 0, 0)],
	"forest_land": ["home_isle", Vector3(36, 3.0, 0), Vector3(0, 3.0, -2)],
	"forest_mid": ["home_isle", Vector3(8, 3.0, 26), Vector3(-20, 3.0, 40)],
	"forest_air": ["home_isle", Vector3(70, 42, 80), Vector3(0, -2, 0)],
	"forest_wood": ["home_isle", Vector3(-20, 3.0, -22), Vector3(-44, 2.0, -16)],
	"wetland_land": ["wetland", Vector3(-28, 3.2, -20), Vector3(4, 0.5, 4)],
	"wetland_far": ["wetland", Vector3(-30, 3.0, 26), Vector3(4, 1.0, 0)],
	"wetland_air": ["wetland", Vector3(72, 44, 82), Vector3(0, -6, 0)],
	"windland_land": ["windland", Vector3(9, 3.0, 34), Vector3(-4, 4.0, 0)],
	"windland_side": ["windland", Vector3(12, 3.0, 12), Vector3(-20, 3.0, 12)],
	"windland_air": ["windland", Vector3(72, 44, 82), Vector3(0, -6, 0)],
	"caveland_land": ["caveland", Vector3(4, 3.0, 40), Vector3(0, 4.0, 4)],
	"caveland_side": ["caveland", Vector3(32, 3.0, 20), Vector3(-6, 3.0, 24)],
	"caveland_air": ["caveland", Vector3(72, 44, 82), Vector3(0, -6, 0)],
	"coldland_land": ["coldland", Vector3(-10, 3.0, 32), Vector3(4, 2.0, -6)],
	"coldland_side": ["coldland", Vector3(27, 3.0, 24), Vector3(-4, 2.0, 0)],
	"coldland_air": ["coldland", Vector3(72, 44, 82), Vector3(0, -6, 0)],
}
const MAPS: Dictionary = {
	"map_home": ["", 210.0], "map_forest": ["home_isle", 112.0], "map_wetland": ["wetland", 120.0],
	"map_windland": ["windland", 100.0], "map_caveland": ["caveland", 106.0], "map_coldland": ["coldland", 104.0],
}

var _out: String
var _only: PackedStringArray = []
var _stage: Node3D
var _world: IslandWorld
var _flora: Flora
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	if args.size() > 1:
		_only = args[1].split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	_build()
	for i: int in 30:
		await physics_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var grove := _flora.get_node_or_null("Grove") as Node3D
	for view: String in VIEWS:
		if not _wanted(view):
			continue
		_place(VIEWS[view])
		for shown: bool in ([false, true] if grove != null else [false]):
			if grove != null:
				grove.visible = shown
			await _survey(view, shown, grove)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for view: String in MAPS:
		if not _wanted(view):
			continue
		var middle: Vector3 = _origin(MAPS[view][0])
		_camera.size = MAPS[view][1]
		_camera.look_at_from_position(middle + Vector3.UP * 100.0, middle, Vector3.FORWARD)
		await _wait(16)
		await _shot(view)
	quit()


func _build() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var state: SceneState = (load("res://scenes/world/milestone_one.tscn") as PackedScene).get_state()
	var air := WorldEnvironment.new()
	var sun := DirectionalLight3D.new()
	for i: int in state.get_node_count():
		var target: Node = air if state.get_node_name(i) == "WorldEnvironment" else (sun if state.get_node_name(i) == "Sun" else null)
		if target != null:
			for j: int in state.get_node_property_count(i):
				target.set(state.get_node_property_name(i, j), state.get_node_property_value(i, j))
	air.environment = air.environment.duplicate(true)
	_stage.add_child(air)
	_stage.add_child(sun)
	_world = IslandWorld.new()
	_stage.add_child(_world)
	_camera = Camera3D.new()
	_camera.far = 1500.0
	_camera.near = 0.1
	_camera.fov = 60.0
	_stage.add_child(_camera)
	_camera.make_current()
	var sky := DayWeather.new()
	sky.environment = air.environment
	sky.sun = sun
	sky.target = _camera
	sky.clouds = _world.cloud_material()
	sky.time_choice = "night" if "dark" in _out else "day"
	sky.weather_choice = "clear"
	_stage.add_child(sky)
	_flora = Flora.new()
	_flora.setup(null, sky)
	_stage.add_child(_flora)
	_stage.add_child(FloraShore.new())


func _survey(view: String, shown: bool, grove: Node3D) -> void:
	await _wait(20)
	var spent: Array[float] = []
	for i: int in 24:
		await RenderingServer.frame_post_draw
		spent.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	spent.sort()
	await _shot(view + ("_after" if shown else "_before"))
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var extra: int = int(grove.call("cost", _camera)) if shown else 0
	print("SURVEY ", view, " ", "after" if shown else "before", " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", prims, " flora=", _flora.cost(_camera), " grove=", extra, " gpu_ms=", snappedf(spent[12], 0.01))


func _wanted(label: String) -> bool:
	return _only.is_empty() or label in _only or label.get_slice("_", 0) in _only


func _origin(id: String) -> Vector3:
	if id == "":
		return Vector3.ZERO
	return _world.point("isle_center") if id == "home_isle" else _world.isles.center(id)


func _place(row: Array) -> void:
	var origin: Vector3 = _origin(row[0])
	var from: Vector3 = origin + (row[1] as Vector3)
	var to: Vector3 = origin + (row[2] as Vector3)
	if (row[1] as Vector3).y < 10.0:
		from.y = _floor(from, origin.y) + (row[1] as Vector3).y
		to.y = _floor(to, origin.y) + (row[2] as Vector3).y
	_camera.look_at_from_position(from, to)


func _floor(at: Vector3, base: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, base + 40.0, at.z), Vector3(at.x, base - 20.0, at.z), 1)
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else base


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
