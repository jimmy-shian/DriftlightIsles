class_name OuterIsles
extends Node3D

const ASSET_DIR: String = "res://assets/models/islands/"
const DETAIL_END: float = 230.0
const DETAIL_MARGIN: float = 4.0
const TURF_END: float = 55.0
const NEAR_PARTS: Array[String] = ["ground", "rocks", "green", "water", "glow"]
const FAR_PARTS: Array[String] = ["far_land", "far_green"]
const CASTERS: Array[String] = ["rocks", "green"]

var rows: Array[Dictionary] = []

var _materials: SoftMaterials
var _leaf: ShaderMaterial


func _init(materials: SoftMaterials = null) -> void:
	_materials = materials


func _ready() -> void:
	if _materials == null:
		_materials = SoftMaterials.new(false, 1.2)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "isles.json"))
	if not data is Dictionary:
		push_error("missing isles.json")
		return
	for row: Dictionary in data["isles"]:
		rows.append(row)
		_spawn_isle(row)


func row(id: String) -> Dictionary:
	for entry: Dictionary in rows:
		if entry["id"] == id:
			return entry
	return {}


func nearest(at: Vector3, within: float = 95.0) -> String:
	for entry: Dictionary in rows:
		if at.distance_to(vector(entry["center"])) < within:
			return entry["id"]
	return ""


func fishing_spots() -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for entry: Dictionary in rows:
		if not entry.has("lake"):
			continue
		var landing: Vector3 = vector(entry["landing"]) * Vector3(1.0, 0.0, 1.0)
		var at: Vector3 = vector(entry["center"]) + landing.normalized() * (float(entry["lake"]["radius"]) - 1.0)
		spots.append({"center": [at.x, at.y, at.z], "radius": 1.6, "habitat": "pond"})
	return spots


static func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func center(id: String) -> Vector3:
	return vector(row(id)["center"])


func spot(id: String, key: String) -> Vector3:
	return center(id) + vector(row(id)[key])


func _spawn_isle(entry: Dictionary) -> void:
	if _leaf == null:
		_leaf = _materials.leaf_paint()
	var id: String = entry["id"]
	var holder := Node3D.new()
	holder.name = id
	holder.position = vector(entry["center"])
	add_child(holder)
	var parts: Array = entry["parts"]
	var reach: float = float(entry["radius"]) * 1.5
	var box := AABB(Vector3(-reach, -reach, -reach), Vector3.ONE * reach * 2.0)
	var swap: float = DETAIL_END
	for part: String in NEAR_PARTS:
		if part in parts:
			for piece: MeshInstance3D in _spawn(holder, id + "_" + part, part in CASTERS):
				piece.custom_aabb = box
				piece.visibility_range_end = swap
	for part: String in FAR_PARTS:
		if part in parts:
			for piece: MeshInstance3D in _spawn(holder, id + "_" + part, false):
				piece.custom_aabb = box
				piece.visibility_range_begin = swap
	if "fall" in parts:
		_spawn(holder, id + "_fall", false)
	for i: int in int(entry["turf"]):
		for piece: MeshInstance3D in _spawn(holder, "%s_turf_%d" % [id, i], false):
			piece.visibility_range_end = TURF_END
			piece.visibility_range_end_margin = DETAIL_MARGIN
	holder.add_child(solid_body(ASSET_DIR + id + "_solid.glb"))
	if entry.has("lake"):
		_fill_lake(holder, entry["lake"])


static func unpack(path: String) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	if not ResourceLoader.exists(path):
		push_error("missing asset: " + path.get_file().get_basename())
		return pieces
	var root: Node = (load(path) as PackedScene).instantiate()
	for found: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		pieces.append(found)
	for piece: MeshInstance3D in pieces:
		piece.owner = null
		piece.get_parent().remove_child(piece)
	root.free()
	return pieces


static func solid_body(path: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for piece: MeshInstance3D in unpack(path):
		var shape := CollisionShape3D.new()
		var faces := ConcavePolygonShape3D.new()
		faces.backface_collision = true
		faces.set_faces(piece.mesh.get_faces())
		shape.shape = faces
		shape.transform = piece.transform
		body.add_child(shape)
		piece.free()
	return body


func _spawn(holder: Node3D, asset: String, shadow: bool) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = unpack(ASSET_DIR + asset + ".glb")
	for piece: MeshInstance3D in pieces:
		for i: int in piece.mesh.get_surface_count():
			var source: Material = piece.mesh.surface_get_material(i)
			piece.set_surface_override_material(i, _materials.tuft_paint(source.resource_name if source else "") if "_turf_" in asset else _leaf if asset.ends_with("_green") and not asset.ends_with("_far_green") else _materials.pick(source.resource_name if source else "", false))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(piece)
	return pieces


func _open_mouth(holder: Node3D, radius: float) -> void:
	var skin: ShaderMaterial = _materials.water.duplicate()
	skin.shader = preload("res://shaders/lake_creek.gdshader")
	skin.render_priority = 1
	ShaderFeed.watch(skin)
	for piece: Node in holder.get_children():
		if piece is MeshInstance3D and "_water" in str(piece.name):
			(piece as MeshInstance3D).set_surface_override_material(0, skin)
	var way := Vector3(0.821, 0.0, 0.571)
	for side: float in [-1.0, 1.0]:
		var drops: CPUParticles3D = _mouth_drops(way)
		drops.position = way * (radius + 1.2) + Vector3(-way.z, 0.0, way.x) * side * 2.5
		holder.add_child(drops)


func _mouth_drops(way: Vector3) -> CPUParticles3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.render_priority = 2
	var bead := SphereMesh.new()
	bead.radius = 0.024
	bead.height = 0.06
	bead.radial_segments = 6
	bead.rings = 3
	bead.material = paint
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.24])
	fade.colors = PackedColorArray([Color(0.99, 0.96, 0.86, 0.6), Color(0.99, 0.96, 0.86, 0.5), Color(0.99, 0.96, 0.86, 0.0)])
	var drops := CPUParticles3D.new()
	drops.name = "MouthDrops"
	drops.mesh = bead
	drops.amount = 5
	drops.lifetime = 1.2
	drops.randomness = 1.0
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(0.5, 0.0, 0.5)
	drops.direction = Vector3.UP + way * 0.35
	drops.spread = 14.0
	drops.initial_velocity_min = 0.7
	drops.initial_velocity_max = 1.05
	drops.gravity = Vector3.DOWN * 9.0
	drops.color_ramp = fade
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.visibility_range_end = 25.0
	return drops


func _fill_lake(holder: Node3D, lake: Dictionary) -> void:
	var water := WaterBody.new()
	water.name = "Lake"
	water.built = false
	water.radius = lake["radius"]
	water.depth = lake["depth"]
	water.ragged = true
	holder.add_child(water)
	water.add_surface(0.16)
	_open_mouth(holder, water.radius)
	for i: int in 2:
		var school := FishSchool.new()
		school.position = Vector3(0.0, -1.1 - i * 0.6, 0.0)
		school.reach = water.radius * (0.24 - 0.04 * i)
		school.count = 8 - 2 * i
		school.mesh_path = "res://assets/models/fishing/fish_%d.glb" % (1 + i * 2)
		holder.add_child(school)
