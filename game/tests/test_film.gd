extends SceneTree

var _failures: int = 0
var _checks: int = 0
var _scene: MilestoneOne


func _initialize() -> void:
	_run()


func _check(good: bool, label: String, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _frames(20)
	_air()
	_lines()
	await _ground()
	print("TEST_FILM ", "PASSED %d" % _checks if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _air() -> void:
	var sky: DayWeather = _scene.gameplay.sky
	var air: Environment = sky.environment
	_check(sky.look == "D" and sky._paper.material == sky._grade, "啟動直接使用 D")
	_check(_scene.find_children("Paper", "CanvasLayer", true, false).size() == 1, "僅有一層世界紙紋")
	_check(sky._paper.mouse_filter == Control.MOUSE_FILTER_IGNORE and sky._paper.get_parent().layer < 0, "畫布不攔截操作或覆蓋介面")
	sky.weather_choice = "clear"
	for time: String in DayWeather.PHASES:
		sky.time_choice = time
		sky._process(30.0)
		_check(air.tonemap_mode == Environment.TONE_MAPPER_ACES, "aces at " + time)
		var target: float = DayWeather.PRESETS[time]["vivid"] * DayWeather.LOOKS["D"].y
		_check(air.adjustment_enabled and is_equal_approx(air.adjustment_saturation, target), "D 調色 " + time)
		var gold: float = sky._grade.get_shader_parameter("gold")
		_check(is_equal_approx(gold, DayWeather.PRESETS[time]["gold"]), "晨昏暖光 " + time)
		_check(sky.clouds.get_shader_parameter("sky_low") == sky._sky_low, "雲層跟隨天色 " + time)
		_check(air.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and air.ambient_light_sky_contribution > 0.0, "sky light at " + time)
		_check(air.fog_height_density > 0.0, "height fog at " + time)
	sky.time_choice = "dawn"
	sky._process(0.05)
	var partial: float = sky._grade.get_shader_parameter("gold")
	_check(partial > 0.0 and partial < 0.1, "晨光逐步淡入")
	sky._process(30.0)
	var clear := air.fog_density
	var lens := _scene.get_viewport().get_camera_3d()
	var saved := lens.global_position
	lens.global_position = Vector3(0, 110, 0)
	sky._apply()
	_check(air.fog_density < clear * 0.45 and air.fog_density > 0.0, "高空減霧保留島影")
	lens.global_position = saved
	sky._apply()
	_check(is_equal_approx(air.fog_density, clear), "下降後還原霧量")
	sky.weather_choice = "rain"
	sky._process(30.0)
	_check(is_zero_approx(sky._grade.get_shader_parameter("gold")) and air.fog_density > clear, "下雨時降低金光並加深霧氣")
	sky.weather_choice = "clear"
	sky._process(30.0)
	_check(Engine.physics_ticks_per_second == 60, "固定物理步長")
	for key: String in DayWeather.LOOKS:
		sky.set_look(key)
		_check(air.fog_mode == Environment.FOG_MODE_EXPONENTIAL and air.fog_height_density > 0.0, key + " 指數高度霧")
		var energy := sky.sun.light_energy
		sky._apply()
		_check(is_equal_approx(energy, sky.sun.light_energy), key + " 光照不累加")
	sky.set_look("D")
	sky.set_underwater(true)
	_check(is_zero_approx(sky._grade.get_shader_parameter("gold")), "水下不套用金光")
	_check(air.fog_height_density == 0.0 and air.fog_depth_end < 100.0, "water keeps its own fog")
	_check(air.fog_mode == Environment.FOG_MODE_DEPTH, "水下深度霧")
	sky.set_underwater(false)
	_check(sky._grade.get_shader_parameter("gold") > 0.9, "出水恢復晨光")
	sky.set_look("")
	_check(air.adjustment_saturation > 1.0 and sky._paper.material == sky._plain, "可還原原始調色")
	sky.set_look("D")
	var top: Color = sky._sky_top
	_check(not sky._sky_moved(top, sky._sky_low), "still sky costs nothing")
	sky.time_choice = "day"


func _lines() -> void:
	var tones: Dictionary[Vector3, bool] = {}
	for id: String in ["ink_line", "ink_line_skinned", "paint_ink", "creature_ink"]:
		var shader: Shader = load("res://shaders/%s.gdshader" % id)
		var ink: Variant = RenderingServer.shader_get_parameter_default(shader.get_rid(), "ink_color")
		if ink == null and DisplayServer.get_name() == "headless":
			# 無繪圖裝置時無法查詢 GPU 預設值，仍逐一驗證四份著色器的實際宣告。
			var expression := RegEx.create_from_string(r"(?m)^\s*uniform\s+vec3\s+ink_color\s*=\s*vec3\(([^)]+)\)\s*;")
			var declaration := expression.search(shader.code)
			if declaration != null:
				var channels := declaration.get_string(1).split(",")
				if channels.size() == 3 and channels[0].is_valid_float() and channels[1].strip_edges().is_valid_float() and channels[2].strip_edges().is_valid_float():
					ink = Vector3(float(channels[0]), float(channels[1]), float(channels[2]))
		_check(ink is Vector3, id + " 可讀取炭褐墨色", ink)
		if ink is Vector3:
			tones[ink] = true
	_check(tones.size() == 1, "石材、建材、旅人與動物共用同一炭褐邊線", tones.keys())


func _ground() -> void:
	var contact: ContactShadows = _scene.get_node("ContactShadows")
	var player: Player = _scene.player
	_check(contact._field.instance_count == ContactShadows.LIMIT, "shadow pool is fixed")
	var at: Vector3 = player.global_position
	_scene.gameplay.build.import_state([{"id": "table", "x": at.x + 2.0, "y": at.y, "z": at.z, "turn": 0, "group": 1}, {"id": "roof_dome", "x": at.x + 6.0, "y": at.y, "z": at.z, "turn": 0, "group": 2}])
	await _frames(2)
	var spots: Array[Dictionary] = _scene.gameplay.build.footprints(at, 40.0, 10)
	_check(spots.size() == 1, "furniture is grounded, roofs are not", spots.size())
	_check((spots[0]["wide"] as Vector2).x > 0.3, "shadow is wider than the piece")
	_check(_scene.gameplay.build.footprints(at, 40.0, 0).is_empty(), "limit is respected")
	await _frames(15)
	_check(contact._field.visible_instance_count >= 2 and contact._field.visible_instance_count <= ContactShadows.LIMIT, "shadows are drawn", contact._field.visible_instance_count)
	_scene.gameplay.build.import_state([])
	await _frames(2)
	_check(_scene.gameplay.build.footprints(at, 40.0, 10).is_empty(), "removed pieces leave no shadow")
