class_name ContactShadows
extends Node3D

const Wildlife := preload("res://scripts/world/wildlife.gd")
const LIFT: float = 0.035
const FADE_HEIGHT: float = 5.0
const PLAYER_WIDE: float = 0.72
const REACH: float = 46.0
const LIMIT: int = 96
const STEP: float = 0.1

var _player: Player
var _wildlife: Wildlife
var _build: BuildSystem
var _field: MultiMesh
var _clock: float = 0.0
var _close: Array[Wildlife.Animal] = []
var _ray := PhysicsRayQueryParameters3D.new()


func setup(player: Player, wildlife: Wildlife, build: BuildSystem) -> void:
	_player = player
	_wildlife = wildlife
	_build = build


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/contact_shade.gdshader")
	paint.set_shader_parameter("reach", REACH)
	paint.render_priority = -1
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	sheet.material = paint
	_field = SoftMaterials.crowd(sheet, LIMIT)
	for i: int in LIMIT:
		_field.set_instance_color(i, Color.WHITE)
	_field.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.multimesh = _field
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	add_child(view)
	_ray.collision_mask = 1


func _process(delta: float) -> void:
	_ground_player()
	_clock -= delta
	if _clock <= 0.0:
		_clock = STEP
		_ground_others()
	for i: int in _close.size():
		_ground_animal(i + 1, _close[i])


func _put(index: int, at: Vector3, up: Vector3, wide: Vector2, turn: float, strength: float) -> void:
	var lean := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn)
	_field.set_instance_transform(index, Transform3D(lean.scaled_local(Vector3(wide.x, 1.0, wide.y)), at + up * LIFT))
	_field.set_instance_custom_data(index, Color(strength, 0.0, 0.0, 0.0))


func _ground_player() -> void:
	var at: Vector3 = _player.get_global_transform_interpolated().origin
	_ray.from = at + Vector3.UP * 0.6
	_ray.to = at + Vector3.DOWN * FADE_HEIGHT
	_ray.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	var wet: bool = _player.state == Player.State.SWIM or _player.state == Player.State.DIVE
	if hit.is_empty() or wet or (hit["normal"] as Vector3).y < 0.4:
		_put(0, at, Vector3.UP, Vector2.ONE * 0.001, 0.0, 0.0)
		return
	var high: float = clampf((at.y - (hit["position"] as Vector3).y) / FADE_HEIGHT, 0.0, 1.0)
	_put(0, hit["position"], hit["normal"], Vector2.ONE * PLAYER_WIDE * (1.0 + high * 0.6), 0.0, (1.0 - high) * (1.0 - high))


func _ground_others() -> void:
	var eye: Vector3 = _player.global_position
	_close.clear()
	if _wildlife != null:
		for animal: Wildlife.Animal in _wildlife.guests + _wildlife.animals:
			if _close.size() >= LIMIT / 2:
				break
			if animal.mood != Wildlife.Mood.FLY and animal.at.distance_squared_to(eye) < REACH * REACH:
				_close.append(animal)
	var used: int = 1 + _close.size()
	for spot: Dictionary in _build.footprints(eye, REACH, LIMIT - used):
		_put(used, spot["at"], spot["up"], spot["wide"], spot["turn"], 0.8)
		used += 1
	_field.visible_instance_count = used


func _ground_animal(index: int, animal: Wildlife.Animal) -> void:
	var at := Vector3(animal.at.x, animal.floor_y, animal.at.z)
	_put(index, at, animal.up, Vector2.ONE * maxf(animal.body * 1.5, 0.12) * animal.size, animal.heading, 0.0 if animal.mood == Wildlife.Mood.FLY else 0.85)
