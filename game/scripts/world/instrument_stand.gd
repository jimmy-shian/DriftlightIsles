class_name InstrumentStand
extends Node3D

const WOOD := Color("ba7750")
const WALNUT := Color("98603e")
const HONEY := Color("e1a668")
const EDGE := Color("b27b38")
const GOLD := Color("f3c16b")
const IVORY := Color("fff1cf")
const PEARL := Color("fffbeb")
const TEAL := Color("386e70")
const FACE := 0.109
const STRINGS := 7

static var _lyre: ArrayMesh
static var _body: ArrayMesh
static var _wires: ArrayMesh
var _tool: SurfaceTool


static func instrument_finish(width_per_meter: float) -> ShaderMaterial:
	var finish := SoftMaterials.new(false).surface_ink.duplicate() as ShaderMaterial
	var line := ShaderMaterial.new()
	line.shader = preload("res://shaders/ink_line_skinned.gdshader")
	line.set_shader_parameter("width_per_meter", width_per_meter)
	line.set_shader_parameter("ink_mix", 0.78)
	finish.next_pass = line
	ShaderFeed.watch(finish)
	ShaderFeed.watch(line)
	return finish


static func lyre_body() -> ArrayMesh:
	if _body == null:
		var maker := InstrumentStand.new()
		_body = maker._bake([maker._soundbox, maker._frame, maker._pegs])
		maker.free()
	return _body


static func lyre_wires() -> ArrayMesh:
	if _wires == null:
		var maker := InstrumentStand.new()
		_wires = maker._bake([maker._free_strings])
		maker.free()
	return _wires


func _bake(parts: Array[Callable]) -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Callable in parts:
		part.call()
	_tool.index()
	var mesh: ArrayMesh = _tool.commit()
	_tool = null
	return mesh


func _ready() -> void:
	if _lyre == null:
		_lyre = _bake([_soundbox, _frame, _pegs, _strings])
	var view := MeshInstance3D.new()
	view.name = "SkyLyre"
	view.mesh = _lyre
	view.material_override = instrument_finish(0.0010)
	view.rotation.y = -0.22
	view.scale = Vector3.ONE * 0.66
	view.position = _seat_offset()
	add_child(view)


func _seat_offset() -> Vector3:
	var space := get_world_3d().direct_space_state
	var pieces: Array[RID] = []
	for body: Node in get_tree().get_nodes_in_group(&"build_piece"):
		pieces.append((body as CollisionObject3D).get_rid())
	for shift: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1)]:
		var center := global_position + shift * 0.31
		var low := INF
		var high := -INF
		for edge: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var at := center + edge * 0.19
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.32, at + Vector3.DOWN * 0.32, 1, pieces))
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.96:
				low = -INF
				break
			var y := (hit["position"] as Vector3).y
			low = minf(low, y)
			high = maxf(high, y)
		if is_finite(low) and high - low < 0.035:
			return to_local(Vector3(center.x, (low + high) * 0.5 - 0.004, center.z))
	return Vector3.ZERO


func _soundbox() -> void:
	var outline := PackedVector2Array()
	for i in 25:
		var t := PI * i / 24.0
		outline.append(Vector2(-0.461 * cos(t), 0.544 - 0.524 * sin(t)))
	for i in 23:
		var x := (11 - i) / 12.0
		outline.append(Vector2(0.461 * x, 0.436 + 0.108 * x * x))
	var center := Vector2(0, 0.286)
	var rings: Array[PackedVector3Array] = []
	for size: Vector2 in [Vector2(0.72, -0.159), Vector2(0.95, -0.122), Vector2(1, -0.065),
			Vector2(1, 0.074), Vector2(0.98, 0.099), Vector2(0.955, FACE), Vector2(0.929, FACE)]:
		var ring := PackedVector3Array()
		for point: Vector2 in outline:
			var xy := center + (point - center) * size.x
			ring.append(Vector3(xy.x, xy.y, size.y))
		rings.append(ring)
	var trims := [WOOD, WALNUT, WOOD, EDGE, GOLD, HONEY]
	for i in outline.size():
		var j := (i + 1) % outline.size()
		for band in trims.size():
			var a := rings[band]
			var b := rings[band + 1]
			_quad(a[i], b[i], b[j], a[j], trims[band])
		_tri(Vector3(0, center.y, -0.159), rings[0][i], rings[0][j], WOOD)
		_tri(Vector3(0, center.y, FACE), rings[-1][j], rings[-1][i], WOOD)
	_disc(Vector3(0, 0.282, FACE + 0.001), 0.118, EDGE)
	_disc(Vector3(0, 0.282, FACE + 0.003), 0.106, GOLD)
	_disc(Vector3(0, 0.282, FACE + 0.005), 0.089, Color("472e29"))
	_rod(Vector3(-0.193, 0.143, 0.125), Vector3(0.193, 0.143, 0.125), 0.026, WALNUT)
	_rod(Vector3(-0.18, 0.153, 0.146), Vector3(0.18, 0.153, 0.146), 0.008, HONEY)
	_tube(PackedVector3Array([Vector3.ZERO, Vector3.UP * 0.021]), [0.18, 0.19], 0.129, EDGE, 20)
	_tube(PackedVector3Array([Vector3.UP * 0.021, Vector3.UP * 0.052]), [0.19, 0.159], 0.129, TEAL, 20)
	_tube(PackedVector3Array([Vector3.UP * 0.052, Vector3.UP * 0.064]), [0.162, 0.159], 0.129, GOLD, 20)
	_rod(Vector3(0, 0.294, -0.162), Vector3(0, 0.294, -0.12), 0.122, GOLD, 24)
	_disc(Vector3(0, 0.294, -0.165), 0.107, TEAL, -1)
	_star(Vector3(0, 0.294, -0.169), 0.093, IVORY, -1)
	_star(Vector3(0, 0.085, 0.115), 0.034, GOLD)
	for sign_x: float in [-1.0, 1.0]:
		_star(Vector3(0.255 * sign_x, 0.276, FACE + 0.003), 0.036, GOLD)
		_ribbon([Vector2(0.206, 0.135), Vector2(0.275, 0.191), Vector2(0.336, 0.282), Vector2(0.371, 0.367)],
			[0.002, 0.005, 0.006, 0.002], sign_x, FACE, 0.004, GOLD)


func _frame() -> void:
	for side: float in [-1.0, 1.0]:
		var arm := [Vector2(0.285, 0.453), Vector2(0.367, 0.62), Vector2(0.344, 0.763),
			Vector2(0.281, 0.936), Vector2(0.269, 1.07), Vector2(0.292, 1.227),
			Vector2(0.354, 1.346), Vector2(0.446, 1.454)]
		_ribbon(arm, [0.081, 0.086, 0.064, 0.05, 0.05, 0.059, 0.047, 0.006], side, 0.036, 0.077, IVORY)
		var accent := PackedVector3Array()
		for i in arm.size():
			var point: Vector2 = arm[i]
			var z := 0.044 if i == arm.size() - 1 else 0.110
			accent.append(Vector3(point.x * side, point.y, z))
		_tube(accent, [0.022, 0.018, 0.012, 0.010, 0.009, 0.012, 0.008, 0.002], 0.008, GOLD, 6)
		_ribbon([Vector2(0.314, 1.122), Vector2(0.38, 1.236), Vector2(0.426, 1.345)],
			[0.028, 0.034, 0.003], side, 0.026, 0.036, IVORY)
		for i in 3:
			var y := 0.451 - i * 0.023
			var arc := [Vector2(0.228, y), Vector2(0.292, y + 0.025),
				Vector2(0.365 + i * 0.010, y + 0.083 - i * 0.023),
				Vector2(0.412 + i * 0.017, y + 0.158 - i * 0.039),
				Vector2(0.444 + i * 0.026, y + 0.252 - i * 0.064),
				Vector2(0.45 + i * 0.034, y + 0.367 - i * 0.087)]
			_ribbon(arc, [0.04, 0.077, 0.074, 0.06, 0.042, 0.004], side, 0.0, 0.146 + i * 0.015, PEARL, true)
		var pin := Vector3(side * 0.27, 0.427, 0.192)
		var rear := pin - Vector3.BACK * 0.39
		_rod(rear, pin, 0.066, GOLD, 16)
		_disc(rear + Vector3.FORWARD * 0.002, 0.049, TEAL, -1)
		_star(rear + Vector3.FORWARD * 0.004, 0.037, IVORY, -1)
		_disc(pin + Vector3.BACK * 0.002, 0.053, TEAL)
		_star(pin + Vector3.BACK * 0.004, 0.041, PEARL)
	var bridge: Array = []
	var radii: Array = []
	for i in 17:
		var x := (i - 8) * 0.051
		bridge.append(Vector2(x, _bar_height(x)))
		radii.append(0.035 if i == 0 or i == 16 else 0.045)
	_ribbon(bridge, radii, 1.0, 0.039, 0.055, WALNUT)


func _bar_height(x: float) -> float:
	return 1.204 - 0.44 * x * x


func _pegs() -> void:
	for i in STRINGS:
		var x := (i - 3) * 0.049
		var y := _bar_height(x)
		_rod(Vector3(x, y + 0.018, 0.04), Vector3(x, y + 0.077, 0.04), 0.012, EDGE)
		_rod(Vector3(x, y + 0.067, 0.04), Vector3(x, y + 0.086, 0.04), 0.02, GOLD)
		_rod(Vector3(x, y, 0.072), Vector3(x, y, 0.115), 0.018, GOLD)


func _strings() -> void:
	for i in STRINGS:
		var x := (i - 3) * 0.049
		_rod(Vector3(x, 0.153, 0.146), Vector3(x, _bar_height(x), 0.108), 0.0065, Color("ffe19b"), 5)


func _free_strings() -> void:
	for i in STRINGS:
		var x := (i - 3) * 0.049
		var low := Vector3(x, 0.153, 0.146)
		var high := Vector3(x, _bar_height(x), 0.108)
		for j in 12:
			for k in 4:
				var turn := TAU * k / 4.0
				var next := TAU * (k + 1) / 4.0
				for corner: Vector2 in [Vector2(j, turn), Vector2(j + 1, turn), Vector2(j + 1, next), Vector2(j, turn), Vector2(j + 1, next), Vector2(j, next)]:
					var t := corner.x / 12.0
					_tool.set_uv(Vector2(i, t))
					_tool.set_normal(Vector3(cos(corner.y), 0.0, sin(corner.y)))
					_tool.set_color(Color("ffe19b").srgb_to_linear())
					_tool.add_vertex(low.lerp(high, t) + Vector3(cos(corner.y), 0.0, sin(corner.y)) * 0.0075)


func _disc(center: Vector3, radius: float, color: Color, side: int = 1) -> void:
	for i in 24:
		var a := -side * TAU * i / 24.0
		var b := -side * TAU * (i + 1) / 24.0
		_tri(center, center + Vector3(cos(a), sin(a), 0) * radius, center + Vector3(cos(b), sin(b), 0) * radius, color)


func _star(center: Vector3, radius: float, color: Color, side: int = 1) -> void:
	for i in 8:
		var a := -side * TAU * i / 8.0
		var b := -side * TAU * (i + 1) / 8.0
		var p := center + Vector3(cos(a), sin(a), 0) * radius * (1.0 if i % 2 == 0 else 0.32)
		var q := center + Vector3(cos(b), sin(b), 0) * radius * (0.32 if i % 2 == 0 else 1.0)
		_tri(center, p, q, color)


func _rod(a: Vector3, b: Vector3, radius: float, color: Color, sides: int = 8) -> void:
	_tube(PackedVector3Array([a, b]), [radius, radius], radius, color, sides)


func _ribbon(xy: Array, radii: Array, side: float, z: float, depth: float, color: Color, feather: bool = false) -> void:
	var path := PackedVector3Array()
	for p: Vector2 in xy:
		path.append(Vector3(p.x * side, p.y, z))
	_tube(path, radii, depth, color, 12 if feather else 8, feather)


func _tube(path: PackedVector3Array, radii: Array, depth: float, color: Color, sides: int, feather: bool = false) -> void:
	var prev := PackedVector3Array()
	var previous_normals := PackedVector3Array()
	for i in path.size():
		var dir := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := Vector3.BACK.cross(dir).normalized() if absf(dir.z) < 0.99 else Vector3.RIGHT
		var out := dir.cross(across)
		var ring := PackedVector3Array()
		var normals := PackedVector3Array()
		var thickness := minf(depth, radii[i] * (2.8 if feather else 1.6))
		for k in sides:
			var a := TAU * k / sides
			ring.append(path[i] + across * cos(a) * radii[i] + out * sin(a) * thickness)
			if feather:
				normals.append((across * cos(a) * thickness + out * sin(a) * float(radii[i])).normalized())
		for k in sides:
			var j := (k + 1) % sides
			if i > 0:
				var gilded := feather and k in [0, 5, 6, 11]
				if feather:
					_tool.set_color((color.lerp(HONEY, 0.72) if gilded else color).srgb_to_linear())
					for index: int in [k, k + sides, j + sides, k, j + sides, j]:
						_tool.set_normal(normals[index - sides] if index >= sides else previous_normals[index])
						_tool.add_vertex(ring[index - sides] if index >= sides else prev[index])
				else:
					_quad(prev[k], ring[k], ring[j], prev[j], color)
			if i == 0:
				_tri(path[i], ring[k], ring[j], color)
			elif i == path.size() - 1:
				_tri(path[i], ring[j], ring[k], color)
		previous_normals = normals
		prev = ring


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_tool.set_normal((c - a).cross(b - a).normalized())
	_tool.set_color(color.srgb_to_linear())
	_tool.add_vertex(a)
	_tool.add_vertex(b)
	_tool.add_vertex(c)
