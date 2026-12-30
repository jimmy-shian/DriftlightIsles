class_name DayWeather
extends Node3D

const CYCLE_SEC: float = 1200.0
const PETAL_LEAD: float = 3.0
const ROOF_REACH: float = 30.0
const PETAL_LEAD_LIMIT: float = 45.0
const WEATHER_SEC: float = 280.0
const PHASES: Array[String] = ["dawn", "day", "dusk", "night"]
const PRESETS: Dictionary = {
	"dawn": {"gold": 1.0, "top": Color("b4c1dc"), "low": Color("f6e7de"), "ambient": Color("c3b9ca"), "sun": Color("ffe0c8"), "energy": 0.52, "height": 18.0, "tint": Vector3(0.99, 0.95, 0.94), "exposure": 0.6, "bright": 0.99, "contrast": 0.97, "vivid": 1.05, "sky_share": 0.3},
	"day": {"gold": 0.0, "top": Color("7cb4e2"), "low": Color("dcebf4"), "ambient": Color("b2b2c6"), "sun": Color("fff6e4"), "energy": 0.67, "height": 40.0, "tint": Vector3(1.0, 1.0, 1.0), "exposure": 0.6, "bright": 0.99, "contrast": 1.0, "vivid": 1.05, "sky_share": 0.35},
	"dusk": {"gold": 0.88, "top": Color("a6a3cc"), "low": Color("f3d3c2"), "ambient": Color("bcadc4"), "sun": Color("ffcba6"), "energy": 0.5, "height": 14.0, "tint": Vector3(0.96, 0.88, 0.89), "exposure": 0.6, "bright": 0.99, "contrast": 0.98, "vivid": 1.05, "sky_share": 0.3},
	"night": {"gold": 0.0, "top": Color("3b4a70"), "low": Color("6e7d9f"), "ambient": Color("6b7699"), "sun": Color("ccd6f0"), "energy": 0.22, "height": 52.0, "tint": Vector3(0.49, 0.55, 0.74), "exposure": 0.58, "bright": 0.91, "contrast": 0.99, "vivid": 1.04, "sky_share": 0.24},
}
const HAZE_FLOOR: float = -6.0
const HAZE_DEPTH: float = 0.004
const SKY_STEP: float = 0.004
const WEATHERS: Array[String] = ["clear", "clear", "cloudy", "clear", "petals", "rain"]

const DEFAULT_LOOK := "D"
const LOOK_ORDER := ["A", "B", "C", "D"]

# 霧濃度、飽和度倍率、對比倍率、日照倍率
const LOOKS := {
	"A": Vector4(0.0055, 0.66, 0.94, 0.88),
	"B": Vector4(0.003, 0.88, 0.98, 1.0),
	"C": Vector4(0.0022, 0.97, 1.04, 1.12),
	"D": Vector4(0.0021, 0.97, 1.02, 1.05),
}
var look := ""
var _paper: ColorRect
var _grade := ShaderMaterial.new()
var _plain := ShaderMaterial.new()
var clouds: ShaderMaterial

var environment: Environment
var sun: DirectionalLight3D
var target: Node3D

var time_choice: String = "auto"
var weather_choice: String = "auto"
var weather: String = "clear"
var underwater: bool = false

var _clock: float = CYCLE_SEC * 0.3
var _weather_clock: float = 0.0
var _weather_index: int = 0
var _now: Dictionary = {}
var _feed_wait: float = 0.0
var _roofed: bool = false
var _gloom: float = 0.0
var _indoor_wait: float = 0.0
var _indoor_goal: float = 0.0
var _indoor_shade: float = 0.0
var _rain: CPUParticles3D
var _petals: CPUParticles3D
var _shelters: Array[SkyShelter] = []
var _tint: ColorRect
var _sky_top := Color(-1.0, 0.0, 0.0)
var _sky_low := Color(-1.0, 0.0, 0.0)


func _ready() -> void:
	add_to_group(&"save_block")
	_now = (PRESETS[phase()] as Dictionary).duplicate()
	weather = weather_choice if weather_choice != "auto" else WEATHERS[_weather_index]
	_gloom = _gloom_goal()
	_rain = _fall(300, Vector3(0.018, 0.46, 0.018), Color(0.89, 0.93, 0.94, 0.5), 14.0, 1.0)
	_rain.particle_flag_align_y = true
	_rain.direction = Vector3(0.37, -1.0, 0.18)
	_petals = _fall(160, Vector3(0.15, 0.03, 0.11), Color(0.98, 0.80, 0.83, 0.92), 1.1, 8.0)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_tint = ColorRect.new()
	_tint.color = Color(0.42, 0.70, 0.82, 0.14)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint.visible = false
	layer.add_child(_tint)
	_setup_paper()
	var selected := DEFAULT_LOOK
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--look="):
			selected = arg.trim_prefix("--look=")
	set_look(selected)


# 同一個全螢幕畫布切換調色或原始紙紋，避免疊兩次，也不會覆蓋 HUD。
func _setup_paper() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "Paper"
	canvas.layer = -1
	add_child(canvas)
	_paper = ColorRect.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := preload("res://assets/textures/paint_wash.png")
	_grade.shader = preload("res://shaders/island_grade.gdshader")
	_grade.set_shader_parameter("wc_paper", SoftMaterials.WC_PAPER)
	_grade.set_shader_parameter("wash", wash)
	_plain.shader = preload("res://shaders/paper_overlay.gdshader")
	_plain.set_shader_parameter("wc_paper", SoftMaterials.WC_PAPER)
	_plain.set_shader_parameter("wash_map", wash)
	ShaderFeed.watch(_plain)


func set_look(key: String) -> void:
	look = key if LOOKS.has(key) else ""
	_paper.material = _plain if look.is_empty() else _grade
	_grade.set_shader_parameter("style", LOOK_ORDER.find(look))
	_sky_top = Color(-1.0, -1.0, -1.0)
	_apply()


func _fall(amount: int, size: Vector3, color: Color, speed: float, life: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var shelter := SkyShelter.new()
	add_child(shelter)
	_shelters.append(shelter)
	shelter.paint.set_shader_parameter("tint", color)
	particles.amount = amount
	particles.lifetime = life
	particles.preprocess = life
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(16.0, 1.0, 16.0)
	particles.direction = Vector3(0.25, -1.0, 0.1)
	particles.spread = 6.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = speed * 0.8
	particles.initial_velocity_max = speed * 1.2
	particles.emitting = false
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D(Basis.from_scale(size), Vector3.ZERO))
	var baked: ArrayMesh = tool.commit()
	baked.surface_set_material(0, shelter.paint)
	particles.mesh = baked
	add_child(particles)
	return particles


func _washes() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var field: Image = noise.get_seamless_image(512, 256)
	var sheet := Image.create(512, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		var keep: float = 1.0 - smoothstep(0.3, 0.49, y / 255.0)
		for x in 512:
			var wash: float = smoothstep(0.52, 0.85, field.get_pixel(x, y).r) * keep * 0.42
			sheet.set_pixel(x, y, Color(wash, wash * 0.96, wash * 0.93))
	return ImageTexture.create_from_image(sheet)


func phase() -> String:
	if time_choice != "auto":
		return time_choice
	var t: float = fposmod(_clock / CYCLE_SEC, 1.0)
	if t < 0.25:
		return "dawn"
	if t < 0.5:
		return "day"
	if t < 0.75:
		return "dusk"
	return "night"


func day_share() -> float:
	if time_choice != "auto":
		return {"dawn": 0.125, "day": 0.375, "dusk": 0.625, "night": 0.875}.get(time_choice, 0.375)
	return fposmod(_clock / CYCLE_SEC, 1.0)


func save_key() -> String:
	return "sky"


func export_state() -> Dictionary:
	return {"clock": fposmod(_clock, CYCLE_SEC), "weather_clock": _weather_clock, "weather_index": _weather_index}


func import_state(data: Variant) -> void:
	if not data is Dictionary:
		return
	var row: Dictionary = data
	for key: String in ["clock", "weather_clock", "weather_index"]:
		if not (row.get(key) is int or row.get(key) is float) or not is_finite(float(row[key])):
			return
	_clock = fposmod(float(row["clock"]), CYCLE_SEC)
	_weather_clock = clampf(float(row["weather_clock"]), 0.0, WEATHER_SEC)
	_weather_index = posmod(int(row["weather_index"]), WEATHERS.size())
	weather = weather_choice if weather_choice != "auto" else WEATHERS[_weather_index]
	_now = (PRESETS[phase()] as Dictionary).duplicate()
	_feed_wait = 0.0
	_gloom = _gloom_goal()
	_apply()


func _gloom_goal() -> float:
	return 1.0 if weather == "rain" else (0.55 if weather == "cloudy" else 0.0)


func is_roofed() -> bool:
	return _roofed


func shelters(at: Vector3) -> bool:
	for shelter: SkyShelter in _shelters:
		if shelter.watching and shelter.covers(at):
			return true
	return false


func set_underwater(value: bool) -> void:
	if value == underwater:
		return
	underwater = value
	_feed_wait = 0.0
	_tint.visible = value
	_apply()


func _process(delta: float) -> void:
	_feed_wait -= delta
	_clock += delta
	_weather_clock += delta
	if weather_choice != "auto":
		weather = weather_choice
	else:
		if _weather_clock >= WEATHER_SEC:
			_weather_clock = 0.0
			_weather_index = (_weather_index + 1) % WEATHERS.size()
		weather = WEATHERS[_weather_index]
	var goal: Dictionary = PRESETS[phase()]
	var weight: float = 1.0 - exp(-0.8 * delta)
	for key: String in goal:
		_now[key] = lerp(_now[key], goal[key], weight)
	if (_now["tint"] as Vector3).distance_to(goal["tint"]) > 0.002:
		_feed_wait = 0.0
	_gloom = move_toward(_gloom, _gloom_goal(), delta * 0.3)
	_indoor_wait -= delta
	if _indoor_wait <= 0.0 and target != null and is_inside_tree():
		_indoor_wait = 0.25
		var origin: Vector3 = target.global_position + Vector3.UP * 1.4
		var look_up := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.UP * ROOF_REACH, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(look_up)
		var slats: Array[RID] = []
		while not hit.is_empty() and (hit["collider"] as Node).get_meta("piece", "") == "roof_slats" and slats.size() < 4:
			slats.append(hit["rid"])
			look_up.exclude = slats
			hit = get_world_3d().direct_space_state.intersect_ray(look_up)
		_roofed = not hit.is_empty()
		_indoor_goal = 1.0 if _roofed and origin.distance_to(hit["position"]) <= 12.0 else 0.0
	_indoor_shade = move_toward(_indoor_shade, _indoor_goal, delta * 2.0)
	_rain.emitting = weather == "rain" and not underwater
	_petals.emitting = weather == "petals" and not underwater
	_rain.visible = not underwater
	_petals.visible = not underwater
	for i: int in _shelters.size():
		_shelters[i].target = target
		_shelters[i].watching = [_rain, _petals][i].emitting
		_shelters[i].close(_roofed)
	if target != null:
		_rain.global_position = target.global_position + Vector3.UP * 11.0
		var lead := Vector3.ZERO
		if target is CharacterBody3D:
			lead = (target as CharacterBody3D).velocity * Vector3(1.0, 0.0, 1.0) * PETAL_LEAD
		_petals.global_position = target.global_position + Vector3.UP * 5.0 + lead.limit_length(PETAL_LEAD_LIMIT)
	_apply()


func _film() -> void:
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 1.0
	environment.tonemap_exposure = _now["exposure"]
	environment.adjustment_enabled = true
	environment.adjustment_brightness = float(_now["bright"]) * (0.93 if underwater else 1.0) * lerpf(1.0, 0.83, _indoor_shade)
	environment.adjustment_contrast = _now["contrast"]
	environment.adjustment_saturation = _now["vivid"]
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = _now["sky_share"]
	environment.fog_height = HAZE_FLOOR
	environment.fog_height_density = 0.0 if underwater else HAZE_DEPTH


func _sky_moved(top: Color, low: Color) -> bool:
	var change: float = 0.0
	for i: int in 3:
		change = maxf(change, maxf(absf(top[i] - _sky_top[i]), absf(low[i] - _sky_low[i])))
	if change < SKY_STEP:
		return false
	_sky_top = top
	_sky_low = low
	return true


func _apply() -> void:
	if environment == null or _now.is_empty():
		return
	var gray := Color("99a8b2")
	var dusk_blue := 1.0 - smoothstep(0.28, 0.50, float(_now["energy"]))
	var top: Color = (_now["top"] as Color).lerp(gray.darkened(0.1), _gloom * 0.6)
	var low: Color = (_now["low"] as Color).lerp(gray.lightened(0.15), _gloom * 0.6)
	# 暖光使用時段插值，雨天與水下收斂，避免跨時段突變。
	_plain.set_shader_parameter("paper_night", dusk_blue)
	_grade.set_shader_parameter("paper_night", dusk_blue)
	var fusion := look == "D"
	var gold := float(_now["gold"]) * (1.0 - _gloom) if fusion else 0.0
	if fusion:
		var daylight := smoothstep(0.35, 0.65, float(_now["energy"]))
		top = top.lerp(Color("68aee6"), 0.28 * (1.0 - _gloom) * (1.0 - gold) * daylight)
		low = low.lerp(Color("ffddb2"), gold * 0.32)
		_grade.set_shader_parameter("gold", 0.0 if underwater else gold)
		_grade.set_shader_parameter("moon", 0.0 if underwater else dusk_blue)
	var sky := (environment.sky.sky_material if environment.sky != null else null) as ProceduralSkyMaterial
	_film()
	if sun != null:
		sun.light_color = _now["sun"]
		sun.light_energy = float(_now["energy"]) * (1.0 - _gloom * 0.35)
		sun.rotation = Vector3(-deg_to_rad(float(_now["height"])), deg_to_rad(38.0), 0.0)
		if look == "C" and not underwater:
			sun.light_color = sun.light_color.lerp(Color("ffce91"), 0.45)
			sun.rotation.x *= 0.57
		elif fusion:
			sun.light_color = sun.light_color.lerp(Color("ffbf78"), gold * 0.42)
			sun.rotation.x *= 1.0 - gold * 0.21
			sun.light_energy *= 1.0 + gold * 0.10
	if sky != null and _sky_moved(top, low):
		sky.sky_top_color = top
		sky.sky_horizon_color = low
		sky.ground_bottom_color = low
		sky.ground_horizon_color = low
		if sky.sky_cover == null:
			sky.sky_cover = _washes()
		var tone: Vector3 = _now["tint"]
		sky.sky_cover_modulate = Color(0.95 * tone.x, 0.9 * tone.y, 0.88 * tone.z, 0.3 if fusion else 0.28)
		if clouds != null:
			clouds.set_shader_parameter("sky_low", low)
			clouds.set_shader_parameter("sky_high", top)
			clouds.set_shader_parameter("lit", Color("fff9ee").lerp(Color("ffcf99"), gold))
			clouds.set_shader_parameter("shade", top.lerp(low, 0.42).darkened(0.09))
			if sun != null:
				clouds.set_shader_parameter("sun_direction", sun.global_basis.z)
	environment.ambient_light_color = _now["ambient"]
	environment.fog_mode = Environment.FOG_MODE_DEPTH if underwater or look.is_empty() else Environment.FOG_MODE_EXPONENTIAL
	if underwater:
		environment.fog_light_color = Color("8cc6d6") * Color(_now["tint"].x, _now["tint"].y, _now["tint"].z)
		environment.fog_depth_begin = 3.0
		environment.fog_depth_end = 38.0
		environment.fog_density = 0.95
	elif look.is_empty():
		environment.fog_light_color = low
		environment.fog_depth_begin = lerpf(110.0, 60.0, _gloom)
		environment.fog_depth_end = lerpf(820.0, 520.0, _gloom)
		environment.fog_density = 0.5
	else:
		var profile: Vector4 = LOOKS[look]
		environment.fog_light_color = low.lerp(top, 0.22) if fusion else low
		environment.fog_density = profile.x * (1.0 + _gloom + gold * 0.22)
		# 雲海上方保留鄰島剪影，低處與雨中的高度霧仍由環境控制。
		if fusion:
			var eye := get_viewport().get_camera_3d()
			if eye != null:
				environment.fog_density *= lerpf(1.0, 0.19, smoothstep(22.0, 105.0, eye.global_position.y))
		environment.adjustment_saturation *= profile.y
		environment.adjustment_contrast *= profile.z
		if sun != null:
			sun.light_energy *= profile.w
	var tint: Vector3 = _now["tint"]
	if _feed_wait <= 0.0:
		_feed_wait = 0.12
		var ambient := environment.ambient_light_color.srgb_to_linear()
		var daylight_tint := tint * (1.0 - _gloom * 0.12)
		SoftMaterials.sync_weather(daylight_tint, Vector3(ambient.r, ambient.g, ambient.b), environment.fog_light_color, Vector3(low.r, low.g, low.b), dusk_blue, smoothstep(0.56, 1.0, _gloom))
