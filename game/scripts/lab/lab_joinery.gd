extends RefCounted

const TIMBER := Color("835b44")
const HEMP := Color("c49055")
const JADE := Color("568782")
const BRASS := Color("e7b564")

var _tool := SurfaceTool.new()
var _count: int = 0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _point(at: Vector3, normal: Vector3, uv: Vector2) -> void:
	_tool.set_normal(normal)
	_tool.set_uv(uv)
	_tool.add_vertex(at)
	_count += 1


func _quad(first: int, stride: int) -> void:
	for index: int in [first, first + stride, first + stride + 1, first, first + stride + 1, first + 1]:
		_tool.add_index(index)


func _beam(a: Vector3, b: Vector3, radius: float, tint: Color, taper: float = 1.0, thickness: float = 0.0, layer: int = 0) -> void:
	var axis: Vector3 = a.direction_to(b)
	var u: Vector3 = axis.cross(Vector3.UP).normalized() if absf(axis.y) < 0.999 else Vector3.RIGHT
	var v: Vector3 = axis.cross(u)
	var ring := PackedVector3Array()
	if thickness > 0.0:
		var w: float = radius
		var h: float = thickness
		var r: float = minf(minf(w, h) * 0.32, 0.035)
		for p: Vector2 in [Vector2(w - r, -h), Vector2(w, r - h), Vector2(w, h - r), Vector2(w - r, h), Vector2(r - w, h), Vector2(-w, h - r), Vector2(-w, r - h), Vector2(r - w, -h)]:
			ring.append(p.x * u + p.y * v)
	else:
		for i: int in 8:
			var angle: float = (i + 0.5) * TAU / 8.0
			ring.append((cos(angle) * u + sin(angle) * v) * radius)
	_tool.set_color(tint.srgb_to_linear())
	_tool.set_uv2(Vector2(layer + 0.5, 1.0))
	var length_uv: float = a.distance_to(b) * 0.55
	for i: int in ring.size():
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % ring.size()]
		var normal: Vector3 = (q - p).cross(b - a + p * (taper - 1.0)).normalized()
		var low: float = (i + a.z + a.y) * 0.73
		var high: float = low + p.distance_to(q) * 0.79
		_point(a + p, normal, Vector2(0, low))
		_point(a + q, normal, Vector2(0, high))
		_point(b + p * taper, normal, Vector2(length_uv, low))
		_point(b + q * taper, normal, Vector2(length_uv, high))
		_quad(_count - 4, 2)
	for end: int in 2:
		var center: Vector3 = a if end == 0 else b
		var scale: float = 1.0 if end == 0 else taper
		var normal: Vector3 = -axis if end == 0 else axis
		var start: int = _count
		for offset: Vector3 in ring:
			_point(center + offset * scale, normal, Vector2(offset.dot(u), offset.dot(v)))
		for j: int in range(1, ring.size() - 1):
			_tool.add_index(start)
			_tool.add_index(start + j + end)
			_tool.add_index(start + j + 1 - end)


func _rim(at: Vector3, axis: Vector3, radial: Vector3, radius: float, width: float, depth: float, tint: Color, segments: int) -> void:
	_tool.set_color(tint.srgb_to_linear())
	_tool.set_uv2(Vector2(0.5, 1.0))
	for i: int in segments + 1:
		var turn: float = TAU * i / segments
		var out := radial.rotated(axis, turn)
		for j: int in 9:
			var angle: float = TAU * (j + 0.5) / 8.0
			var edge := out * cos(angle)
			var lip := axis * -sin(angle)
			var normal := (edge / width + lip / depth).normalized()
			_point(at + out * radius + edge * width + lip * depth, normal, Vector2(turn * radius * 0.56, j * width))
			if i > 0 and j > 0:
				_quad(_count - 11, 9)


func bollard() -> ArrayMesh:
	_beam(Vector3.DOWN * 1.96, Vector3.UP * 0.40, 0.245, TIMBER, 0.86)
	_beam(Vector3.DOWN * 1.45, Vector3.DOWN * 0.82, 0.37, Color("796454"), 0.78, 0.0, 1)
	_beam(Vector3.DOWN * 0.87, Vector3.DOWN * 0.73, 0.305, JADE)
	_beam(Vector3.UP * 0.21, Vector3.UP * 0.38, 0.24, JADE)
	_beam(Vector3.UP * 0.36, Vector3.UP * 0.44, 0.26, BRASS, 0.91)
	for y: float in [-0.19, -0.055, 0.08]:
		_beam(Vector3.UP * y, Vector3.UP * (y + 0.11), 0.292, HEMP, 0.96, 0.0, 2)
	return _tool.commit()


func bridge(length: float) -> ArrayMesh:
	var planks: int = clampi(roundi(length / 0.45), 3, 320)
	var step: float = length / planks
	var half: float = length * 0.5
	var palette: Array[Color] = [Color("c79160"), Color("dca877"), Color("b88055"), Color("c79066"), Color("d39e73")]
	for i: int in planks:
		var z: float = (i + 0.5) * step - half
		var dx: float = sin(i * 23.5) * 0.033
		var edge: float = 1.2 + 0.028 * cos(i * 11.7)
		var tint: Color = palette[(i * 3 + (i >> 2)) % palette.size()]
		_beam(Vector3(dx - edge, 0.065, z), Vector3(dx + edge, 0.065, z), step * 0.498, tint, 1.0, 0.085)
	var run: float = maxf(length - 1.24, 0.3)
	var spans: int = clampi(roundi(run / 2.35), 1, 60)
	for i: int in spans + 1:
		var z := run * (float(i) / spans - 0.5)
		_beam(Vector3(-1.31, -0.215, z), Vector3(1.31, -0.215, z), 0.145, TIMBER, 1.0, 0.115)
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(side * 0.99, -0.16, -half), Vector3(side * 0.99, -0.16, half), 0.157, TIMBER, 1.0, 0.16)
		for end: float in [-1.0, 1.0]:
			var root := Vector3(side * 1.0, -0.18, end * run * 0.5)
			var seat := root + Vector3(side * 0.025, -0.55, end * 0.42)
			_beam(seat, seat + Vector3.UP * 0.31, 0.31, Color("aa937b"), 0.9, 0.0, 1)
			_beam(seat + Vector3.UP * 0.30, seat + Vector3.UP * 0.43, 0.33, Color("b5ac90"), 0.95, 0.0, 1)
			_beam(seat + Vector3.UP * 0.42, seat + Vector3.UP * 0.54, 0.31, Color("9aab78"), 0.89, 0.0, 1)
			_beam(root + Vector3.DOWN * 0.49, root, 0.17, TIMBER, 1.0, 0.17)
			_beam(root + Vector3.DOWN * 0.43, root + Vector3(0, -0.04, -end * minf(0.57, run * 0.32)), 0.105, Color("a87550"), 1.0, 0.105)
			_beam(root + Vector3.DOWN * 0.42, root + Vector3(0, -0.42, end * 0.45), 0.14, TIMBER, 1.0, 0.14)
		var start := Vector3(side * 1.115, 0.0, -run * 0.5)
		for i: int in spans + 1:
			var foot: Vector3 = start + Vector3.BACK * (run * i / spans)
			_beam(foot + Vector3.DOWN * 0.24, foot + Vector3.UP * 1.16, 0.125, TIMBER, 0.9)
			_beam(foot + Vector3.UP * 0.15, foot + Vector3.UP * 0.26, 0.145, HEMP, 0.93, 0.0, 2)
			_beam(foot + Vector3.UP * 0.865, foot + Vector3.UP * 1.066, 0.124, JADE)
			_beam(foot + Vector3.UP * 1.065, foot + Vector3.UP * 1.13, 0.131, BRASS, 0.93)
			if i == spans:
				continue
			var prev: Vector3 = foot + Vector3.UP * 0.97
			for k: int in range(1, 5):
				var t: float = k * 0.25
				var next: Vector3 = foot + Vector3.BACK * (run * t / spans) + Vector3.UP * (0.97 - 0.56 * t * (1.0 - t))
				_beam(prev, next, 0.051, HEMP, 1.0, 0.0, 2)
				prev = next
	return _tool.commit()


func hawser() -> ArrayMesh:
	var sides: int = 12
	var rows: int = 8
	_tool.set_uv2(Vector2(2.5, 1.0))
	for i: int in rows + 1:
		var t: float = float(i) / rows
		for j: int in sides + 1:
			var turn: float = float(j) / sides
			var angle: float = TAU * turn
			var strand: float = 0.5 + 0.5 * cos(TAU * (turn * 3.0 - t))
			var normal := Vector3(cos(angle), sin(angle), 0.0)
			_tool.set_color(Color("92623c").lerp(Color("e8be81"), strand).srgb_to_linear())
			_point(normal * (0.117 + strand * 0.019) + Vector3.BACK * t, normal, Vector2(turn - t / 3.0, t))
			if i > 0 and j > 0:
				_quad(_count - sides - 3, sides + 1)
	return _tool.commit()


func cradle() -> ArrayMesh:
	_beam(Vector3.DOWN * 0.4, Vector3.UP * 0.15, 0.75, Color("9e9085"), 0.92, 0.0, 1)
	_beam(Vector3.UP * 0.15, Vector3.UP * 0.23, 0.69, BRASS, 0.86)
	_beam(Vector3.UP * 0.23, Vector3.UP * 0.36, 0.59, JADE, 0.81, 0.0, 1)
	for i: int in 8:
		var radial: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var tip: Vector3 = radial * (0.84 if i % 2 == 0 else 1.02) + Vector3.UP * (0.94 if i % 2 == 0 else 0.61)
		var base: Vector3 = radial * 0.42 + Vector3.UP * 0.24
		var joint: Vector3 = radial * 0.65 + Vector3.UP * 0.45
		_beam(base, joint, 0.17, Color("84b3a1"), 0.92, 0.095, 1)
		_beam(joint, tip, 0.16, Color("b6d4b4"), 0.08, 0.09, 1)
		_beam(tip - Vector3.UP * 0.085, tip + Vector3.UP * 0.055, 0.061, BRASS, 0.1)
	return _tool.commit()


func bud() -> ArrayMesh:
	_beam(Vector3.DOWN * 0.29, Vector3.UP * 0.13, 0.43, Color("999c75"), 0.64, 0.0, 1)
	for i: int in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0)
		var root := out * 0.12 + Vector3.UP * 0.055
		var elbow := out * 0.39 + Vector3.UP * 0.51
		var tip := out.rotated(Vector3.UP, 0.24) * 0.11 + Vector3.UP * (1.26 if i % 2 == 0 else 1.04)
		_beam(root, elbow, 0.111, Color("568879"), 1.92, 0.06, 1)
		_beam(elbow, tip, 0.218, Color("a1c88c") if i % 2 == 0 else Color("7bb4a2"), 0.03, 0.102, 1)
		var vein := elbow + out * 0.102
		_beam(vein, tip, 0.023, Color("f2d98d"), 0.06)
		_beam(vein, root + out * 0.05, 0.023, Color("c0d084"), 0.18)
	return _tool.commit()


