extends SceneTree

const SIZE := Vector2i(1280, 720)
const SAMPLE_FRAMES: int = 16

var _scene: MilestoneOne
var _camera: Camera3D
var _out: String
var _report: Dictionary = {"shots": {}, "errors": []}


class CatchLog extends Logger:
	var lines: Array[String] = []
	func _log_error(_fn: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, _type: int, _bt: Array[ScriptBacktrace]) -> void:
		lines.append(code + " " + rationale)


var _logger := CatchLog.new()


func _initialize() -> void:
	OS.add_logger(_logger)
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "D:/DriftlightIsles/build/am_r2_verify"
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_2X
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _wait(45)
	_scene.gameplay.settings.put("weather", "clear")
	_scene.gameplay.settings.put("time", "day")
	_scene.gameplay.settings.put("quality", "mid")
	for layer: Node in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			(layer as CanvasLayer).visible = false
	_camera = _scene.follow.get_node("Camera3D")
	var play_xf := _camera.global_transform
	var play_fov := _camera.fov
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.top_level = true
	await _wait(20)
	await _set_cam(play_xf, play_fov)
	await _capture("01_play_mid")
	_scene.gameplay.settings.put("quality", "low")
	await _wait(16)
	await _capture("02_play_low")
	_scene.gameplay.settings.put("quality", "high")
	await _wait(16)
	await _capture("03_play_high")
	_scene.gameplay.settings.put("quality", "mid")
	await _wait(16)
	await _look(Vector3(36.0, 6.2, 12.0), Vector3(58.0, 8.8, -14.0), 40.0)
	await _capture("04_right_trees_mid")
	await _set_cam(Transform3D(Basis(Vector3(0.9965996742248535, 0.0, -0.08239605277776718), Vector3(0.007469465024769306, 0.9958825707435608, 0.09034494310617447), Vector3(0.08205678313970566, -0.090653195977211, 0.9924961924552917)), Vector3(14.25, 4.320000171661377, 11.699999809265137)), 48.0)
	await _capture("05_tree_grass_mid")
	var pond_target := Vector3(-1.0, _scene.world.pond.surface_y() - 0.5, -10.0)
	var pond_eye := Vector3(1.5, _scene.world.pond.surface_y() + 2.8, -4.5)
	var weeds := _scene.scenery.seaweed_bed
	var pond_weed_count := 0
	var weed_spots: Array[Vector3] = []
	if weeds != null:
		for child: Node in weeds.get_children():
			var mm := (child as MultiMeshInstance3D).multimesh if child is MultiMeshInstance3D else null
			if mm != null and mm.visible_instance_count > 0:
				var spot := mm.get_instance_transform(0).origin
				if spot.distance_to(_scene.world.pond.global_position) < 60.0:
					pond_weed_count = mm.visible_instance_count
					_report["seaweed_home_visible"] = pond_weed_count
					_report["seaweed_sample_pos"] = [spot.x, spot.y, spot.z]
					for wi: int in mini(mm.visible_instance_count, 130):
						weed_spots.append(mm.get_instance_transform(wi).origin)
					pond_target = spot + Vector3(0.0, 0.25, 0.0)
					pond_eye = spot + Vector3(2.8, 3.0, 3.6)
					break
	var fishing := _scene.gameplay.fishing
	fishing.bag["fish_1"] = 4
	var stocked := 0
	for si: int in 4:
		if fishing.stock_home("fish_1"):
			stocked += 1
	_report["fish_stocked"] = stocked
	await _wait(12)
	for node: Node in get_nodes_in_group(FishSchool.GROUP):
		var fs := node as FishSchool
		if fs != null and fs.in_pond:
			var fp := fs.global_position
			_report["fish_school_pond_pos"] = [fp.x, fp.y, fp.z]
			var best_weed := fp
			var best_d := 9999.0
			for ws: Vector3 in weed_spots:
				var wd := Vector2(ws.x - fp.x, ws.z - fp.z).length()
				if wd < best_d:
					best_d = wd
					best_weed = ws
			if best_d < 8.0:
				pond_target = fp.lerp(best_weed, 0.35) + Vector3(0.0, 0.15, 0.0)
			else:
				pond_target = fp + Vector3(0.0, 0.1, 0.0)
			pond_eye = pond_target + Vector3(2.4, 3.1, 3.2)
			break
	await _look(pond_eye, pond_target, 48.0)
	await _capture("06_pond_fish_seaweed")
	await _set_cam(Transform3D(Basis(Vector3(0.9659480452537537, 0.0, -0.25873610377311707), Vector3(0.025536712259054184, 0.9951174259185791, 0.09533704817295074), Vector3(0.25747281312942505, -0.09869791567325592, 0.9612317681312561)), Vector3(6.0, 7.0, -12.699999809265137)), 51.0)
	await _capture("07_cliff_mist_mid")
	await _look(Vector3(39.0, 6.4, 21.0), Vector3(37.0, 4.0, 4.0), 48.0)
	await _capture("08_stairs_lantern_altar")
	var inv := _scene.gameplay.inventory
	for i: int in 20:
		inv.add("plank")
	for i: int in 4:
		inv.add("thatch")
	var saved_player := _scene.player.global_position
	var probe := PhysicsRayQueryParameters3D.create(Vector3(6.0, 40.0, 34.0), Vector3(6.0, -10.0, 34.0), 1)
	var hit := _scene.player.get_world_3d().direct_space_state.intersect_ray(probe)
	var hut_at: Vector3 = hit.get("position", Vector3(6.0, 2.0, 34.0))
	_scene.player.global_position = hut_at + Vector3(0.0, 0.4, 0.0)
	_scene.player.reset_physics_interpolation()
	await _look(hut_at + Vector3(0.0, 5.2, 10.5), hut_at + Vector3(0.0, 1.4, 0.0), 48.0)
	await _wait(6)
	_scene.gameplay.build.begin("hut")
	await _wait(6)
	_scene.gameplay.build.aim_at(Vector2(640.0, 380.0))
	await _wait(4)
	var hut_ok := _scene.gameplay.build.confirm()
	_report["hut_placed"] = hut_ok
	if not hut_ok:
		_report["hut_reason"] = _scene.gameplay.build.placement_hint()
	var focus_hut: Vector3 = hut_at
	if _scene.gameplay.build._entries.size() > 0:
		var box_sum := AABB()
		var has_box := false
		for entry: Dictionary in _scene.gameplay.build._entries:
			var eb: AABB = entry["box"]
			box_sum = box_sum.merge(eb) if has_box else eb
			has_box = true
		if has_box:
			focus_hut = box_sum.get_center()
	_report["hut_focus"] = [focus_hut.x, focus_hut.y, focus_hut.z]
	_report["hut_entries"] = _scene.gameplay.build._entries.size()
	_scene.gameplay.build.cancel()
	await _look(focus_hut + Vector3(7.5, 3.8, 9.0), focus_hut + Vector3(0.0, 0.4, 0.0), 48.0)
	await _capture("09_hut_building_mid")
	_scene.player.global_position = saved_player
	_scene.player.reset_physics_interpolation()
	await _set_cam(play_xf, play_fov)
	_scene.gameplay.settings.put("time", "night")
	_scene.gameplay.sky._process(24.0)
	await _wait(24)
	await _capture("10_night_mid")
	_report["errors"] = _logger.lines
	_report["shader_error_count"] = _count_err("SHADER ERROR")
	_report["script_error_count"] = _count_err("SCRIPT ERROR")
	var file := FileAccess.open(_out.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_report, "  "))
	file.close()
	OS.remove_logger(_logger)
	_scene.queue_free()
	await _wait(4)
	quit(0 if _report["shader_error_count"] == 0 and _report["script_error_count"] == 0 else 1)


func _count_err(tag: String) -> int:
	var n := 0
	for line: String in _logger.lines:
		if tag in line:
			n += 1
	return n


func _set_cam(xf: Transform3D, fov: float) -> void:
	_camera.global_transform = xf
	_camera.fov = fov
	_camera.reset_physics_interpolation()
	_scene.scenery.flora.thin(xf.origin)
	await _wait(10)


func _look(from: Vector3, to: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.look_at_from_position(from, to)
	_camera.reset_physics_interpolation()
	_scene.scenery.flora.thin(from)
	await _wait(10)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _capture(label: String) -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _wait(6)
	var start := Time.get_ticks_usec()
	var gpu_sum := 0.0
	for i: int in SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw
		gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var avg_ms := float(Time.get_ticks_usec() - start) / 1000.0 / SAMPLE_FRAMES
	var gpu_ms := gpu_sum / SAMPLE_FRAMES
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	_report["shots"][label] = {"draws": draws, "prims": prims, "avg_ms": snappedf(avg_ms, 0.001), "gpu_ms": snappedf(gpu_ms, 0.001)}
	print("SHOT ", label, " draws=", draws, " prims=", prims, " avg_ms=", snappedf(avg_ms, 0.001), " gpu_ms=", snappedf(gpu_ms, 0.001))
