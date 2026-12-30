class_name LeafCanopy
extends Node3D

const KINDS: Array[String] = ["leaning", "ancient", "elder", "linden", "alder", "sapling", "birch", "cherry", "golden",
	"poplar", "tallfir", "firlet", "tallsnow", "snowlet", "willow", "marsh", "swept", "gnarl", "cushion"]
const LEVELS: Dictionary = {
	"low": [160, 2, 34.0, 0],
	"mid": [200, 4, 42.0, 520],
	"high": [240, 8, 56.0, 1100],
}
const LOBES: Dictionary = {
	"leaning": [
		[Vector3(0.496, 0.835, -0.005), Vector3(0.385, 0.165, 0.404)],
		[Vector3(0.621, 0.465, 0.122), Vector3(0.216, 0.088, 0.200)],
		[Vector3(-0.291, 0.611, -0.084), Vector3(0.204, 0.092, 0.200)],
		[Vector3(0.173, 0.762, -0.074), Vector3(0.255, 0.126, 0.247)],
		[Vector3(0.738, 0.753, 0.042), Vector3(0.239, 0.124, 0.229)],
		[Vector3(0.462, 0.733, 0.328), Vector3(0.215, 0.107, 0.198)],
		[Vector3(0.463, 0.483, 0.156), Vector3(0.149, 0.071, 0.153)],
	],
	"ancient": [
		[Vector3(0.018, 0.795, 0.006), Vector3(0.398, 0.174, 0.416)],
		[Vector3(0.414, 0.693, 0.042), Vector3(0.325, 0.131, 0.315)],
		[Vector3(-0.372, 0.706, -0.061), Vector3(0.299, 0.141, 0.307)],
		[Vector3(0.054, 0.623, -0.443), Vector3(0.292, 0.123, 0.274)],
		[Vector3(-0.102, 0.621, 0.469), Vector3(0.269, 0.127, 0.285)],
		[Vector3(0.712, 0.546, 0.123), Vector3(0.256, 0.105, 0.221)],
		[Vector3(-0.697, 0.576, -0.055), Vector3(0.256, 0.119, 0.278)],
		[Vector3(0.418, 0.565, -0.335), Vector3(0.203, 0.090, 0.220)],
		[Vector3(-0.455, 0.539, 0.316), Vector3(0.202, 0.092, 0.205)],
	],
	"elder": [
		[Vector3(0.142, 0.844, 0.007), Vector3(0.352, 0.156, 0.350)],
		[Vector3(0.383, 0.694, 0.114), Vector3(0.276, 0.103, 0.286)],
		[Vector3(-0.147, 0.730, -0.129), Vector3(0.250, 0.125, 0.283)],
		[Vector3(-0.102, 0.614, 0.369), Vector3(0.267, 0.118, 0.270)],
		[Vector3(-0.687, 0.482, -0.108), Vector3(0.249, 0.118, 0.280)],
		[Vector3(0.162, 0.653, -0.347), Vector3(0.258, 0.113, 0.260)],
		[Vector3(0.580, 0.564, 0.149), Vector3(0.210, 0.079, 0.214)],
		[Vector3(-0.506, 0.448, 0.055), Vector3(0.172, 0.070, 0.153)],
	],
	"linden": [
		[Vector3(0.031, 0.798, -0.009), Vector3(0.516, 0.202, 0.541)],
		[Vector3(-0.595, 0.666, -0.033), Vector3(0.368, 0.143, 0.359)],
		[Vector3(0.625, 0.605, 0.086), Vector3(0.347, 0.126, 0.333)],
		[Vector3(0.203, 0.654, 0.425), Vector3(0.332, 0.126, 0.318)],
		[Vector3(-0.087, 0.674, -0.477), Vector3(0.337, 0.128, 0.326)],
		[Vector3(-0.333, 0.739, 0.312), Vector3(0.268, 0.102, 0.265)],
		[Vector3(0.436, 0.746, -0.223), Vector3(0.268, 0.118, 0.290)],
	],
	"cherry": [
		[Vector3(-0.158, 0.844, 0.002), Vector3(0.418, 0.150, 0.428)],
		[Vector3(0.534, 0.671, -0.101), Vector3(0.292, 0.114, 0.291)],
		[Vector3(0.193, 0.753, -0.125), Vector3(0.319, 0.120, 0.346)],
		[Vector3(-0.509, 0.721, -0.059), Vector3(0.295, 0.111, 0.304)],
		[Vector3(-0.138, 0.720, 0.376), Vector3(0.286, 0.108, 0.288)],
		[Vector3(0.781, 0.679, -0.122), Vector3(0.169, 0.057, 0.176)],
		[Vector3(-0.077, 0.669, 0.628), Vector3(0.165, 0.063, 0.174)],
		[Vector3(-0.173, 0.788, -0.377), Vector3(0.235, 0.081, 0.221)],
	],
	"golden": [
		[Vector3(0.041, 0.804, 0.012), Vector3(0.683, 0.196, 0.666)],
		[Vector3(-0.421, 0.631, -0.116), Vector3(0.418, 0.117, 0.410)],
		[Vector3(0.446, 0.652, 0.185), Vector3(0.397, 0.101, 0.403)],
	],
	"birch": [
		[Vector3(0.028, 0.898, 0.005), Vector3(0.392, 0.102, 0.400)],
		[Vector3(0.590, 0.700, -0.139), Vector3(0.331, 0.091, 0.337)],
		[Vector3(-0.562, 0.757, 0.111), Vector3(0.370, 0.086, 0.350)],
		[Vector3(0.047, 0.802, 0.443), Vector3(0.247, 0.066, 0.255)],
		[Vector3(-0.047, 0.857, -0.290), Vector3(0.207, 0.064, 0.227)],
		[Vector3(-0.275, 0.788, 0.029), Vector3(0.193, 0.056, 0.198)],
	],
	"alder": [
		[Vector3(0.276, 0.824, -0.089), Vector3(0.443, 0.149, 0.433)],
		[Vector3(-0.471, 0.708, -0.019), Vector3(0.419, 0.141, 0.418)],
		[Vector3(0.371, 0.497, 0.468), Vector3(0.336, 0.114, 0.313)],
		[Vector3(-0.053, 0.725, -0.196), Vector3(0.285, 0.100, 0.305)],
		[Vector3(-0.080, 0.602, 0.196), Vector3(0.269, 0.087, 0.286)],
		[Vector3(0.235, 0.760, -0.467), Vector3(0.241, 0.069, 0.240)],
		[Vector3(-0.002, 0.563, 0.399), Vector3(0.152, 0.049, 0.164)],
	],
	"sapling": [
		[Vector3(0.029, 0.788, 0.017), Vector3(0.749, 0.190, 0.772)],
		[Vector3(0.507, 0.663, 0.194), Vector3(0.440, 0.121, 0.449)],
		[Vector3(-0.473, 0.621, -0.131), Vector3(0.463, 0.117, 0.465)],
	],
	"poplar": [
		[Vector3(0.016, 0.479, -0.022), Vector3(0.656, 0.203, 0.681)],
		[Vector3(0.059, 0.659, -0.094), Vector3(0.620, 0.157, 0.631)],
		[Vector3(-0.061, 0.764, -0.067), Vector3(0.463, 0.145, 0.502)],
		[Vector3(0.040, 0.889, -0.007), Vector3(0.346, 0.111, 0.325)],
		[Vector3(0.392, 0.533, 0.167), Vector3(0.352, 0.101, 0.330)],
		[Vector3(0.094, 0.402, -0.418), Vector3(0.344, 0.102, 0.281)],
	],
	"tallfir": [
		[Vector3(-0.149, 0.269, 0.038), Vector3(0.850, 0.187, 0.832)],
		[Vector3(-0.070, 0.452, 0.024), Vector3(0.839, 0.196, 0.800)],
		[Vector3(0.054, 0.641, -0.005), Vector3(0.600, 0.162, 0.617)],
		[Vector3(-0.007, 0.789, -0.058), Vector3(0.448, 0.150, 0.449)],
		[Vector3(-0.031, 0.895, 0.006), Vector3(0.210, 0.105, 0.221)],
	],
	"firlet": [
		[Vector3(-0.062, 0.371, -0.039), Vector3(0.931, 0.292, 0.791)],
		[Vector3(0.016, 0.712, -0.012), Vector3(0.573, 0.288, 0.616)],
		[Vector3(-0.005, 0.889, -0.016), Vector3(0.209, 0.106, 0.225)],
	],
	"tallsnow": [
		[Vector3(-0.032, 0.275, -0.036), Vector3(0.915, 0.174, 0.921)],
		[Vector3(-0.052, 0.426, 0.099), Vector3(0.794, 0.163, 0.847)],
		[Vector3(-0.086, 0.598, -0.065), Vector3(0.626, 0.187, 0.646)],
		[Vector3(0.056, 0.782, 0.009), Vector3(0.416, 0.156, 0.454)],
		[Vector3(-0.007, 0.893, -0.010), Vector3(0.213, 0.107, 0.213)],
	],
	"snowlet": [
		[Vector3(0.137, 0.395, 0.025), Vector3(0.790, 0.293, 0.693)],
		[Vector3(-0.010, 0.722, 0.048), Vector3(0.498, 0.278, 0.546)],
		[Vector3(0.026, 0.889, -0.011), Vector3(0.185, 0.106, 0.199)],
	],
	"willow": [
		[Vector3(0.015, 0.823, -0.027), Vector3(0.546, 0.177, 0.547)],
		[Vector3(-0.528, 0.728, -0.071), Vector3(0.417, 0.129, 0.418)],
		[Vector3(0.538, 0.721, 0.039), Vector3(0.374, 0.126, 0.439)],
		[Vector3(0.068, 0.716, -0.518), Vector3(0.386, 0.119, 0.381)],
		[Vector3(0.038, 0.728, 0.533), Vector3(0.389, 0.122, 0.327)],
	],
	"marsh": [
		[Vector3(0.044, 0.478, -0.022), Vector3(0.740, 0.200, 0.746)],
		[Vector3(0.092, 0.648, -0.106), Vector3(0.666, 0.164, 0.675)],
		[Vector3(-0.078, 0.772, -0.083), Vector3(0.522, 0.146, 0.553)],
		[Vector3(0.041, 0.890, -0.010), Vector3(0.361, 0.110, 0.361)],
		[Vector3(0.119, 0.405, -0.464), Vector3(0.373, 0.101, 0.314)],
		[Vector3(-0.445, 0.426, -0.206), Vector3(0.314, 0.125, 0.415)],
	],
	"swept": [
		[Vector3(0.190, 0.846, -0.031), Vector3(0.208, 0.138, 0.224)],
		[Vector3(0.425, 0.813, -0.015), Vector3(0.223, 0.159, 0.224)],
		[Vector3(0.693, 0.772, -0.010), Vector3(0.218, 0.136, 0.193)],
		[Vector3(0.484, 0.704, 0.212), Vector3(0.139, 0.092, 0.116)],
		[Vector3(0.507, 0.721, -0.211), Vector3(0.158, 0.095, 0.126)],
		[Vector3(0.844, 0.735, 0.007), Vector3(0.152, 0.091, 0.118)],
	],
	"gnarl": [
		[Vector3(-0.009, 0.845, 0.015), Vector3(0.350, 0.155, 0.349)],
		[Vector3(0.643, 0.687, -0.051), Vector3(0.308, 0.135, 0.320)],
		[Vector3(-0.564, 0.751, 0.029), Vector3(0.272, 0.122, 0.297)],
		[Vector3(0.336, 0.786, -0.133), Vector3(0.220, 0.106, 0.231)],
		[Vector3(-0.157, 0.743, 0.328), Vector3(0.225, 0.101, 0.229)],
	],
	"cushion": [
		[Vector3(0.015, 0.805, -0.017), Vector3(0.506, 0.195, 0.501)],
		[Vector3(0.616, 0.620, -0.061), Vector3(0.367, 0.137, 0.336)],
		[Vector3(-0.403, 0.679, -0.145), Vector3(0.314, 0.117, 0.315)],
		[Vector3(0.161, 0.666, 0.430), Vector3(0.313, 0.117, 0.306)],
	],
}

const CONIFERS: Array[String] = ["tallfir", "firlet", "tallsnow", "snowlet"]
const TREE_CAPACITY: int = 240
const CLUTTER_CAPACITY: int = 1100
const CLUTTER_RANGE: float = 112.0
const STRIDE: int = 20


class Shell:
	var bounds: AABB
	var piece: MeshInstance3D
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedFloat32Array()


var cards_per_tree: int = 200
var max_trees: int = 4
var range_m: float = 42.0
var clutter_cards: int = 520

var _player: Player
var _spots: Array[Dictionary] = []
var _crowd: MultiMesh
var _clutter_crowd: MultiMesh
var _shells: Array[Shell] = []
var _clutter_count: int = 0
var _clutter_eye := Vector3.INF
var _clutter_look := Vector3.ZERO
var _eye := Vector3.INF
var _active: Dictionary[Vector3, PackedFloat32Array] = {}


func setup(grove: Grove, player: Player, world: IslandWorld = null) -> void:
	_player = player
	_spots = grove.hero_tree_spots(KINDS)
	if world != null:
		_setup_clutter(world)


func apply_quality(level: String) -> void:
	var limits: Array = LEVELS.get(level, LEVELS["mid"])
	if cards_per_tree == limits[0]:
		return
	cards_per_tree = limits[0]
	max_trees = limits[1]
	range_m = limits[2]
	clutter_cards = limits[3]
	if _crowd != null:
		_eye = Vector3.INF
		_refresh(_focus())
	if _clutter_crowd != null:
		_clutter_crowd.visible_instance_count = mini(clutter_cards, _clutter_count)


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/leaf_card.gdshader")
	material.set_shader_parameter("am_leaves", preload("res://assets/textures/am/am_leaves.png"))
	ShaderFeed.watch(material)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.material = material
	_crowd = _make_crowd(card, TREE_CAPACITY * 8)
	if not _shells.is_empty():
		_clutter_crowd = _make_crowd(card, CLUTTER_CAPACITY)
	_refresh(_focus())
	_track_clutter(_eye)


func _make_crowd(card: QuadMesh, capacity: int) -> MultiMesh:
	var crowd := SoftMaterials.crowd(card, capacity)
	crowd.visible_instance_count = 0
	var view := SoftMaterials.crowd_view(crowd)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 2.5
	add_child(view)
	return crowd


func _exit_tree() -> void:
	ShaderFeed.send("spray_origins", _origins([]))


func _focus() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	return _player.global_position if _player != null else Vector3.ZERO


func _process(_delta: float) -> void:
	var eye := _focus()
	if eye.distance_squared_to(_eye) > 2.5 * 2.5:
		_refresh(eye)
	_track_clutter(eye)


func _origins(trees: Array[Dictionary]) -> PackedVector4Array:
	var origins := PackedVector4Array()
	origins.resize(6)
	var slot := 0
	for tree: Dictionary in trees:
		if tree["kind"] in CONIFERS:
			continue
		var root: Vector3 = tree["at"]
		origins[slot] = Vector4(root.x, root.y, root.z, 1.0)
		slot += 1
		if slot == origins.size():
			break
	return origins


func _refresh(eye: Vector3) -> void:
	var initial := not _eye.is_finite()
	_eye = eye
	var trees: Array[Dictionary] = []
	var gaps := PackedFloat32Array()
	for spot: Dictionary in _spots:
		var gap := eye.distance_squared_to(spot["at"])
		if gap > range_m * range_m:
			continue
		var slot := gaps.bsearch(gap)
		if slot >= max_trees:
			continue
		gaps.insert(slot, gap)
		trees.insert(slot, spot)
		if trees.size() > max_trees:
			gaps.resize(max_trees)
			trees.resize(max_trees)
	var changed := trees.size() != _active.size()
	for tree: Dictionary in trees:
		if not _active.has(tree["at"]):
			changed = true
	if not changed and not initial:
		return
	var next: Dictionary[Vector3, PackedFloat32Array] = {}
	var data := PackedFloat32Array()
	for tree: Dictionary in trees:
		var root: Vector3 = tree["at"]
		next[root] = _active[root] if _active.has(root) else _cards(tree)
		data.append_array(next[root].slice(0, cards_per_tree * STRIDE))
	_active = next
	if not data.is_empty():
		data.resize(_crowd.instance_count * STRIDE)
		_crowd.buffer = data
	_crowd.visible_instance_count = trees.size() * cards_per_tree
	ShaderFeed.send("spray_origins", _origins(trees))


func _cards(tree: Dictionary) -> PackedFloat32Array:
	var kind: String = tree["kind"]
	var root: Vector3 = tree["at"]
	var dimensions := Vector3(tree["radius"], tree["height"], tree["radius"]) * float(tree["size"])
	var spin := Basis(Vector3.UP, tree["turn"])
	var conifer: bool = kind in CONIFERS
	var tint := 0.35 if kind == "cherry" else (0.70 if kind == "golden" else 0.0)
	if conifer:
		tint = 0.90 if kind in ["tallsnow", "snowlet"] else 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(root)
	var lobes: Array = LOBES[kind]
	var weights := PackedFloat32Array()
	var total := 0.0
	for lobe: Array in lobes:
		var axes: Vector3 = lobe[1] * dimensions
		total += axes.x * axes.z + axes.y * (axes.x + axes.z)
		weights.append(total)
	var buffer := PackedFloat32Array()
	var index := 0
	buffer.resize(TREE_CAPACITY * STRIDE)
	var width := sqrt(total / 200.0) * (1.88 if conifer else 2.78)
	for i: int in lobes.size():
		var pivot: Vector3 = lobes[i][0] * dimensions
		var radii: Vector3 = lobes[i][1] * dimensions
		var count := roundi(TREE_CAPACITY * weights[i] / total) - index
		var phase := rng.randf_range(-PI, PI)
		for j: int in count:
			var y := 1.0 - 2.0 * (j + rng.randf_range(0.14, 0.86)) / count
			var a := phase + j * 2.39996 + rng.randf_range(-0.17, 0.17)
			var r := sqrt(1.0 - y * y)
			var direction := Vector3(r * cos(a), y, r * sin(a))
			var point := pivot + direction * radii * (rng.randf_range(0.82, 0.99) + 0.055 * sin(a * 3.0 + y * 2.0))
			if conifer:
				var taper := pow(0.5 - 0.5 * y, 0.58) * rng.randf_range(0.88, 1.02)
				point = pivot + Vector3(taper * cos(a), y, taper * sin(a)) * radii
				direction = Vector3(cos(a), 0.46, sin(a))
			var normal := (spin * (direction / radii)).normalized()
			var center := root + spin * point
			var height := smoothstep(0.32, 1.0, point.y / dimensions.y)
			var openness := clampf(0.32 + 0.45 * height + 0.23 * normal.y, 0.06, 1.0)
			var angle := rng.randf_range(-0.95, 0.95) - normal.x * 0.66
			var size := width * rng.randf_range(0.82, 1.21)
			var slot := (index * 97) % TREE_CAPACITY
			_put_card(buffer, slot, center, normal, size, angle, height, openness, rng.randf(), tint)
			index += 1
	return buffer


func _put_card(data: PackedFloat32Array, slot: int, center: Vector3, normal: Vector3, size: float, angle: float, height: float, openness: float, seed_value: float, tint: float) -> void:
	var offset := slot * STRIDE
	var c := cos(angle) * size
	var s := sin(angle) * size
	data[offset] = c
	data[offset + 2] = s
	data[offset + 3] = center.x
	data[offset + 5] = size
	data[offset + 7] = center.y
	data[offset + 8] = -s
	data[offset + 10] = c
	data[offset + 11] = center.z
	data[offset + 12] = (minf(floorf(seed_value * 4.0), 3.0) + 0.5) * 0.25
	data[offset + 13] = height
	data[offset + 14] = seed_value
	data[offset + 15] = tint
	data[offset + 16] = normal.x * 0.5 + 0.5
	data[offset + 17] = normal.y * 0.5 + 0.5
	data[offset + 18] = normal.z * 0.5 + 0.5
	data[offset + 19] = openness


func _setup_clutter(world: IslandWorld) -> void:
	var near_root := world.get_node_or_null("clutter_near")
	if near_root == null:
		return
	var source: ShaderMaterial
	for piece: MeshInstance3D in near_root.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null or not piece.is_visible_in_tree():
			continue
		if source == null:
			source = piece.get_active_material(0) as ShaderMaterial
		var shell := Shell.new()
		shell.bounds = piece.global_transform * piece.mesh.get_aabb()
		if shell.bounds.end.y > 4.2:
			shell.piece = piece
			_shells.append(shell)
	var far_root := world.get_node_or_null("clutter_far")
	if far_root == null or source == null or source.shader != preload("res://shaders/soft_morph.gdshader"):
		return
	var distant := source.duplicate() as ShaderMaterial
	distant.next_pass = null
	distant.set_shader_parameter("plain_clutter", true)
	ShaderFeed.watch(distant)
	for piece: MeshInstance3D in far_root.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null:
			continue
		for surface: int in piece.mesh.get_surface_count():
			var original := piece.mesh.surface_get_material(surface)
			if original != null and original.resource_name == "zone_plain":
				piece.set_surface_override_material(surface, distant)


func _sample_shell(shell: Shell) -> void:
	var piece := shell.piece
	var pose := piece.global_transform
	var basis_normal := pose.basis.inverse().transposed()
	var occupied: Dictionary[Vector3i, bool] = {}
	for surface: int in piece.mesh.get_surface_count():
		var arrays := piece.mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_COLOR] == null or arrays[Mesh.ARRAY_NORMAL] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in vertices.size():
			var color := colors[i]
			if color.a >= 0.82:
				continue
			var pink := color.r > color.g + 0.10 and color.b > color.g + 0.012
			if not pink and color.g < maxf(color.r, color.b) + 0.05:
				continue
			var point := pose * vertices[i]
			if point.y <= 4.2:
				continue
			var normal := (basis_normal * normals[i]).normalized()
			if normal.y < -0.14 or normal.length_squared() < 0.9:
				continue
			var cell := Vector3i((point / 0.52).floor())
			if occupied.has(cell):
				continue
			occupied[cell] = true
			var pine := color.r < 0.12 or (absf(color.r - 0.227) < 0.012 and absf(color.b - 0.114) < 0.012)
			shell.points.append(point)
			shell.normals.append(normal)
			shell.tints.append(0.35 if pink else (1.0 if pine else 0.0))
	shell.piece = null


func _track_clutter(eye: Vector3) -> void:
	if _clutter_crowd == null or clutter_cards == 0:
		return
	var camera := get_viewport().get_camera_3d()
	var look := -camera.global_basis.z if camera != null else Vector3.ZERO
	if eye.distance_squared_to(_clutter_eye) < 25.0 and look.distance_squared_to(_clutter_look) < 0.032:
		return
	_clutter_eye = eye
	_clutter_look = look
	var ranked := PackedInt64Array()
	for group: int in _shells.size():
		var shell := _shells[group]
		var box := shell.bounds
		if eye.distance_squared_to(eye.clamp(box.position, box.end)) > CLUTTER_RANGE * CLUTTER_RANGE:
			continue
		if (box.get_center() - eye).dot(look) < -box.size.length() * 0.5:
			continue
		if shell.piece != null:
			_sample_shell(shell)
		for i: int in shell.points.size():
			var offset := shell.points[i] - eye
			var gap := offset.length()
			if gap > CLUTTER_RANGE or gap < 0.01:
				continue
			var ray := offset / gap
			var facing := ray.dot(look)
			if camera != null and facing < 0.45:
				continue
			var side := ray.dot(shell.normals[i])
			if side > 0.35:
				continue
			var score := gap * (1.24 - 0.36 * facing) + absf(side) * 33.0 + float(hash(shell.points[i]) % 3200) * 0.01
			ranked.append((int(score * 100.0) << 32) | (group << 16) | i)
	ranked.sort()
	_clutter_count = mini(ranked.size(), CLUTTER_CAPACITY)
	var data := PackedFloat32Array()
	data.resize(CLUTTER_CAPACITY * STRIDE)
	for slot: int in _clutter_count:
		var key := ranked[slot]
		var shell := _shells[(key >> 16) & 65535]
		var i := key & 65535
		var point := shell.points[i]
		var normal := shell.normals[i]
		var tint := shell.tints[i]
		var seed_value := float(hash(point) & 65535) / 65536.0
		var size := (1.16 if tint > 0.8 else 1.49) * (0.78 + 0.43 * seed_value)
		var openness := clampf(0.48 + normal.y * 0.45, 0.12, 1.0)
		_put_card(data, slot, point + normal * 0.045, normal, size, seed_value * 2.1 - 1.05, openness, openness, seed_value, tint)
	_clutter_crowd.buffer = data
	_clutter_crowd.visible_instance_count = mini(_clutter_count, clutter_cards)
