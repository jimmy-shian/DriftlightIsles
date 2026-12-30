extends Node3D

const HOME_TREES: Dictionary = {
	Vector2i(-18, 0): "willow", Vector2i(-19, -4): "sapling", Vector2i(-15, -7): "linden",
	Vector2i(-11, -5): "poplar", Vector2i(-8, -4): "cherry", Vector2i(-5, -7): "sapling",
	Vector2i(-9, -14): "alder", Vector2i(-3, -16): "poplar", Vector2i(1, -12): "linden",
	Vector2i(9, -14): "poplar", Vector2i(13, -12): "alder", Vector2i(12, -8): "cherry",
	Vector2i(17, -5): "linden", Vector2i(15, 1): "sapling", Vector2i(15, 6): "alder",
	Vector2i(17, 9): "poplar", Vector2i(14, 13): "sapling", Vector2i(-17, 9): "sapling",
	Vector2i(-14, 12): "alder", Vector2i(-11, 16): "cherry",
}
const TREES: Array[String] = ["linden", "alder", "poplar", "cherry", "sapling", "willow"]
const SHRUBS: Array[String] = ["azalea", "bramble", "mossrock"]
const MODELS: String = "res://assets/models/grove/"


class Plant:
	var kind: String
	var pose: Transform3D
	var tint: Color
	var wet: bool = false


static var _meshes: Dictionary[String, ArrayMesh] = {}

var _land: LabIsland
var _seed: int
var _home: bool
var _patches := FastNoiseLite.new()
var _chunks: Dictionary[Vector3i, Array] = {}
var _views: Dictionary[String, MultiMeshInstance3D] = {}
var _changed: bool = false
var _water_stamp: int = -1
var _shore: Dictionary[int, float] = {}
var _props_stamp: int = 0
var _heart: Vector3 = Vector3.INF
var _tree_sites := PackedVector3Array()
var _moorings: Dictionary[Vector3, Vector3] = {}


func clear_mooring(foot: Vector3, inward: Vector3) -> Vector3:
	if _moorings.has(foot):
		return _moorings[foot]
	var best := foot
	var clearance := 0.0
	var side := inward.cross(Vector3.UP)
	for shift: float in [0.0, 0.65, -0.65, 1.2, -1.2]:
		var candidate := foot + side * shift
		var gap := 2.15
		for tree: Vector3 in _tree_sites:
			var diff := tree - candidate
			gap = minf(gap, Vector2(diff.x, diff.z).length())
		if gap > clearance and (shift == 0.0 or absf(_land.volume.top_at(candidate) - foot.y) < 1.4):
			best = candidate
			clearance = gap
			if gap >= 2.15:
				break
	_moorings[foot] = best
	return best


func _ready() -> void:
	name = "Grove"
	_land = get_parent() as LabIsland
	var family: String = _land.id.get_slice("/", 0)
	_home = family == "home"
	_seed = family.hash() & 0x7fffffff
	_patches.seed = _seed
	_patches.frequency = 0.15


func update_chunk(key: Vector3i, faces: PackedVector3Array, colors: PackedColorArray) -> void:
	if _chunks.erase(key):
		_changed = true
	var plants: Array[Plant] = []
	for i: int in range(0, faces.size(), 3):
		if colors[i].a + colors[i + 1].a + colors[i + 2].a < 1.85:
			continue
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		var face: Vector3 = (c - a).cross(b - a)
		if face.y < 0.045:
			continue
		var up: Vector3 = face.normalized()
		if up.y < 0.76:
			continue
		var center: Vector3 = (a + b + c) / 3.0
		var site := Vector2i(roundi(center.x), roundi(center.z))
		var tree: String = _tree_at(site)
		if not tree.is_empty() and up.y > 0.84:
			var ray := Vector3(site.x + 0.11, center.y + 2.0, site.y - 0.09)
			var foot: Variant = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN, a, b, c)
			if foot is Vector3:
				var roll: int = hash(Vector3i(site.x, _seed, site.y))
				_plant(plants, tree, foot, Vector3.UP, roll, 0.74 + (roll & 255) * 0.0014)
			continue
		var bits: int = hash(Vector3i(roundi(center.x * 16.0), _seed, roundi(center.z * 16.0)))
		var patch: float = smoothstep(-0.32, 0.32, _patches.get_noise_2d(center.x, center.z))
		if (bits & 1023) > face.y * lerpf(38.0, 260.0, patch):
			continue
		var at := center.lerp(a.lerp(b, ((bits >> 10) & 31) / 31.0), 0.52)
		var kind: String = _cover(at, (bits >> 15) & 255)
		var scale_by: float = 0.65 + ((bits >> 23) & 255) * 0.0022
		if kind == "mossrock":
			scale_by *= 0.72
		elif kind in SHRUBS:
			scale_by *= 0.87
		_plant(plants, kind, at, up, bits, scale_by)
	if not plants.is_empty():
		_chunks[key] = plants
		_changed = true


func _tree_at(site: Vector2i) -> String:
	if _home:
		return HOME_TREES.get(site, "")
	var patch := Vector2i((Vector2(site) / 5.0).round())
	var bits: int = hash(Vector3i(patch.x, _seed, patch.y))
	if (bits & 3) == 0 or site != patch * 5 + Vector2i((bits >> 3) % 3 - 1, (bits >> 6) % 3 - 1):
		return ""
	return TREES[(bits >> 10) % TREES.size()]


func _cover(at: Vector3, roll: int) -> String:
	if roll < 12:
		return "mossrock"
	if roll < 34:
		return "bramble" if roll < 25 else "azalea"
	if _home and Vector2(at.x + 9.0, at.z - 4.0).length_squared() < 57.0:
		return "sedge"
	if roll < 104:
		return "buttercup" if _patches.get_noise_2d(at.z + 40.0, at.x) > 0.0 else "bluebell"
	return "tussock"


func _plant(plants: Array[Plant], kind: String, at: Vector3, up: Vector3, bits: int, size: float) -> void:
	var tree: bool = kind in TREES
	var broad: bool = tree or kind in SHRUBS
	if _home and Vector2(at.x, at.z - 8.0).length_squared() < (6.25 if broad else 0.75):
		return
	if _land.volume.density(at - up * 0.26) < LabVolume.SOLID or _land.volume.density(at + up * 0.27) >= LabVolume.SOLID:
		return
	if not tree and _home and HOME_TREES.has(Vector2i(roundi(at.x), roundi(at.z))):
		return
	var spread := 0.68 if broad else 0.32
	var drop := 0.52 if broad else 0.29
	if tree and not _home:
		spread = 2.55 if kind == "willow" else (2.05 if kind == "linden" else 1.3)
		drop = 1.4
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if _land.volume.density(at + side * spread * size + Vector3.DOWN * drop) < LabVolume.SOLID:
			return
	var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, ((bits >> 8) & 1023) * TAU / 1024.0)
	var plant := Plant.new()
	plant.kind = kind
	plant.pose = Transform3D(turn.scaled(Vector3.ONE * size), at - up * (0.045 if tree else 0.022) * size)
	var warm: float = ((bits >> 18) & 255) / 255.0
	plant.tint = Color(0.88, 0.96, 1.04).lerp(Color(1.1, 1.03, 0.91), warm)
	plants.append(plant)


func _physics_process(_delta: float) -> void:
	var stamp: int = _land.water._drawn_at if _land.water != null else -1
	var props: int = _land.props.hash()
	var heart: Vector3 = _land.core_at if _land.core_at.is_finite() else _land.middle
	if not _changed and stamp == _water_stamp and props == _props_stamp and heart == _heart:
		return
	_changed = _changed or props != _props_stamp or heart != _heart
	_props_stamp = props
	_heart = heart
	if stamp != _water_stamp:
		_water_stamp = stamp
		_map_shore()
	for plants: Array in _chunks.values():
		for plant: Plant in plants:
			var wet := _submerged(plant)
			if plant.wet != wet:
				plant.wet = wet
				_changed = true
	if _changed:
		_refresh()
		_changed = false


func _map_shore() -> void:
	_shore.clear()
	if _land.water == null:
		return
	var volume := _land.volume
	var layer := volume.size.x * volume.size.z
	for top: int in _land.water._tops:
		var height: float = _land.water._tops[top]
		var index := top % layer
		for dz: int in range(-2, 3):
			var width := 1 if absi(dz) == 2 else 2
			for dx: int in range(-width, width + 1):
				var near := index + dx + dz * volume.size.x
				_shore[near] = maxf(_shore.get(near, -INF), height)


func _submerged(plant: Plant) -> bool:
	if _shore.is_empty():
		return false
	var at := plant.pose.origin
	var cell := _land.volume.to_cell(at)
	var level: float = _shore.get(cell.x + cell.z * _land.volume.size.x, -INF)
	var clearance := 0.18 if plant.kind in TREES else (0.56 if plant.kind in SHRUBS else 3.8)
	return level >= at.y - clearance


func _clear(plant: Plant) -> bool:
	var at: Vector3 = plant.pose.origin
	var tree: bool = plant.kind in TREES
	var room: float = 2.2 if tree else (0.82 if plant.kind in SHRUBS else 0.28)
	if Vector2(at.x - _heart.x, at.z - _heart.z).length() < (_land.glade if tree else 1.8) + room:
		return false
	for record: Dictionary in _land.props.values():
		var diff: Vector3 = at - (record["at"] as Vector3)
		var extent: Vector3 = record.get("size", Vector3.ONE)
		if Vector2(diff.x, diff.z).length() < Vector2(extent.x, extent.z).length() * 0.5 + room:
			return false
	var cell: Vector3i = _land.volume.to_cell(at + Vector3.UP)
	for step: int in (10 if tree else 1):
		if _land.volume.solid(cell + Vector3i.UP * step):
			return false
	return true


func _refresh() -> void:
	_moorings.clear()
	_tree_sites.clear()
	var groups: Dictionary[String, Array] = {}
	for plants: Array in _chunks.values():
		for plant: Plant in plants:
			if plant.wet or not _clear(plant):
				continue
			if not groups.has(plant.kind):
				groups[plant.kind] = []
			groups[plant.kind].append(plant)
			if plant.kind in TREES:
				_tree_sites.append(plant.pose.origin)
	for kind: String in _views:
		_views[kind].visible = groups.has(kind)
	for kind: String in groups:
		if not _views.has(kind):
			_views[kind] = _view(kind)
		var crowd: MultiMesh = _views[kind].multimesh
		var plants: Array = groups[kind]
		if crowd.instance_count < plants.size():
			crowd.instance_count = plants.size()
		crowd.visible_instance_count = plants.size()
		for i: int in plants.size():
			var plant: Plant = plants[i]
			crowd.set_instance_transform(i, plant.pose)
			crowd.set_instance_color(i, plant.tint)
			crowd.reset_instance_physics_interpolation(i)


func _view(kind: String) -> MultiMeshInstance3D:
	if not _meshes.has(kind):
		var source := LabIsland.materials().load_meshes(MODELS + kind + ".glb", false)[0]
		_meshes[kind] = _fit_crown(source, kind) if kind in TREES else source
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = _meshes[kind]
	var view := MultiMeshInstance3D.new()
	view.name = kind
	view.multimesh = crowd
	view.visibility_range_end = 420.0 if kind in TREES else (106.0 if kind in SHRUBS else 70.0)
	if kind not in TREES and kind not in SHRUBS:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view


func _fit_crown(source: ArrayMesh, kind: String) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var layers: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i: int in points.size():
			if floori(layers[i].x) == 3:
				var growth := 0.25 if kind == "sapling" else (0.17 if kind == "alder" else 0.09)
				points[i].y += clampf(points[i].y * growth, 0.0, 0.44)
			elif kind == "cherry":
				points[i].y -= 0.11
				points[i].x *= 1.04
				points[i].z *= 1.04
		arrays[Mesh.ARRAY_VERTEX] = points
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		fitted.surface_set_material(surface, source.surface_get_material(surface))
	return fitted
