class_name CoreRoom
extends Node3D

const ASSET_DIR: String = "res://assets/models/core_room/"
const DETAIL_END: float = 190.0

var info: Dictionary = {}

var _materials: SoftMaterials
var _limestone: ShaderMaterial
var _masonry: ShaderMaterial


func _init(materials: SoftMaterials = null) -> void:
	_materials = materials


func _ready() -> void:
	if _materials == null:
		_materials = SoftMaterials.new(false, 1.2)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "core_room.json"))
	if not data is Dictionary:
		push_error("missing core_room.json")
		return
	info = data
	_limestone = _materials.rock.duplicate() as ShaderMaterial
	_limestone.set_shader_parameter("wc_cobble", SoftMaterials.WC_COBBLE)
	_limestone.set_shader_parameter("am_rockface", SoftMaterials.AM_ROCKFACE)
	_limestone.set_shader_parameter("chamber", true)
	ShaderFeed.watch(_limestone)
	_masonry = _materials.surface.duplicate() as ShaderMaterial
	_masonry.set_shader_parameter("land", true)
	_masonry.set_shader_parameter("wc_cobble", SoftMaterials.WC_COBBLE)
	ShaderFeed.watch(_masonry)
	var middle: Vector3 = spot("core")
	var near: Array[MeshInstance3D] = _spawn("core_rocks", true)
	for part: String in ["core_built", "core_glow"]:
		near.append_array(_spawn(part, false))
	var far: Array[MeshInstance3D] = _spawn("core_far", false)
	for piece: MeshInstance3D in near:
		piece.visibility_range_end = DETAIL_END
	for piece: MeshInstance3D in far:
		piece.visibility_range_begin = DETAIL_END
	var pieces: Array[MeshInstance3D] = near + far
	var whole := AABB()
	for i: int in pieces.size():
		var box: AABB = pieces[i].transform * pieces[i].mesh.get_aabb()
		whole = box if i == 0 else whole.merge(box)
	for piece: MeshInstance3D in pieces:
		piece.custom_aabb = piece.transform.affine_inverse() * whole
	add_child(OuterIsles.solid_body(ASSET_DIR + "core_solid.glb"))
	var light := OmniLight3D.new()
	light.name = "CoreLight"
	light.position = middle + Vector3(0.0, 2.8, 0.0)
	light.light_color = Color(1.0, 0.88, 0.68)
	light.light_energy = 2.65
	light.omni_range = 19.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 15.0
	add_child(light)
	_spawn_orb(middle + Vector3(0.0, 2.75, 0.0))


func _spawn_orb(at: Vector3) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.95
	ball.height = 2.1
	ball.radial_segments = 40
	ball.rings = 20
	var veil := QuadMesh.new()
	veil.size = Vector2(5.2, 5.2)
	for pair: Array in [[ball, preload("res://shaders/core_orb.gdshader")], [veil, preload("res://shaders/core_halo.gdshader")]]:
		var paint := ShaderMaterial.new()
		paint.shader = pair[1]
		if pair[0] == ball:
			paint.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
		var piece := MeshInstance3D.new()
		piece.mesh = pair[0]
		piece.material_override = paint
		piece.position = at
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.visibility_range_end = DETAIL_END
		add_child(piece)


func spot(key: String) -> Vector3:
	return OuterIsles.vector(info[key])


func way() -> Array[Vector3]:
	var points: Array[Vector3] = [spot("entry")]
	for values: Array in info["path"]:
		points.append(OuterIsles.vector(values))
	return points


func _spawn(asset: String, shadow: bool) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = OuterIsles.unpack(ASSET_DIR + asset + ".glb")
	for piece: MeshInstance3D in pieces:
		for i: int in piece.mesh.get_surface_count():
			var source: Material = piece.mesh.surface_get_material(i)
			var paint := _materials.pick(source.resource_name if source else "", false)
			if asset == "core_built" and paint == _materials.surface:
				paint = _masonry
			piece.set_surface_override_material(i, _limestone if paint == _materials.rock else paint)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
	return pieces
