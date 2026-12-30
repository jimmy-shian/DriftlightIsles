class_name IslandWorld
extends Node3D

const ASSET_DIR: String = "res://assets/models/world_m1/"
const VISIBLE: Array[String] = [
	"home_ground", "boulders", "isle_ground", "pillars_warm", "pillars_cool", "water", "falls", "foam", "far_isle", "clouds",
	"arch", "arch_rune", "altar", "altar_rune", "bridge", "terrace_stairs", "isle_stairs", "lanterns", "lantern_glows", "turf",
]
const SOLID: Array[String] = ["solid_home", "solid_isle"]
const CASTERS: Array[String] = ["arch", "altar", "bridge", "terrace_stairs", "isle_stairs", "lanterns", "boulders", "pillars_warm", "pillars_cool"]
const INKED: Array[String] = ["arch", "altar", "bridge", "terrace_stairs", "isle_stairs", "lanterns"]

@export var plant_unify_start: float = 28.0
@export var plant_unify_end: float = 44.0
@export var rock_unify_start: float = 38.0
@export var rock_unify_end: float = 72.0
@export var turf_distance: float = 48.0
@export var detail_margin: float = 3.0
@export var show_ink: bool = true
@export var glow_strength: float = 1.2

var layout: Dictionary = {}
var isles: OuterIsles
var core_room: CoreRoom
var pond: PondWater

var _materials: SoftMaterials


func _ready() -> void:
	_materials = SoftMaterials.new(show_ink, glow_strength).ground()
	_materials.set_unify(Vector2(plant_unify_start, plant_unify_end), Vector2(rock_unify_start, rock_unify_end))
	layout = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "layout.json"))
	for asset: String in VISIBLE:
		var shadow: bool = asset in CASTERS
		for piece: MeshInstance3D in _spawn(asset, asset in INKED, shadow):
			if asset == "turf":
				piece.visibility_range_end = turf_distance
				piece.visibility_range_end_margin = detail_margin
	_spawn_pair("clutter_near", "clutter_far", plant_unify_end, false)
	_spawn_pair("home_rocks", "home_rocks_far", rock_unify_end, false)
	_spawn_pond()
	_spawn_fall_mist()
	StreamWater.fill(self, _materials.stream_paint())
	for asset: String in SOLID:
		_spawn_solid(asset)
	isles = OuterIsles.new(_materials)
	isles.name = "OuterIsles"
	add_child(isles)
	(layout["fishing_spots"] as Array).append_array(isles.fishing_spots())
	core_room = CoreRoom.new(SoftMaterials.new(false, glow_strength))
	core_room.name = "CoreRoom"
	add_child(core_room)


func cloud_material() -> ShaderMaterial:
	return _materials.cloud


func point(key: String) -> Vector3:
	var row: Array = layout[key]
	return Vector3(row[0], row[1], row[2])


func _spawn(asset: String, inked: bool, shadow: bool) -> Array[MeshInstance3D]:
	var holder: Node3D = Node3D.new()
	holder.name = asset
	add_child(holder)
	var pieces: Array[MeshInstance3D] = OuterIsles.unpack(ASSET_DIR + asset + ".glb")
	for piece: MeshInstance3D in pieces:
		for i: int in piece.mesh.get_surface_count():
			var source: Material = piece.mesh.surface_get_material(i)
			piece.set_surface_override_material(i, _materials.tuft_paint(source.resource_name if source else "") if asset == "turf" else _materials.pick(source.resource_name if source else "", inked))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(piece)
	return pieces


func _spawn_pair(near_asset: String, far_asset: String, unify_end: float, far_shadow: bool) -> void:
	var near: Dictionary[String, MeshInstance3D] = _by_cell(_spawn(near_asset, false, true))
	var far: Dictionary[String, MeshInstance3D] = _by_cell(_spawn(far_asset, false, far_shadow))
	for cell: String in near:
		if cell not in far:
			push_error("missing far piece: " + far_asset + " " + cell)
			continue
		var box: AABB = near[cell].mesh.get_aabb().merge(far[cell].mesh.get_aabb())
		var swap: float = unify_end + box.size.length() * 0.5 + detail_margin
		near[cell].custom_aabb = box
		near[cell].visibility_range_end = swap
		far[cell].custom_aabb = box
		far[cell].visibility_range_begin = swap


func _by_cell(pieces: Array[MeshInstance3D]) -> Dictionary[String, MeshInstance3D]:
	var cells: Dictionary[String, MeshInstance3D] = {}
	for piece: MeshInstance3D in pieces:
		cells[piece.name.get_slice("_", 1)] = piece
	return cells


func _spawn_solid(asset: String) -> void:
	var body: StaticBody3D = OuterIsles.solid_body(ASSET_DIR + asset + ".glb")
	body.name = asset
	add_child(body)


func _spawn_pond() -> void:
	pond = PondWater.new()
	pond.name = "HomePond"
	pond.built = false
	var paint := _materials.pond_paint()
	for piece: MeshInstance3D in get_node("water").find_children("*", "MeshInstance3D", true, false):
		if not str(piece.name).begins_with("pond"):
			continue
		for surface: int in piece.mesh.get_surface_count():
			if piece.get_surface_override_material(surface) == _materials.water:
				piece.set_surface_override_material(surface, paint)
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			var a: Vector3 = piece.transform * faces[i]
			var b: Vector3 = piece.transform * faces[i + 1]
			var c: Vector3 = piece.transform * faces[i + 2]
			pond.position.y = a.y
			pond.add_triangle(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))
	add_child(pond)


func _spawn_fall_mist() -> void:
	const SEGMENTS: int = 12
	var target := point("look")
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lane: int in range(-1, 2):
		var width := 12.8 if lane == 0 else 8.4
		var height := 5.2 if lane == 0 else 3.6
		var opacity := 0.50 if lane == 0 else (0.33 if lane < 0 else 0.38)
		var depth := 2.1 if lane == 0 else 3.7 + lane * 0.3
		var start := (lane + 1) * (SEGMENTS + 1) * 2
		for i: int in range(SEGMENTS + 1):
			var u := float(i) / SEGMENTS
			var across := u - 0.5
			var x := lane * 4.8 + across * width
			var z := depth + across * across * 3.2
			for j: int in 2:
				mesh_builder.set_uv(Vector2(u, j))
				mesh_builder.set_color(Color(1.0, 1.0, 1.0, opacity))
				mesh_builder.add_vertex(Vector3(x, j * height, z))
			if i < SEGMENTS:
				var k := start + i * 2
				for index: int in [k, k + 1, k + 2, k + 2, k + 1, k + 3]:
					mesh_builder.add_index(index)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/fall_mist.gdshader")
	mist.set_shader_parameter("grain", _materials.fall.get_shader_parameter("grain"))
	ShaderFeed.watch(mist)
	var view := MeshInstance3D.new()
	view.name = "FallMist"
	view.position = Vector3(target.x, pond.position.y - 0.36, target.z + 6.0)
	view.mesh = mesh_builder.commit()
	view.material_override = mist
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
