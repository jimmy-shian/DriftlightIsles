class_name WildlifeCast
extends RefCounted

const DIR: String = "res://assets/models/creatures/"
const PLAIN: Array[String] = ["butterfly", "bird"]
const KNOBS: Array[String] = ["swing", "graze", "flap", "waddle", "drop", "doze", "stretch", "dip", "perch_leg", "six", "curl", "hop"]

var traits: Dictionary = {}
var eye: Vector3 = Vector3.ZERO
var ahead: Vector3 = Vector3.FORWARD
var edge: float = -2.0

var _meshes: Dictionary[String, ArrayMesh] = {}
var _inks: Dictionary[String, ShaderMaterial] = {}
var _materials: Array[ShaderMaterial] = []
var _night: float = -1.0


func _init() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "creatures.json"))
	if data is Dictionary:
		traits = data
	else:
		push_error("missing creatures.json")


func trait_of(kind: String, key: String, fallback: float = 0.0) -> float:
	return float((traits[kind] as Dictionary).get(key, fallback))


func stride(kind: String, walk: float) -> float:
	var hip: float = float(traits[kind]["pivots"][2][1])
	return maxf(4.0 * hip * sin(trait_of(kind, "swing") * clampf(walk, 0.25, 1.4)), 0.05)


func dress(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var root: Node = (load(DIR + kind + ".glb") as PackedScene).instantiate()
	var found: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = found.mesh.duplicate()
	root.free()
	var pivots := PackedVector3Array()
	for p: Array in traits[kind]["pivots"]:
		pivots.append(Vector3(p[0], p[1], p[2]))
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/creature.gdshader")
	skin.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	skin.set_shader_parameter("coat_map", load(DIR + kind + "_coat.png"))
	var layers: Array[ShaderMaterial] = [skin]
	if kind not in PLAIN:
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://shaders/creature_ink.gdshader")
		skin.next_pass = ink
		layers.append(ink)
		_inks[kind] = ink
	for material: ShaderMaterial in layers:
		material.set_shader_parameter("pivots", pivots)
		for key: String in KNOBS:
			material.set_shader_parameter(key, trait_of(kind, key))
		ShaderFeed.watch(material)
	_materials.append(skin)
	mesh.surface_set_material(0, skin)
	_meshes[kind] = mesh
	return mesh


func halo(size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/creature_halo.gdshader")
	quad.material = material
	_materials.append(material)
	return quad


func watch_from(camera: Camera3D) -> void:
	if camera == null:
		edge = -2.0
		return
	eye = camera.global_position
	ahead = -camera.global_basis.z
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var tall: float = tan(deg_to_rad(camera.fov) * 0.5)
	var wide: float = tall * size.x / maxf(size.y, 1.0)
	edge = cos(minf(atan(sqrt(tall * tall + wide * wide)) + 0.12, PI))


func unseen(at: Vector3, near: float) -> bool:
	var way: Vector3 = at - eye
	var far: float = way.length()
	return far > near and way.dot(ahead) < edge * far


func show_ink(kind: String, shown: bool) -> void:
	if not _inks.has(kind):
		return
	var skin: ShaderMaterial = _meshes[kind].surface_get_material(0)
	var wanted: ShaderMaterial = _inks[kind] if shown else null
	if skin.next_pass != wanted:
		skin.next_pass = wanted


func crowd(parent: Node3D, mesh: Mesh, count: int, box: AABB, seen: float, shadow: bool) -> MultiMesh:
	var group: MultiMesh = SoftMaterials.crowd(mesh, count)
	group.custom_aabb = box
	for i: int in count:
		group.set_instance_transform(i, hidden(box.get_center()))
		group.set_instance_color(i, Color.WHITE)
	var view := MultiMeshInstance3D.new()
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.multimesh = group
	view.visibility_range_end = seen
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return group


static func hidden(at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at)


func set_night(amount: float) -> void:
	if absf(amount - _night) < 0.004:
		return
	_night = amount
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("night", amount)
