class_name HeldInstrument
extends Node3D

const MODELS: String = "res://assets/models/instruments/%s.glb"
const SPARKS: int = 14
const LYRE_SCALE: float = 0.52
const HOLD: Dictionary = {
	"sky_lyre": [Vector3(0.25, 0.27, 0.50), Vector3(0.05, -0.20, -0.16)],
	"stone_chime": [Vector3(0.78, 0.10, 0.22), Vector3(0.0, -0.12, 0.0)],
	"wind_flute": [Vector3(0.10, 0.80, 0.44), Vector3(0.0, 0.0, -0.55)],
}
const PLAY: Dictionary = {
	"sky_lyre": [Vector3(0.27, 0.25, 0.47), Vector3(0.02, -0.34, -0.26)],
	"stone_chime": [Vector3(1.04, 0.0, 0.16), Vector3(0.0, -0.22, 0.0)],
	"wind_flute": [Vector3(0.06, 1.13, 0.43), Vector3(0.10, -0.12, -0.10)],
}
const SATCHEL_ROOM: Dictionary = {
	"sky_lyre": [Vector3(-0.06, 0.0, 0.14), Vector3(-0.08, 0.02, 0.20)],
	"stone_chime": [Vector3(0.10, 0.0, 0.10), Vector3(0.16, 0.0, 0.10)],
	"wind_flute": [Vector3(-0.02, 0.0, 0.16), Vector3.ZERO],
}
const STONE_SCALE: float = 1.15
const CONTACTS: Array[Vector3] = [
	Vector3(-0.17, -0.22, 0.05), Vector3(-0.06, -0.21, 0.05), Vector3(0.05, -0.23, 0.05),
	Vector3(0.14, -0.27, 0.05), Vector3(0.14, -0.35, 0.05), Vector3(0.14, -0.44, 0.05),
]

var kind: String = ""
var playing: bool = false
var stowed: bool = false
var rig: Node3D

var _parts: Dictionary = {}
var _wires: ShaderMaterial
var _pluck := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _shown: float = 0.0
var _raised: float = 0.0
var _clock: float = 0.0
var _swing: float = 0.0
var _swing_rate: float = 0.0
var _hit: float = 0.0
var _contact: Vector3 = Vector3.ZERO
var _breath: float = 0.0
var _note: int = 0
var _drop: float = 0.0
var _spark_mesh: MultiMesh
var _sparks: Array[Dictionary] = []
var _next: int = 0
var _finish: ShaderMaterial


func _ready() -> void:
	name = "HeldInstrument"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in SPARKS:
		_sparks.append({"life": 0.0})
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_spark_mesh = SoftMaterials.crowd(quad, SPARKS)
	_spark_mesh.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.name = "Sparks"
	view.multimesh = _spark_mesh
	view.top_level = true
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/instrument_spark.gdshader")
	view.material_override = paint
	_parts["sparks"] = view
	add_child(view)
	visible = false


func show_kind(id: String) -> void:
	if id == kind:
		return
	for part: String in _parts.keys():
		if part != "sparks":
			(_parts[part] as Node).queue_free()
			_parts.erase(part)
	kind = id
	_shown = 0.0
	_raised = 0.0
	_wires = null
	_swing = 0.0
	_swing_rate = 0.0
	_hit = 0.0
	_breath = 0.0
	if id == "sky_lyre":
		_make_lyre()
	elif HOLD.has(id):
		_load_model(id)


func _instrument_finish() -> ShaderMaterial:
	if _finish == null:
		_finish = InstrumentStand.instrument_finish(0.00095)
	return _finish


func _make_lyre() -> void:
	var body := MeshInstance3D.new()
	body.name = "Lyre"
	body.mesh = InstrumentStand.lyre_body()
	body.material_override = _instrument_finish()
	add_child(body)
	_parts["lyre"] = body
	var wires := MeshInstance3D.new()
	wires.name = "Wires"
	wires.mesh = InstrumentStand.lyre_wires()
	_wires = ShaderMaterial.new()
	_wires.shader = preload("res://shaders/instrument_string.gdshader")
	wires.material_override = _wires
	wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(wires)


func _load_model(id: String) -> void:
	var finish := _instrument_finish()
	var scene: Node3D = (load(MODELS % id) as PackedScene).instantiate()
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		found.owner = null
		found.get_parent().remove_child(found)
		found.material_override = finish
		add_child(found)
		found.set_meta(&"rest", found.position)
		_parts[str(found.name)] = found
	scene.free()


func strike(index: int) -> void:
	_note = index
	match kind:
		"sky_lyre":
			_pluck[index % 7] = 1.0
		"stone_chime":
			_contact = CONTACTS[mini(index * CONTACTS.size() / InstrumentPanel.NOTE_COUNT, CONTACTS.size() - 1)]
			_hit = 1.0
			_swing_rate += 1.9
		"wind_flute":
			_breath = 1.0
	_burst(emitter())


func emitter() -> Vector3:
	match kind:
		"sky_lyre":
			return (_parts["lyre"] as Node3D).to_global(Vector3((_note % 7 - 3) * 0.049, 0.72, 0.16))
		"stone_chime":
			return (_parts["stone"] as Node3D).to_global(_contact)
		"wind_flute":
			return (_parts["flute"] as Node3D).to_global(Vector3(0.66, 0.0, 0.0))
	return global_position


func _burst(at: Vector3) -> void:
	var high: float = float(_note) / (InstrumentPanel.NOTE_COUNT - 1)
	var tone: Color = Color("f6d596").lerp(Color("bcdfdd"), high)
	_emit(at, Vector3.ZERO, 0.5, 0.34, tone, 1.0)
	for i: int in 2:
		var side: float = randf_range(-1.0, 1.0)
		var drift: Vector3 = global_basis.orthonormalized() * Vector3(side * 0.28, 0.42 + high * 0.30 + randf() * 0.15, 0.12)
		_emit(at, drift, 1.15, 0.13, tone, 0.0)


func _emit(at: Vector3, drift: Vector3, life: float, size: float, tone: Color, soft: float) -> void:
	_sparks[_next] = {"at": at, "drift": drift, "life": life, "span": life, "size": size, "tone": tone, "soft": soft, "phase": randf() * TAU}
	_next = (_next + 1) % SPARKS


func _process(delta: float) -> void:
	_clock += delta
	var want: float = 1.0 if kind != "" and not stowed else 0.0
	_shown = move_toward(_shown, want, delta * 4.5)
	visible = _shown > 0.001
	_raised = lerpf(_raised, 1.0 if playing else 0.0, 1.0 - exp(-7.0 * delta))
	_move_sparks(delta)
	if not visible or kind == "":
		return
	match kind:
		"sky_lyre":
			_pose_lyre(delta)
		"stone_chime":
			_pose_chime(delta)
		"wind_flute":
			_pose_flute(delta)


func _grow() -> float:
	var t: float = _shown
	return maxf(t * (1.0 + 0.35 * sin(PI * t) * (1.0 - t)), 0.001)


func _blend(row: int) -> Vector3:
	var place: Vector3 = (HOLD[kind][row] as Vector3).lerp(PLAY[kind][row], _raised)
	return place + _satchel_room() if row == 0 else place


func _satchel_room() -> Vector3:
	if not rig is TravelerRig or (rig as TravelerRig).outfit_id != "meadow_explorer":
		return Vector3.ZERO
	return (SATCHEL_ROOM[kind][0] as Vector3).lerp(SATCHEL_ROOM[kind][1], _raised)


func _pose_lyre(delta: float) -> void:
	var peak: float = 0.0
	for i: int in 7:
		_pluck[i] *= exp(-3.4 * delta)
		if _pluck[i] < 0.004:
			_pluck[i] = 0.0
		peak = maxf(peak, _pluck[i])
	_wires.set_shader_parameter("pluck", _pluck)
	position = _blend(0) + Vector3(0.0, sin(_clock * 1.7) * 0.014 - peak * 0.012, 0.0)
	rotation = _blend(1) + Vector3(sin(_clock * 1.3) * 0.015, 0.0, sin(_clock * 1.1) * 0.02 + peak * 0.025)
	scale = Vector3.ONE * LYRE_SCALE * lerpf(1.0, 1.055, _raised) * _grow()


func _pose_chime(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, 1.0 / 120.0)
		_swing_rate += (-_swing * 46.0 - _swing_rate * 1.7) * step
		_swing = clampf(_swing + _swing_rate * step, -0.34, 0.34)
		left -= step
	_hit = move_toward(_hit, 0.0, delta * 3.6)
	_drop = lerpf(_drop, _ground_gap() if playing else 0.0, 1.0 - exp(-6.0 * delta))
	var lift: float = (1.0 - _raised) * sin(_clock * 1.6) * 0.018
	position = _blend(0) + Vector3(0.0, lift + _drop * _raised, 0.0)
	rotation = _blend(1)
	scale = Vector3.ONE * lerpf(0.72, 1.0, _raised) * _grow()
	var stone: Node3D = _parts["stone"]
	stone.rotation = Vector3(-_swing, _swing * 0.35, _swing * 0.12)
	stone.scale = Vector3.ONE * STONE_SCALE
	var mallet: Node3D = _parts["mallet"]
	var rest := Transform3D(Basis.from_euler(Vector3(0.25, 0.0, 0.50)), Vector3(-0.60, 0.46 + sin(_clock * 2.0) * 0.012, 0.24))
	var target: Vector3 = (stone.get_meta(&"rest") as Vector3) + _contact * STONE_SCALE
	var way := Basis.from_euler(Vector3(-0.28, 0.0, -1.02))
	var struck := Transform3D(way, target + Vector3(0.0, 0.0, 0.055) - way * Vector3(0.0, 0.345, 0.0))
	var blow: float = smoothstep(0.0, 0.8, _hit)
	mallet.transform = rest.interpolate_with(struck, blow)


func _pose_flute(delta: float) -> void:
	_breath *= exp(-2.6 * delta)
	var head := Vector3.ZERO
	if rig is TravelerRig and (rig as TravelerRig).skeleton != null:
		var bones: Skeleton3D = (rig as TravelerRig).skeleton
		var index: int = bones.find_bone("head")
		head = bones.get_bone_global_pose(index) * Vector3(0.0, 0.18, 0.40) - Vector3(0.0, 1.20, 0.40)
	position = _blend(0) + head * _raised + Vector3(0.0, sin(_clock * 1.7) * 0.012 * (1.0 - _raised), 0.0)
	rotation = _blend(1) + Vector3(0.0, 0.0, sin(_clock * 1.5) * 0.03 + (float(_note) / (InstrumentPanel.NOTE_COUNT - 1) - 0.5) * 0.168 * _breath)
	scale = Vector3.ONE * (1.0 + 0.03 * _breath) * _grow()
	var tassel: Node3D = _parts["tassel"]
	tassel.rotation = Vector3(sin(_clock * 2.1) * 0.10, 0.0, -rotation.z + sin(_clock * 2.6) * (0.08 + _breath * 0.34))
	if playing and _breath > 0.25 and fmod(_clock, 0.22) < delta:
		_emit(emitter(), global_basis.orthonormalized() * Vector3(0.35, 0.12 + randf() * 0.2, 0.05), 0.8, 0.09, Color("f5e5ba"), 0.0)


func _ground_gap() -> float:
	var foot: Vector3 = rig.to_global((PLAY["stone_chime"][0] as Vector3) + _satchel_room())
	var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.7, foot + Vector3.DOWN * 0.7, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return clampf((hit["position"] as Vector3).y - foot.y, -0.45, 0.45) if not hit.is_empty() else 0.0


func _move_sparks(delta: float) -> void:
	var view: Node3D = _parts["sparks"]
	view.global_transform = Transform3D(Basis.IDENTITY, rig.global_position + Vector3.UP if rig != null else global_position)
	var alive: int = 0
	for row: Dictionary in _sparks:
		if float(row["life"]) <= 0.0:
			continue
		row["life"] = float(row["life"]) - delta
		var left: float = maxf(float(row["life"]), 0.0)
		var age: float = 1.0 - left / float(row["span"])
		row["at"] = (row["at"] as Vector3) + (row["drift"] as Vector3) * delta
		var soft: bool = float(row["soft"]) > 0.5
		var size: float = float(row["size"]) * (0.6 + age * 1.1 if soft else sin(PI * minf(age * 1.3 + 0.12, 1.0)) + 0.15)
		var at: Vector3 = row["at"]
		at.x += sin(age * 5.0 + float(row["phase"])) * 0.02
		_spark_mesh.set_instance_transform(alive, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at - view.global_position))
		_spark_mesh.set_instance_color(alive, Color(row["tone"], (1.0 - age) * (0.62 if soft else 0.95)))
		_spark_mesh.set_instance_custom_data(alive, Color(float(row["soft"]), 0.0, 0.0, 0.0))
		alive += 1
	_spark_mesh.visible_instance_count = alive
