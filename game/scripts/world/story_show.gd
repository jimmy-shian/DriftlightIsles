class_name StoryShow
extends Node3D

signal finished

const SECONDS: float = 16.0
const EASE: float = 2.2
const LEAVE_REACH: float = 34.0
const TINTS: Dictionary = {"water": Color("b9d1cf"), "shore": Color("b4ceca"), "leaves": Color("ebdfbd"), "dusk": Color("dfc996"), "trace": Color("cad8dc")}
const LEAF_TONES: Array[Color] = [Color("bf9569"), Color("d3be85"), Color("a3ae81")]
const BED: String = "res://assets/audio/ambience/amb_island_water.ogg"

var kind: String = ""
var player: Player
var volume: float = 0.7

var _age: float = 0.0
var _lights: Array[Dictionary] = []
var _voice: AudioStreamPlayer3D
var _veil: ColorRect
var _caption: Label
var _bits: Array[CPUParticles3D] = []


func begin(show_kind: String, line: String) -> void:
	kind = show_kind
	match kind:
		"water":
			_ribbon()
			_sparks(Vector3(1.4, 0.3, 7.0), 26, Vector3(0.0, 0.5, 0.0), 0.16)
		"shore":
			_glow(1, Vector2(11.0, 11.0), Vector3(0.0, 0.1, 2.6), Vector3(-PI * 0.5, 0.0, 0.0), false, 0.55)
			_glow(1, Vector2(6.0, 6.0), Vector3(2.4, 0.12, 4.2), Vector3(-PI * 0.5, 0.0, 0.0), false, 0.45)
			_sparks(Vector3(3.2, 0.2, 2.4), 22, Vector3(0.0, 0.4, 0.0), 0.14)
		"leaves":
			_shafts(3, 0.2)
			_leaves()
		"dusk":
			_shafts(4, 0.26)
			_sparks(Vector3(5.0, 1.6, 5.0), 34, Vector3(0.7, 0.12, 0.3), 0.15)
		"trace":
			_glow(0, Vector2(10.0, 7.0), Vector3(0.0, 2.6, 0.5), Vector3.ZERO, false, 0.3)
			_sparks(Vector3(4.5, 2.5, 1.6), 30, Vector3(0.0, -0.35, 0.2), 0.12)
	if kind in ["water", "shore"]:
		_voice = AudioStreamPlayer3D.new()
		var stream := load(BED) as AudioStreamOggVorbis
		_voice.stream = stream
		_voice.volume_db = -60.0
		_voice.unit_size = 9.0
		add_child(_voice)
		_voice.play()
	_overlay(line)


func stop() -> void:
	_age = maxf(_age, SECONDS - EASE)


func _process(delta: float) -> void:
	_age += delta
	if player != null and player.global_position.distance_to(global_position) > LEAVE_REACH:
		stop()
	var strength: float = smoothstep(0.0, EASE, _age) * (1.0 - smoothstep(SECONDS - EASE, SECONDS, _age))
	for row: Dictionary in _lights:
		(row["paint"] as ShaderMaterial).set_shader_parameter("power", float(row["power"]) * strength)
	if _voice != null:
		_voice.volume_db = linear_to_db(maxf(strength * volume, 0.001))
	_veil.color.a = (0.13 if kind == "dusk" else 0.05) * strength
	_caption.modulate.a = strength
	if _age > SECONDS - EASE * 1.5:
		for bits: CPUParticles3D in _bits:
			bits.emitting = false
	if _age >= SECONDS:
		set_process(false)
		finished.emit()
		queue_free()


func _paint(form: int, facing: bool, power: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/story_glow.gdshader")
	paint.set_shader_parameter("form", form)
	paint.set_shader_parameter("facing", facing)
	paint.set_shader_parameter("tint", TINTS[kind])
	paint.set_shader_parameter("power", 0.0)
	_lights.append({"paint": paint, "power": power})
	return paint


func _glow(form: int, size: Vector2, at: Vector3, turn: Vector3, facing: bool, power: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	_view(quad, _paint(form, facing, power), at, turn)


func _view(mesh: Mesh, paint: Material, at: Vector3, turn: Vector3) -> void:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = paint
	view.position = at
	view.rotation = turn
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


func _ribbon() -> void:
	var root: Node = (load(Ruins.ASSET_DIR + "channel_water.glb") as PackedScene).instantiate()
	for found: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		_view(found.mesh, _paint(3, false, 0.62), Vector3.ZERO, Vector3.ZERO)
	root.free()


func _shafts(count: int, power: float) -> void:
	for i: int in count:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.6 + 0.5 * (i % 2), 9.0)
		_view(quad, _paint(2, false, power), Vector3((i - (count - 1) * 0.5) * 2.1, 3.6, -0.6 - 0.5 * (i % 2)), Vector3(0.0, 0.2 * i, 0.42))


func _sparks(box: Vector3, count: int, drift: Vector3, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _paint(0, true, 0.95)
	_scatter(quad, box, count, drift, 0.15)


func _leaves() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for tone: Color in LEAF_TONES:
		var leaf := LeafFall.leaf_mesh(tone)
		var bits: CPUParticles3D = _scatter(leaf, Vector3(4.0, 0.6, 3.2), 14, Vector3(0.45, -0.75, 0.1), 0.35)
		bits.position.y = 4.4
		bits.angular_velocity_min = -90.0
		bits.angular_velocity_max = 90.0
		bits.particle_flag_rotate_y = true
		bits.angle_min = 0.0
		bits.angle_max = 360.0


func _scatter(mesh: Mesh, box: Vector3, count: int, drift: Vector3, spread: float) -> CPUParticles3D:
	var bits := CPUParticles3D.new()
	bits.mesh = mesh
	bits.amount = count
	bits.lifetime = 5.0
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bits.emission_box_extents = box
	bits.gravity = Vector3.ZERO
	bits.direction = drift.normalized()
	bits.spread = 25.0
	bits.initial_velocity_min = drift.length() * 0.6
	bits.initial_velocity_max = drift.length() * 1.2 + spread * 0.2
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.2
	var life := Curve.new()
	life.add_point(Vector2(0.0, 0.0))
	life.add_point(Vector2(0.2, 1.0))
	life.add_point(Vector2(0.8, 1.0))
	life.add_point(Vector2(1.0, 0.0))
	bits.scale_amount_curve = life
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.position.y = 0.8
	add_child(bits)
	bits.emitting = true
	_bits.append(bits)
	return bits


func _overlay(line: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_veil = ColorRect.new()
	_veil.color = Color(TINTS[kind], 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_veil)
	_caption = Label.new()
	_caption.theme = SoftTheme.theme()
	_caption.text = line
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 32)
	_caption.add_theme_color_override("font_color", Color("faf4eb"))
	_caption.add_theme_color_override("font_outline_color", Color("79644fce"))
	_caption.add_theme_constant_override("outline_size", 3)
	_caption.add_theme_color_override("font_shadow_color", Color("735c47a6"))
	_caption.add_theme_constant_override("shadow_offset_x", 0)
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.add_theme_constant_override("shadow_outline_size", 4)
	_caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_caption.offset_left = 200.0
	_caption.offset_right = -200.0
	_caption.offset_top = 140.0
	_caption.modulate.a = 0.0
	layer.add_child(_caption)
