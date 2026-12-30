extends SceneTree

const SIZE := Vector2i(1280, 720)
const VIEWS: Dictionary = {
	"home_spawn": ["", Vector3(34, 2.6, 24), Vector3(20, 0.6, 6)],
	"home_meadow": ["", Vector3(8, 2.2, 40), Vector3(22, 0.8, 56)],
	"home_stream": ["", Vector3(-4, 2.6, 30), Vector3(-26, 0.4, 40)],
	"home_arch": ["", Vector3(-38, 3.0, -8), Vector3(-46, 2.0, -30)],
	"home_grove": ["", Vector3(-46, 3.0, 28), Vector3(-66, 2.0, 38)],
	"star_close": ["", Vector3(17.2, 1.3, 18.2), Vector3(14, 0.4, 15)],
	"star_far": ["", Vector3(36, 3.0, 40), Vector3(14, 0.4, 15)],
	"bamboo_close": ["", Vector3(-45, 2.4, 36), Vector3(-58, 3.0, 35)],
	"lily_close": ["wetland", Vector3(-13, 2.0, -15), Vector3(-8, 0.1, -9)],
	"plume_close": ["windland", Vector3(4, 1.4, 21), Vector3(2, 0.6, 15)],
	"shroom_close": ["caveland", Vector3(-1.0, 1.3, 3), Vector3(-4.2, 0.3, -2)],
	"crystal_close": ["caveland", Vector3(-10.5, 1.6, 23.5), Vector3(-7.5, 0.7, 20)],
	"frost_close": ["coldland", Vector3(-6, 1.3, 18), Vector3(-5, 0.2, 13.5)],
	"hill_fall": ["home_isle", Vector3(0, 3.0, 12), Vector3(-13, 1.5, 11)],
	"home_fall": ["", Vector3(-70, 12, 150), Vector3(-30, -30, 100)],
	"home_fall_foot": ["", Vector3(-70, -40, 190), Vector3(-34, -62, 104)],
	"home_air": ["", Vector3(30, 75, 190), Vector3(0, 0, 0)],
	"forest_ground": ["home_isle", Vector3(26, 2.8, 4), Vector3(8, 1.0, -4)],
	"forest_air": ["home_isle", Vector3(70, 45, 95), Vector3(0, -2, 0)],
	"wetland_shore": ["wetland", Vector3(-24, 2.6, -4), Vector3(-10, 0.4, -14)],
	"wetland_creek": ["wetland", Vector3(21, 2.6, 25), Vector3(33, 0.0, 17)],
	"wetland_air": ["wetland", Vector3(75, 48, 95), Vector3(0, -6, 0)],
	"windland_ground": ["windland", Vector3(6, 2.6, 24), Vector3(-6, 3.0, 4)],
	"windland_air": ["windland", Vector3(75, 48, 95), Vector3(0, -6, 0)],
	"caveland_mouth": ["caveland", Vector3(3, 2.6, 27), Vector3(0, 3.0, 0)],
	"caveland_inside": ["caveland", Vector3(1, 2.0, 10), Vector3(-2, 1.2, -6)],
	"caveland_air": ["caveland", Vector3(75, 48, 95), Vector3(0, -6, 0)],
	"coldland_ground": ["coldland", Vector3(-10, 2.4, 20), Vector3(4, 1.0, 4)],
	"coldland_air": ["coldland", Vector3(75, 48, 95), Vector3(0, -6, 0)],
}
const NIGHT: Array[String] = ["star_close", "shroom_close", "crystal_close", "plume_close", "frost_close", "home_spawn", "home_meadow", "windland_ground", "caveland_mouth", "caveland_inside", "coldland_ground"]

var _out: String
var _only: PackedStringArray = []
var _scene: MilestoneOne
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
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	for i: int in 30:
		await physics_frame
	_scene.gameplay.settings.put("weather", "clear")
	_scene.gameplay.settings.put("time", "day")
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: Node in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			(layer as CanvasLayer).visible = false
	_camera = _scene.follow.get_node("Camera3D")
	_camera.top_level = true
	_camera.fov = 55.0
	for view: String in VIEWS:
		if _wanted(view):
			await _pair(view, view)
	if _wanted("brush"):
		await _brush()
	if _wanted("dolly"):
		await _dolly()
	var late: bool = false
	for view: String in NIGHT:
		late = late or _wanted(view + "_night")
	if not late:
		quit()
		return
	_scene.gameplay.settings.put("time", "night")
	Engine.time_scale = 8.0
	await _wait(120)
	Engine.time_scale = 1.0
	for view: String in NIGHT:
		if _wanted(view + "_night"):
			await _pair(view, view + "_night")
	quit()


func _brush() -> void:
	var best: Array = []
	var rows: Array = _scene.scenery.flora.spots("starbloom")
	for row: Array in rows:
		var near: Array = rows.filter(func(other: Array) -> bool: return Vector2(float(other[0]) - float(row[0]), float(other[2]) - float(row[2])).length() < 1.1)
		if near.size() > best.size():
			best = near
	var middle := Vector3.ZERO
	for row: Array in best:
		middle += Vector3(row[0], row[1], row[2]) / best.size()
	_camera.look_at_from_position(middle + Vector3(3.0, 1.7, 1.2), middle + Vector3(0.0, 0.4, 0.0))
	var home: Vector3 = _scene.player.global_position
	await _wait(30)
	await _shot("brush_before")
	_scene.player.visible = true
	_scene.player.global_position = Vector3(best[0][0], best[0][1], best[0][2]) + Vector3(-0.45, 0.0, -0.45)
	await _wait(60)
	await _shot("brush_after")
	_scene.player.global_position = home


func _dolly() -> void:
	var home: Vector3 = _origin("windland")
	var target := Vector3(home.x + 3.0, 0.0, home.z + 15.0)
	target.y = _floor(target, home.y) + 0.7
	for i: int in 9:
		var back: float = 8.0 + 3.0 * i
		var from: Vector3 = target + Vector3(0.2, 0.0, 0.98) * back
		from.y = target.y + 1.2 + back * 0.2
		_camera.look_at_from_position(from, target)
		_camera.fov = rad_to_deg(2.0 * atan(3.2 / back))
		await _wait(14)
		await _shot("dolly_%d" % i)
	_camera.fov = 55.0


func _wanted(label: String) -> bool:
	return _only.is_empty() or label in _only


func _origin(id: String) -> Vector3:
	if id == "":
		return Vector3.ZERO
	if id == "home_isle":
		return _scene.world.point("isle_center")
	return _scene.world.isles.center(id)


func _place(row: Array) -> void:
	var origin: Vector3 = _origin(row[0])
	var from: Vector3 = origin + (row[1] as Vector3)
	var to: Vector3 = origin + (row[2] as Vector3)
	if absf((row[1] as Vector3).y) < 10.0:
		from.y = _floor(from, origin.y) + (row[1] as Vector3).y
		to.y = _floor(to, origin.y) + (row[2] as Vector3).y
	_camera.look_at_from_position(from, to)


func _floor(at: Vector3, base: float) -> float:
	var top: float = base + (4.0 if absf(at.x + 170.0) < 6.0 and absf(at.z - 360.0) < 17.0 else 40.0)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, top, at.z), Vector3(at.x, base - 20.0, at.z), 1)
	var hit: Dictionary = _scene.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else base


func _pair(view: String, label: String) -> void:
	_place(VIEWS[view])
	var added: Array[Node3D] = []
	for name: String in ["Flora", "Shore", "Spray"]:
		var node := _scene.scenery.get_node_or_null(name) as Node3D
		if node != null:
			added.append(node)
	for node: Node3D in added:
		node.visible = false
	await _wait(20)
	var before: int = await _shot(label + "_before")
	if added.is_empty():
		return
	for node: Node3D in added:
		node.visible = true
	await _wait(20)
	await _shot(label + "_after")
	var real: int = _scene.scenery.flora.cost(_camera)
	print("COST ", label, " +", real, " ", snappedf(100.0 * real / maxf(before, 1.0), 0.1), "% draws ", _draws())


func _draws() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(label: String) -> int:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("SHOT ", label, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", prims)
	return prims
