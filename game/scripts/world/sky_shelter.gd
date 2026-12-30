class_name SkyShelter
extends Node3D

const SPAN: int = 24
const EVERY: int = 32
const ABOVE: float = 60.0
const BELOW: float = 8.0
const OPEN: float = -100000.0

var paint := ShaderMaterial.new()
var target: Node3D
var watching: bool = false
var closed: bool = false

var _low := Vector2i(100000, 100000)
var _next: int = 0
var _tops := Image.create(SPAN, SPAN, false, Image.FORMAT_RF)
var _map: ImageTexture


func _init() -> void:
	_tops.fill(Color(OPEN, 0.0, 0.0))
	_map = ImageTexture.create_from_image(_tops)
	paint.shader = preload("res://shaders/sky_fall.gdshader")
	paint.set_shader_parameter("shelter_map", _map)


func close(value: bool) -> void:
	if value == closed:
		return
	closed = value
	paint.set_shader_parameter("closed", value)


func covers(at: Vector3) -> bool:
	var cell := Vector2i(floori(at.x), floori(at.z))
	var inside: Vector2i = cell - _low
	if mini(inside.x, inside.y) < 0 or maxi(inside.x, inside.y) >= SPAN:
		return closed
	return at.y < _tops.get_pixelv(_key(cell)).r


func _key(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, SPAN), posmod(cell.y, SPAN))


func _follow() -> void:
	@warning_ignore("integer_division")
	var low := Vector2i(floori(target.global_position.x), floori(target.global_position.z)) - Vector2i.ONE * (SPAN / 2)
	if low == _low:
		return
	var old := Rect2i(_low, Vector2i.ONE * SPAN)
	_low = low
	for index: int in SPAN * SPAN:
		var cell: Vector2i = _cell(index)
		if not old.has_point(cell):
			_tops.set_pixelv(_key(cell), Color(OPEN, 0.0, 0.0))
	paint.set_shader_parameter("shelter_low", Vector2(_low))


func _cell(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return _low + Vector2i(index % SPAN, index / SPAN)


func _physics_process(_delta: float) -> void:
	if not watching or target == null:
		return
	_follow()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var level: float = target.global_position.y
	for i: int in EVERY:
		var cell: Vector2i = _cell(_next)
		_next = (_next + 1) % (SPAN * SPAN)
		var from := Vector3(cell.x + 0.5, level + ABOVE, cell.y + 0.5)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (ABOVE + BELOW), 1))
		_tops.set_pixelv(_key(cell), Color(OPEN if hit.is_empty() else (hit["position"] as Vector3).y, 0.0, 0.0))
	_map.update(_tops)
