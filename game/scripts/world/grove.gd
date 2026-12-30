class_name Grove
extends Node3D

const DIR: String = "res://assets/models/grove/"
const FLORA_DIR: String = "res://assets/models/flora/"
const RUINS: String = "res://assets/models/ruins/ruins.json"
const BORROWED: Array[String] = ["fern", "plume", "shroom", "frost", "reed", "lily"]
const NEAR: Dictionary = {"tree": 26.0, "bush": 15.0, "cover": 0.0}
const TREE_END: float = 430.0
const BUSH_END: float = 95.0
const HOLD: float = 3.0
const SHADE: Dictionary = {"tree": 60.0, "bush": 26.0}
const STEP: float = 1.2
const TURN: float = 0.99
const AROUND: float = 7.0
const MARGIN: float = 0.42
const ROOM_SITE: float = 2.2
const ROOM_STONE: float = 2.6
const TRUNKS: Dictionary = {
	"ancient": [1.15, 3.2], "elder": [1.05, 3.2], "leaning": [0.42, 1.7], "poplar": [0.27, 2.6], "linden": [0.52, 2.6], "sapling": [0.14, 1.5],
	"cherry": [0.36, 1.7], "tallfir": [0.24, 1.6], "firlet": [0.16, 0.8], "alder": [0.42, 1.8], "marsh": [0.27, 2.6], "willow": [0.42, 2.2],
	"swept": [0.42, 1.2], "cushion": [0.28, 1.2], "golden": [0.14, 1.5], "gnarl": [0.58, 1.8], "tallsnow": [0.24, 1.6], "snowlet": [0.16, 0.8],
	"birch": [0.28, 2.4], "glowcap": [0.24, 1.6], "mossrock": [0.72, 0.75], "coldrock": [0.72, 0.75], "log": [0.3, 3.5], "snowlog": [0.3, 3.5],
}
const LYING: Array[String] = ["log", "snowlog"]
const GLOW: Vector2 = Vector2(0.16, 0.56)
const FLOATS: int = 20


class Crop:
	var kind: String
	var group: String
	var spots: Array[Array] = []
	var near: MultiMeshInstance3D
	var far: MultiMeshInstance3D
	var shade: MultiMeshInstance3D
	var close: PackedByteArray = PackedByteArray()
	var trod: Dictionary[int, bool] = {}
	var near_tris: int = 0
	var far_tris: int = 0


class Sector:
	var id: String
	var box: AABB
	var eye: Vector3 = Vector3.INF
	var look: Vector3 = Vector3.ZERO
	var crops: Array[Crop] = []


var book: Dictionary = {}
var pond: PondWater
var _brush_cells: Dictionary[Vector2i, Array] = {}
var sectors: Array[Sector] = []
var clear_spots: Array[Dictionary] = []

var _materials: SoftMaterials
var _skins: Array[ShaderMaterial] = []
var _meshes: Dictionary[String, ArrayMesh] = {}
var _blocks: Array[Vector3] = []
var _narrow: float = -1.0


func _ready() -> void:
	add_to_group("grove")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "grove.json"))
	if not data is Dictionary:
		push_error("missing grove.json")
		set_process(false)
		return
	_materials = SoftMaterials.new(false, 1.2)
	book = data["kinds"]
	_read_ruins()
	for isle: Dictionary in data["isles"]:
		for row: Array in isle["clear"]:
			clear_spots.append({"isle": isle["id"], "at": Vector2(row[0], row[1]), "radius": float(row[2]), "use": row[3]})
		_settle(isle)


func set_glow(night: float) -> void:
	for skin: ShaderMaterial in _skins:
		skin.set_shader_parameter("glow", lerpf(GLOW.x, GLOW.y, night))


func rows(isle: String, kind: String) -> Array[Array]:
	var found: Array[Array] = []
	for sector: Sector in sectors:
		if sector.id == isle:
			for crop: Crop in sector.crops:
				if crop.kind == kind:
					found.append_array(crop.spots)
	return found


func hero_tree_spots(kinds: Array[String]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for sector: Sector in sectors:
		for crop: Crop in sector.crops:
			if crop.group != "tree" or crop.kind not in kinds:
				continue
			var shape: Dictionary = book[crop.kind]
			for row: Array in crop.spots:
				found.append({
					"kind": crop.kind, "at": Vector3(row[0], row[1], row[2]),
					"size": float(row[4]), "turn": float(row[3]),
					"height": float(shape["height"]), "radius": float(shape["radius"]),
				})
	return found


func cost(camera: Camera3D) -> int:
	_aim(camera)
	refresh(camera.global_position, -camera.global_basis.z)
	var total: int = 0
	var frustum: Array[Plane] = camera.get_frustum()
	for sector: Sector in sectors:
		for crop: Crop in sector.crops:
			for view: MultiMeshInstance3D in [crop.near, crop.far, crop.shade]:
				if view != null and view.visible and (view == crop.shade or _seen(frustum, view.custom_aabb)):
					total += view.multimesh.visible_instance_count * (crop.near_tris if view == crop.near else crop.far_tris)
	return total


func draws(camera: Camera3D) -> int:
	var total: int = 0
	var frustum: Array[Plane] = camera.get_frustum()
	for sector: Sector in sectors:
		for crop: Crop in sector.crops:
			for view: MultiMeshInstance3D in [crop.near, crop.far, crop.shade]:
				if view != null and view.visible and (view == crop.shade or _seen(frustum, view.custom_aabb)):
					total += 1
	return total


func refresh(eye: Vector3, look: Vector3 = Vector3.ZERO) -> void:
	for sector: Sector in sectors:
		_sort(sector, eye, look)


func _aim(camera: Camera3D) -> void:
	var frame: Vector2 = camera.get_viewport().get_visible_rect().size
	var slope: float = tan(deg_to_rad(camera.fov) * 0.5)
	_narrow = cos(minf(atan(slope * Vector2(frame.x / maxf(frame.y, 1.0), 1.0).length()) + MARGIN, PI))


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or sectors.is_empty():
		return
	var eye: Vector3 = camera.global_position
	var look: Vector3 = -camera.global_basis.z
	var first: Sector = null
	var closest: float = INF
	for sector: Sector in sectors:
		var gap: float = eye.distance_to(eye.clamp(sector.box.position, sector.box.end))
		if gap < closest and (not sector.eye.is_finite() or sector.eye.distance_to(eye) > STEP + gap * 0.06 or sector.look.dot(look) < TURN):
			first = sector
			closest = gap
	if first != null:
		_aim(camera)
		_sort(first, eye, look)


static func _seen(frustum: Array[Plane], box: AABB) -> bool:
	for plane: Plane in frustum:
		if plane.distance_to(box.get_support(-plane.normal)) > 0.0:
			return false
	return true


func _read_ruins() -> void:
	if not FileAccess.file_exists(RUINS):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUINS))
	if not data is Dictionary:
		return
	for row: Dictionary in data.get("sites", []):
		if row.has("at") and str(row.get("model", "")) != "":
			_blocks.append(Vector3(row["at"][0], row["at"][2], float(row.get("reach", 5.0)) + ROOM_SITE))
	for row: Dictionary in data.get("stones", []):
		if row.has("at"):
			_blocks.append(Vector3(row["at"][0], row["at"][2], ROOM_STONE))


func _blocked(x: float, z: float) -> bool:
	for block: Vector3 in _blocks:
		if Vector2(x - block.x, z - block.y).length() < block.z:
			return true
	return false


func brush_near(at: Vector3, radius: float) -> bool:
	var cell := Vector2i(floori(at.x / 4.0), floori(at.z / 4.0))
	for x: int in range(cell.x - 1, cell.x + 2):
		for z: int in range(cell.y - 1, cell.y + 2):
			var key := Vector2i(x, z)
			if not _brush_cells.has(key):
				continue
			for bush: Vector4 in _brush_cells[key]:
				var gap := Vector2(at.x - bush.x, at.z - bush.z)
				if absf(at.y - bush.y) < 1.4 and gap.length_squared() < (radius + bush.w) * (radius + bush.w):
					return true
	return false


func _settle(isle: Dictionary) -> void:
	var table: Dictionary[int, Sector] = {}
	var split: bool = isle["id"] == "home"
	for kind: String in isle["rows"]:
		var group: String = book[kind]["group"] if book.has(kind) else "cover"
		var made: Dictionary[int, Crop] = {}
		for row: Array in isle["rows"][kind]:
			if _blocked(row[0], row[2]):
				continue
			var foot := Vector3(row[0], row[1], row[2])
			if pond != null and group == "cover" and kind not in ["lily", "reed"] and pond.covers(foot):
				continue
			if group == "bush" and not TRUNKS.has(kind):
				var cell := Vector2i(floori(foot.x / 4.0), floori(foot.z / 4.0))
				if not _brush_cells.has(cell):
					_brush_cells[cell] = []
				var width := clampf(float(book[kind]["radius"]) * float(row[4]) * 0.66, 0.28, 1.25)
				_brush_cells[cell].append(Vector4(foot.x, foot.y, foot.z, width))
			var key: int = (1 if float(row[0]) > 8.0 else 0) + (2 if float(row[2]) > 0.0 else 0) if split else 0
			if not table.has(key):
				var sector := Sector.new()
				sector.id = isle["id"]
				sector.box = AABB(Vector3(row[0], row[1], row[2]), Vector3.ZERO)
				table[key] = sector
				sectors.append(sector)
			if not made.has(key):
				var crop := Crop.new()
				crop.kind = kind
				crop.group = group
				made[key] = crop
				table[key].crops.append(crop)
			made[key].spots.append(row)
			table[key].box = table[key].box.expand(Vector3(row[0], row[1], row[2]))
		for crop: Crop in made.values():
			_plant(crop)
	var body := StaticBody3D.new()
	body.name = "Trunks_" + str(isle["id"])
	body.collision_layer = 1
	body.collision_mask = 0
	for sector: Sector in table.values():
		for crop: Crop in sector.crops:
			if TRUNKS.has(crop.kind):
				for row: Array in crop.spots:
					body.add_child(_post(crop.kind, row))
	add_child(body)


func _post(kind: String, row: Array) -> CollisionShape3D:
	var size: float = row[4]
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = float(TRUNKS[kind][0]) * size
	post.height = float(TRUNKS[kind][1]) * size
	shape.shape = post
	var turn := Basis(Vector3.UP, float(row[3]))
	var at := Vector3(row[0], row[1], row[2])
	if kind in LYING:
		shape.transform = Transform3D(turn * Basis(Vector3.BACK, PI * 0.5), at + Vector3.UP * 0.26 * size)
	else:
		shape.position = at + Vector3.UP * post.height * 0.5
	return shape


func _plant(crop: Crop) -> void:
	var near_mesh: ArrayMesh = _mesh(crop.kind)
	crop.near_tris = SoftMaterials.triangles(near_mesh)
	crop.close.resize(crop.spots.size())
	crop.near = _view(near_mesh, crop.spots.size())
	if crop.group == "cover":
		return
	var far_mesh: ArrayMesh = _mesh(crop.kind + "_far") if ResourceLoader.exists(DIR + crop.kind + "_far.glb") else near_mesh
	crop.far_tris = SoftMaterials.triangles(far_mesh)
	crop.far = _view(far_mesh, crop.spots.size())
	crop.shade = _view(far_mesh, crop.spots.size())
	crop.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _view(mesh: ArrayMesh, count: int) -> MultiMeshInstance3D:
	var crowd: MultiMesh = SoftMaterials.crowd(mesh, count)
	crowd.visible_instance_count = 0
	var view: MultiMeshInstance3D = SoftMaterials.crowd_view(crowd)
	view.visible = false
	add_child(view)
	return view


func _mesh(name_of: String) -> ArrayMesh:
	if _meshes.has(name_of):
		return _meshes[name_of]
	var folder: String = FLORA_DIR if name_of in BORROWED else DIR
	var scene: Node = (load(folder + name_of + ".glb") as PackedScene).instantiate()
	var mesh: ArrayMesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
	scene.free()
	for i: int in mesh.get_surface_count():
		var source: Material = mesh.surface_get_material(i)
		var title: String = source.resource_name if source else ""
		mesh.surface_set_material(i, _wild(name_of) if title == "zone_flora" else _materials.pick(title, false))
	_meshes[name_of] = mesh
	return mesh


func shape_of(kind: String) -> TriangleMesh:
	return _mesh(kind + "_far" if ResourceLoader.exists(DIR + kind + "_far.glb") else kind).generate_triangle_mesh()


func box_of(kind: String) -> AABB:
	return _mesh(kind).get_aabb()


func _wild(kind: String) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/flora.gdshader")
	skin.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	skin.set_shader_parameter("meadow_map", preload("res://assets/textures/meadow_wash.png"))
	if kind.begins_with("glowcap") or kind == "shroom":
		skin.set_shader_parameter("thin", 0.0)
		skin.set_shader_parameter("body_from", 1000.0)
		skin.set_shader_parameter("glow", GLOW.x)
		_skins.append(skin)
	if kind == "lily":
		skin.set_shader_parameter("bob", 0.012)
	ShaderFeed.watch(skin)
	return skin


func _sort(sector: Sector, eye: Vector3, look: Vector3) -> void:
	sector.eye = eye
	sector.look = look
	var gap: float = eye.distance_to(eye.clamp(sector.box.position, sector.box.end))
	for crop: Crop in sector.crops:
		var reach: float = BUSH_END if crop.group == "bush" else (TREE_END if crop.group == "tree" else 60.0)
		if gap > reach:
			for view: MultiMeshInstance3D in [crop.near, crop.far, crop.shade]:
				if view != null:
					view.visible = false
			continue
		_deal(crop, eye, look, reach)


func _deal(crop: Crop, eye: Vector3, look: Vector3, reach: float) -> void:
	var near := PackedFloat32Array()
	var far := PackedFloat32Array()
	var shade := PackedFloat32Array()
	var near_box := AABB()
	var far_box := AABB()
	var shade_box := AABB()
	var swap: float = NEAR[crop.group]
	var cover: bool = crop.group == "cover"
	var tall: float = float(book[crop.kind]["height"]) if book.has(crop.kind) else 2.0
	var wide: float = float(book[crop.kind]["radius"]) + 0.6 if book.has(crop.kind) else 1.4
	for i: int in crop.spots.size():
		if crop.trod.has(i):
			continue
		var row: Array = crop.spots[i]
		var at := Vector3(row[0], row[1], row[2])
		var size: float = row[4]
		var gap: float = eye.distance_to(at)
		var limit: float = float(row[8]) if cover else reach
		if gap > limit:
			continue
		var hidden: bool = look != Vector3.ZERO and gap > AROUND + wide * size and (at - eye).dot(look) < gap * _narrow
		var shaded: bool = not cover and gap < float(SHADE[crop.group]) + wide * size
		if hidden and not shaded:
			continue
		var fade: float = 1.0 - smoothstep(limit * 0.72, limit, gap)
		var full: float = size * (maxf(fade, 0.02) if cover or crop.group == "bush" else 1.0)
		var turn := Basis(Vector3.UP, float(row[3])).scaled(Vector3.ONE * full)
		var chunk := PackedFloat32Array([
			turn.x.x, turn.y.x, turn.z.x, at.x, turn.x.y, turn.y.y, turn.z.y, at.y, turn.x.z, turn.y.z, turn.z.z, at.z,
			row[5], row[6], row[7], 1.0, row[9], row[10], row[11], 1000.0,
		])
		var own := AABB(at - Vector3(wide, 3.6 if crop.kind == "vine" else 0.6, wide) * size, Vector3(wide * 2.0, tall + 1.2 + (3.6 if crop.kind == "vine" else 0.0), wide * 2.0) * size)
		var close: bool = cover or gap < swap * maxf(size, 1.0) + (HOLD if crop.close[i] == 1 else 0.0)
		crop.close[i] = 1 if close else 0
		if close and not hidden:
			near_box = own if near.is_empty() else near_box.merge(own)
			near.append_array(chunk)
		elif not hidden:
			far_box = own if far.is_empty() else far_box.merge(own)
			far.append_array(chunk)
		if shaded:
			shade_box = own if shade.is_empty() else shade_box.merge(own)
			shade.append_array(chunk)
	_fill(crop.near, near, near_box)
	if not cover:
		_fill(crop.far, far, far_box)
		_fill(crop.shade, shade, shade_box)


func _fill(view: MultiMeshInstance3D, data: PackedFloat32Array, box: AABB) -> void:
	var count: int = data.size() / FLOATS
	view.visible = count > 0
	view.multimesh.visible_instance_count = count
	if count == 0:
		return
	data.resize(view.multimesh.instance_count * FLOATS)
	view.multimesh.buffer = data
	view.custom_aabb = box
