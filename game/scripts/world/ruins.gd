class_name Ruins
extends Node3D

signal settled

const ASSET_DIR: String = "res://assets/models/ruins/"
const SITE_END: float = 260.0
const STONE_END: float = 120.0
const HALO_END: float = 42.0
const FADE: float = 6.0
const SOLID_KIND: String = "zone_craft"
const STONE_SHAPE: Vector3 = Vector3(0.78, 1.3, 0.62)
const KEEPOUT: StringName = &"dig_keepout"
const STONE_KEEP: float = 6.0
const SITE_KEEP: float = 5.0
const HALO_NEW: Color = Color("ffe2a0")
const HALO_HEARD: Color = Color("a9d8d2")

var sites: Array[Dictionary] = []
var stones: Dictionary[String, Dictionary] = {}
var shows: Dictionary[String, Dictionary] = {}
var is_settled: bool = false
var extra: Dictionary = {}

var _materials: SoftMaterials
var _heard: Dictionary = {}


func _ready() -> void:
	_materials = SoftMaterials.new(false, 1.05)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "ruins.json"))
	if not data is Dictionary:
		push_error("missing ruins.json")
		return
	for row: Dictionary in data["sites"]:
		var site: Dictionary = row.duplicate(true)
		site["at"] = OuterIsles.vector(row["at"])
		sites.append(site)
		if site["model"] != "":
			_place_site(site)
	for row: Dictionary in data["shows"]:
		if extra.has(row["story"]):
			shows[row["story"]] = {"kind": row["kind"], "at": OuterIsles.vector(row["at"]), "yaw": float(row["yaw"])}
	var rows: Array = []
	for row: Dictionary in data["stones"]:
		if extra.has(row["story"]) and not extra[row["story"]].has("stone"):
			rows.append(row)
	for id: String in extra:
		if (extra[id] as Dictionary).has("stone"):
			rows.append({"story": id, "at": extra[id]["stone"]["at"], "yaw": extra[id]["stone"]["yaw"]})
	_settle.call_deferred(rows)


func site(id: String) -> Dictionary:
	for row: Dictionary in sites:
		if row["id"] == id:
			return row
	return {}


func mark_heard(id: String) -> void:
	_heard[id] = true
	if not stones.has(id):
		return
	var halo: ShaderMaterial = stones[id]["halo"]
	halo.set_shader_parameter("tint", HALO_HEARD)
	halo.set_shader_parameter("power", 0.2)


static func holds(site: Dictionary, point: Vector3) -> bool:
	var local: Vector3 = (point - (site["at"] as Vector3)).rotated(Vector3.UP, -float(site["yaw"]))
	if site.has("inside"):
		var low: Vector3 = OuterIsles.vector(site["inside"][0])
		var high: Vector3 = OuterIsles.vector(site["inside"][1])
		return AABB(low, high - low).has_point(local)
	return Vector2(local.x, local.z).length() < float(site["reach"]) and absf(local.y) < float(site["tall"])


func _load(asset: String) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = OuterIsles.unpack(ASSET_DIR + asset + ".glb")
	for piece: MeshInstance3D in pieces:
		for i: int in piece.mesh.get_surface_count():
			piece.set_surface_override_material(i, _materials.pick(_kind(piece.mesh, i), false))
	return pieces


func _kind(mesh: Mesh, surface: int) -> String:
	var source: Material = mesh.surface_get_material(surface)
	return source.resource_name if source else ""


func _place_site(site: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = str(site["id"])
	holder.position = site["at"]
	holder.rotation.y = float(site["yaw"])
	_guard(holder, maxf(float(site.get("keep", 0.0)), SITE_KEEP))
	add_child(holder)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	for piece: MeshInstance3D in _load(site["model"]):
		piece.visibility_range_end = SITE_END
		piece.visibility_range_end_margin = FADE
		holder.add_child(piece)
		for i: int in piece.mesh.get_surface_count():
			if _kind(piece.mesh, i) != SOLID_KIND:
				continue
			var faces := ConcavePolygonShape3D.new()
			faces.backface_collision = true
			faces.set_faces(_faces(piece.mesh, i))
			var shape := CollisionShape3D.new()
			shape.shape = faces
			shape.transform = piece.transform
			body.add_child(shape)


func _guard(node: Node3D, reach: float) -> void:
	node.set_meta("keepout_radius", reach)
	node.add_to_group(KEEPOUT)


func _faces(mesh: Mesh, surface: int) -> PackedVector3Array:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		faces.append(vertices[index])
	return faces


func _settle(rows: Array) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var source: Array[MeshInstance3D] = []
	if not rows.is_empty():
		source = _load("bookmark")
	if source.is_empty():
		is_settled = true
		settled.emit()
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for row: Dictionary in rows:
		var at: Vector3 = OuterIsles.vector(row["at"])
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.DOWN * 3.0, 1)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			at = hit["position"]
		_place_stone(str(row["story"]), at, float(row["yaw"]), source[0])
	for piece: MeshInstance3D in source:
		piece.free()
	for id: String in _heard:
		mark_heard(id)
	is_settled = true
	settled.emit()


func _place_stone(id: String, at: Vector3, yaw: float, source: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Stone_" + id.replace(".", "_")
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	body.rotation.y = yaw
	var box := BoxShape3D.new()
	box.size = STONE_SHAPE
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = STONE_SHAPE.y * 0.5
	body.add_child(shape)
	var view: MeshInstance3D = source.duplicate()
	view.visibility_range_end = STONE_END
	view.visibility_range_end_margin = FADE
	body.add_child(view)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.7, 2.7)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/story_glow.gdshader")
	paint.set_shader_parameter("tint", HALO_NEW)
	paint.set_shader_parameter("power", 0.42)
	paint.set_shader_parameter("near_fade", Vector2(14.0, HALO_END))
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.material_override = paint
	halo.position.y = 0.95
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visibility_range_end = HALO_END
	body.add_child(halo)
	_guard(body, STONE_KEEP)
	add_child(body)
	stones[id] = {"at": at, "yaw": yaw, "node": body, "halo": paint}
