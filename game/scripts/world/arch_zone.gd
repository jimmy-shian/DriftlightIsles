class_name ArchZone
extends Node3D

const ASSET_DIR := "res://assets/models/arch_zone/"
const UNLINED: Array[String] = ["crag", "grey", "ground", "ridge", "grass", "flowers"]
const FOLIAGE: Array[String] = ["grass", "flowers"]
const SHADOWLESS: Array[String] = ["grass", "flowers", "ground", "ridge", "crag_0", "crag_2", "lantern_glow", "arch_rune"]

@export var show_ink := true
@export var glow_strength := 1.2

var triangle_count := 0
var asset_names: Array[String] = []
var camera_eye := Vector3.ZERO
var camera_aim := Vector3.ZERO

var _materials: SoftMaterials


func _ready() -> void:
	_materials = SoftMaterials.new(show_ink, glow_strength).ground()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "layout.json"))
	camera_eye = _vector(layout["camera"]["eye"], 0)
	camera_aim = _vector(layout["camera"]["aim"], 0)
	var instances: Dictionary = layout["instances"]
	for asset: String in instances:
		_place(asset, instances[asset])


func _place(asset: String, rows: Array) -> void:
	var mesh := _load_mesh(asset)
	if mesh == null:
		push_error("missing asset: " + asset)
		return
	asset_names.append(asset)
	var node: GeometryInstance3D
	if rows.size() == 1:
		var single := MeshInstance3D.new()
		single.mesh = mesh
		single.transform = _transform(rows[0])
		node = single
	else:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = rows.size()
		for i in rows.size():
			multi.set_instance_transform(i, _transform(rows[i]))
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = multi
		node = batch
	node.name = asset
	if asset in SHADOWLESS:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	triangle_count += _triangles(mesh) * rows.size()


func _load_mesh(asset: String) -> ArrayMesh:
	var family := asset.get_slice("_", 0)
	var meshes := _materials.load_meshes(ASSET_DIR + asset + ".glb", family not in UNLINED)
	if meshes.is_empty():
		return null
	if family in FOLIAGE:
		meshes[0].surface_set_material(0, _materials.foliage)
	return meshes[0]


func _triangles(mesh: ArrayMesh) -> int:
	return SoftMaterials.triangles(mesh)


func _transform(row: Array) -> Transform3D:
	return Transform3D(_vector(row, 0), _vector(row, 3), _vector(row, 6), _vector(row, 9))


func _vector(row: Array, at: int) -> Vector3:
	return Vector3(row[at], row[at + 1], row[at + 2])
