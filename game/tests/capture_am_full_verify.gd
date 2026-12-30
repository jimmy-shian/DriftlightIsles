extends SceneTree

const SIZE := Vector2i(1280, 720)
const FRAMES_WAIT: int = 24
const SAMPLE_FRAMES: int = 20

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
	_out = args[0] if args.size() > 0 else "D:/DriftlightIsles/build/am_full_verify"
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_2X
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	for i: int in 45:
		await process_frame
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
	await _wait(FRAMES_WAIT)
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
	await _set_cam(Transform3D(Basis(Vector3(0.9659480452537537, 0.0, -0.25873610377311707), Vector3(0.025536712259054184, 0.9951174259185791, 0.09533704817295074), Vector3(0.25747281312942505, -0.09869791567325592, 0.9612317681312561)), Vector3(6.0, 7.0, -12.699999809265137)), 51.0)
	await _capture("04_cliff_mid")
	await _set_cam(Transform3D(Basis(Vector3(0.9965996742248535, 0.0, -0.08239605277776718), Vector3(0.007469465024769306, 0.9958825707435608, 0.09034494310617447), Vector3(0.08205678313970566, -0.090653195977211, 0.9924961924552917)), Vector3(14.25, 4.320000171661377, 11.699999809265137)), 48.0)
	await _capture("05_tree_grass_mid")
	await _look(Vector3(24.0, 5.2, 6.0), Vector3(-2.0, 5.5, -18.0), 50.0)
	await _capture("06_cherry_oak_mid")
	var spawn := _scene.player.global_position
	var lyre_at := spawn + Vector3(0.4, 0.9, -0.6)
	var stand_node := _scene.get_node_or_null("Gameplay/InstrumentStand") as Node3D
	if stand_node != null:
		lyre_at = (stand_node.global_position + spawn) * 0.5 + Vector3(0.0, 0.85, 0.0)
	await _look(spawn + Vector3(1.4, 1.35, 3.2), lyre_at, 46.0)
	await _capture("07_traveler_lyre_close")
	await _set_cam(play_xf, play_fov)
	_scene.gameplay.settings.put("time", "dusk")
	_scene.gameplay.sky._process(24.0)
	await _wait(24)
	await _capture("08_dusk_mid")
	_scene.gameplay.settings.put("time", "night")
	_scene.gameplay.sky._process(24.0)
	await _wait(24)
	await _capture("09_night_mid")
	_scene.gameplay.settings.put("time", "day")
	_scene.gameplay.sky._process(24.0)
	var f := _scene.gameplay.settings
	_report["errors"] = _logger.lines
	_report["shader_error_count"] = _count_err("SHADER ERROR")
	_report["script_error_count"] = _count_err("SCRIPT ERROR")
	_report["grass_counts"] = _scene.scenery.meadow_grass.counts() if _scene.scenery.meadow_grass != null and _scene.scenery.meadow_grass.has_method("counts") else {}
	_report["quality_end"] = str(f.value("quality"))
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
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(label + ".png"))
	_report["shots"][label] = {"draws": draws, "prims": prims, "avg_ms": snappedf(avg_ms, 0.001), "gpu_ms": snappedf(gpu_ms, 0.001)}
	print("SHOT ", label, " draws=", draws, " prims=", prims, " avg_ms=", snappedf(avg_ms, 0.001), " gpu_ms=", snappedf(gpu_ms, 0.001))
