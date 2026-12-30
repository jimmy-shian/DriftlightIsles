class_name Flora
extends Node3D

const DIR: String = "res://assets/models/flora/"
const CELL: float = 14.0
const SHADE: float = 61.0
const SHADE_CELL: float = 28.0
const LOOK: float = 0.1
const STEP: float = 1.5
const LOOKS: Dictionary = {
	"starbloom": {"day": 0.0, "night": 0.6},
	"lily": {"bob": 0.012},
	"plume": {"day": 0.05, "night": 0.4},
	"shroom": {"thin": 0.0, "day": 0.24, "night": 0.56},
	"crystal": {"thin": 0.25, "day": 0.12, "night": 0.42, "shadow": true},
	"frost": {"day": 0.12, "night": 0.6},
	"bamboo": {"thin": 0.0, "shadow": true, "brush_width": 2.2, "body_from": 40.0, "body_color": Color("9cb975")},
}
const FLAT: Array[String] = ["lily", "bamboo", "crystal"]
const SOLIDS: Dictionary = {"bamboo": [0.6, 3.4], "crystal": [0.45, 0.9]}


class Patch:
	var kind: String
	var rows: Array = []
	var view: MultiMeshInstance3D
	var crowd: MultiMesh
	var box: AABB
	var shaded: bool = false
	var reaches: PackedFloat32Array = PackedFloat32Array()


var book: Dictionary = {}
var patches: Array[Patch] = []
var grove: Grove

var _player: Player
var _sky: DayWeather
var _skins: Dictionary[String, ShaderMaterial] = {}
var _brush: Vector3 = Vector3(0.0, -1000.0, 0.0)
var _stir: float = 0.0
var _shades: Dictionary[Vector2i, Array] = {}
var _night: float = 0.0
var _wait: float = 0.0


func setup(player: Player, sky: DayWeather) -> void:
	_player = player
	_sky = sky


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "flora.json"))
	if not data is Dictionary:
		push_error("missing flora.json")
		set_process(false)
		return
	book = data["plants"]
	var pond: PondWater
	var scenery := get_parent() as SceneryMotion
	if scenery != null and scenery._world != null:
		pond = scenery._world.pond
	for kind: String in book:
		if pond != null and kind not in ["lily", "reed"] and not SOLIDS.has(kind):
			var rows := spots(kind)
			for i: int in range(rows.size() - 1, -1, -1):
				var row: Array = rows[i]
				if pond.covers(Vector3(row[0], row[1], row[2])):
					rows.remove_at(i)
		_grow(kind)
	_ground()
	grove = Grove.new()
	grove.name = "Grove"
	grove.pond = pond
	add_child(grove)
	if _player != null:
		_brush = _player.global_position


func spots(kind: String) -> Array:
	return book[kind]["spots"]


func night() -> float:
	return _night


func skin(kind: String) -> ShaderMaterial:
	return _skins[kind]


func cost(camera: Camera3D) -> int:
	var total: int = 0
	var frustum: Array[Plane] = camera.get_frustum()
	for patch: Patch in patches:
		if not patch.view.visible:
			continue
		var passes: int = 1
		for plane: Plane in frustum:
			if plane.is_point_over(patch.box.get_support(-plane.normal)):
				passes = 0
		if patch.view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			passes += 1
		total += SoftMaterials.triangles(patch.crowd.mesh) * patch.crowd.visible_instance_count * passes
	return total


func _process(delta: float) -> void:
	var dark: bool = _sky != null and _sky.phase() == "night"
	var dim: bool = _sky != null and _sky.phase() == "dusk"
	_night = move_toward(_night, 1.0 if dark else (0.35 if dim else 0.0), delta * 0.25)
	for kind: String in _skins:
		var look: Dictionary = LOOKS.get(kind, {})
		_skins[kind].set_shader_parameter("glow", lerpf(float(look.get("day", 0.0)), float(look.get("night", 0.0)), _night))
	grove.set_glow(_night)
	if _player != null:
		_brush = _brush.lerp(_player.global_position, 1.0 - exp(-7.0 * delta)) if _brush.distance_to(_player.global_position) < 8.0 else _player.global_position
		_stir = lerpf(_stir, clampf(_player.velocity.length() / 5.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
		var stroke := Vector4(_brush.x, _brush.y, _brush.z, _stir)
		for skin: ShaderMaterial in _skins.values():
			skin.set_shader_parameter("brush", stroke)
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			thin(camera.global_position)


func thin(eye: Vector3) -> void:
	for patch: Patch in patches:
		var gap: float = maxf(eye.distance_to(eye.clamp(patch.box.position, patch.box.end)) - STEP, 0.0)
		var count: int = count_within(patch.reaches, gap)
		patch.view.visible = count > 0
		if patch.shaded:
			patch.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gap < SHADE else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if patch.crowd.visible_instance_count != count:
			patch.crowd.visible_instance_count = count


static func count_within(reaches: PackedFloat32Array, gap: float) -> int:
	var low: int = 0
	var high: int = reaches.size()
	while low < high:
		var mid: int = low + ((high - low) >> 1)
		if reaches[mid] > gap:
			low = mid + 1
		else:
			high = mid
	return low


func _grow(kind: String) -> void:
	var mesh: ArrayMesh = _dress(kind)
	var cells: Dictionary[Vector2i, Array] = {}
	for spot: Array in spots(kind):
		var cell := Vector2i(floori(float(spot[0]) / CELL), floori(float(spot[2]) / CELL))
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(spot)
	for cell: Vector2i in cells:
		_plant(kind, mesh, cells[cell])
	if SOLIDS.has(kind):
		_harden(kind)


func _dress(kind: String) -> ArrayMesh:
	var scene: Node = (load(DIR + kind + ".glb") as PackedScene).instantiate()
	var found: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = found.mesh.duplicate()
	scene.free()
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/flora.gdshader")
	skin.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	skin.set_shader_parameter("meadow_map", preload("res://assets/textures/meadow_wash.png"))
	var look: Dictionary = LOOKS.get(kind, {})
	for key: String in ["bob", "thin", "body_from", "body_color", "brush_width"]:
		if look.has(key):
			skin.set_shader_parameter(key, look[key])
	ShaderFeed.watch(skin)
	mesh.surface_set_material(0, skin)
	_skins[kind] = skin
	return mesh


func _plant(kind: String, mesh: ArrayMesh, rows: Array) -> void:
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[5]) > float(b[5]))
	var patch := Patch.new()
	patch.kind = kind
	patch.rows = rows
	patch.crowd = SoftMaterials.crowd(mesh, rows.size())
	var tall: float = float(book[kind]["height"])
	var wide: float = float(book[kind]["radius"])
	for i: int in rows.size():
		var row: Array = rows[i]
		var at := Vector3(row[0], row[1], row[2])
		var size: float = row[4]
		patch.crowd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(row[3])).scaled(Vector3.ONE * size), at))
		patch.crowd.set_instance_color(i, Color.WHITE)
		patch.crowd.set_instance_custom_data(i, Color(row[6], row[7], row[8], row[5]))
		patch.reaches.append(float(row[5]))
		var spread := Vector3(wide + 0.6, 0.0, wide + 0.6) * size
		var box := AABB(at - spread, spread * 2.0 + Vector3(0.0, tall * size + 0.3, 0.0))
		patch.box = box if i == 0 else patch.box.merge(box)
	patch.view = SoftMaterials.crowd_view(patch.crowd)
	patch.view.custom_aabb = patch.box
	patch.shaded = bool((LOOKS.get(kind, {}) as Dictionary).get("shadow", false))
	add_child(patch.view)
	patches.append(patch)


func _ground() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	var skin_shade := ShaderMaterial.new()
	skin_shade.shader = preload("res://shaders/flora_shade.gdshader")
	sheet.material = skin_shade
	var cells: Dictionary[Vector2i, Array] = {}
	for kind: String in book:
		if kind in FLAT:
			continue
		var wide: float = clampf(float(book[kind]["radius"]) * 0.95, 0.3, 0.55)
		for spot: Array in spots(kind):
			var cell := Vector2i(floori(float(spot[0]) / SHADE_CELL), floori(float(spot[2]) / SHADE_CELL))
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append([spot, wide * float(spot[4])])
	for cell: Vector2i in cells:
		var rows: Array = cells[cell]
		var crowd: MultiMesh = SoftMaterials.crowd(sheet, rows.size())
		var box := AABB()
		var far: float = 0.0
		for i: int in rows.size():
			var spot: Array = rows[i][0]
			var up := Vector3(spot[9], sqrt(maxf(1.0 - float(spot[9]) ** 2 - float(spot[10]) ** 2, 0.1)), spot[10]).normalized()
			var at: Vector3 = Vector3(spot[0], float(spot[1]) + 0.02, spot[2]) + up * 0.05
			crowd.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * float(rows[i][1])), at))
			crowd.set_instance_color(i, Color.WHITE)
			crowd.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, spot[5]))
			_shades[_shade_key(spot[0], spot[2])] = [crowd, i, float(spot[5]), true, 1.0]
			var own := AABB(at - Vector3.ONE, Vector3.ONE * 2.0)
			box = own if i == 0 else box.merge(own)
			far = maxf(far, float(spot[5]))
		var view: MultiMeshInstance3D = SoftMaterials.crowd_view(crowd)
		view.custom_aabb = box
		view.visibility_range_end = far * 0.75 + box.size.length() * 0.5
		add_child(view)


func _shade_key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 100.0), roundi(z * 100.0))


func show_shade(x: float, z: float, seen: bool) -> void:
	_set_shade(x, z, 3, seen)


func size_shade(x: float, z: float, size: float) -> void:
	_set_shade(x, z, 4, clampf(size, 0.0, 1.0))


func _set_shade(x: float, z: float, slot: int, value: Variant) -> void:
	var row: Array = _shades.get(_shade_key(x, z), [])
	if row.is_empty():
		return
	row[slot] = value
	(row[0] as MultiMesh).set_instance_custom_data(row[1], Color(1.0 - float(row[4]), 0.0, 0.0, float(row[2]) if row[3] else 0.0))


func _harden(kind: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for row: Array in spots(kind):
		var shape := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = float(SOLIDS[kind][0]) * float(row[4])
		post.height = float(SOLIDS[kind][1]) * float(row[4])
		shape.shape = post
		shape.position = Vector3(row[0], float(row[1]) + post.height * 0.5, row[2])
		body.add_child(shape)
	add_child(body)
