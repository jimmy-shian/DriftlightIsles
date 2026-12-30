class_name DigPlate
extends RefCounted

enum Role { GROUND, GREEN, THING, WATER, BODY }

const CHUNK: float = 12.0
const STEP: float = 0.32
const FACING: float = 0.3
const BIG: float = 1.7
const BUSH: float = 4.2
const HEADROOM: float = 1.0


class Piece:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var soils := PackedVector2Array()


var node: Node3D
var role: Role
var surface: int = 0
var box: AABB
var ready: bool = false
var shapes: Dictionary[Vector2i, CollisionShape3D] = {}
var patches: Dictionary[Vector2i, MeshInstance3D] = {}

var _origin: Vector3
var _points: PackedVector3Array
var _normals: PackedVector3Array
var _colors: PackedColorArray
var _uvs: PackedVector2Array
var _index: PackedInt32Array
var _arrays: Array = []
var _format: int = 0
var _chunks: Dictionary[Vector2i, PackedInt32Array] = {}
var _spread: float = 0.0
var _cut: Dictionary[int, Piece] = {}
var _clump: PackedInt32Array = PackedInt32Array()
var _members: Dictionary[int, PackedInt32Array] = {}
var _bounds: Dictionary[int, AABB] = {}
var _gone: Dictionary[int, bool] = {}
var _under: Dictionary[int, bool] = {}
var _leafy: Dictionary[int, bool] = {}
var _lawn: bool = false

var next_index: PackedInt32Array
var next_faces: Dictionary[Vector2i, PackedVector3Array] = {}
var next_patches: Dictionary[Vector2i, Piece] = {}
var index_changed: bool = false


func _init(source: Node3D, kind: Role, at_surface: int = 0, known: AABB = AABB()) -> void:
	node = source
	role = kind
	surface = at_surface
	if role == Role.BODY:
		box = known
	else:
		var view := node as MeshInstance3D
		_lawn = str(node.name).contains("turf")
		box = view.global_transform * view.mesh.get_aabb()


func fetch() -> void:
	_origin = node.global_position
	if role == Role.BODY:
		for child: Node in node.get_children():
			var shape := child as CollisionShape3D
			if shape != null and shape.shape is ConcavePolygonShape3D:
				_points.append_array(node.global_transform.affine_inverse() * shape.global_transform * (shape.shape as ConcavePolygonShape3D).get_faces())
		return
	var view := node as MeshInstance3D
	_arrays = view.mesh.surface_get_arrays(surface)
	_format = view.mesh.surface_get_format(surface)
	_points = _arrays[Mesh.ARRAY_VERTEX]
	_index = _arrays[Mesh.ARRAY_INDEX]
	if role == Role.GROUND:
		_normals = _arrays[Mesh.ARRAY_NORMAL]
		_colors = _arrays[Mesh.ARRAY_COLOR]
		_uvs = _arrays[Mesh.ARRAY_TEX_UV]


func sort_out() -> void:
	if _index.is_empty():
		_index.resize(_points.size())
		for i: int in _points.size():
			_index[i] = i
	for i: int in range(0, _index.size(), 3):
		var a: Vector3 = _points[_index[i]]
		var b: Vector3 = _points[_index[i + 1]]
		var c: Vector3 = _points[_index[i + 2]]
		var mid: Vector3 = (a + b + c) / 3.0 + _origin
		var key := Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK))
		if not _chunks.has(key):
			_chunks[key] = PackedInt32Array()
		_chunks[key].append(i)
		_spread = maxf(_spread, maxf(maxf(a.distance_squared_to(b), b.distance_squared_to(c)), c.distance_squared_to(a)))
	_spread = sqrt(_spread) * 0.67
	if role == Role.GREEN:
		_group()


func _group() -> void:
	var parent := PackedInt32Array()
	parent.resize(_points.size())
	for i: int in parent.size():
		parent[i] = i
	var same: Dictionary[Vector3, int] = {}
	for i: int in _points.size():
		var key: Vector3 = _points[i].snappedf(0.002)
		if same.has(key):
			parent[i] = same[key]
		else:
			same[key] = i
	for i: int in range(0, _index.size(), 3):
		var a: int = _root(parent, _index[i])
		parent[_root(parent, _index[i + 1])] = a
		parent[_root(parent, _index[i + 2])] = a
	_clump.resize(_index.size() / 3)
	for i: int in range(0, _index.size(), 3):
		var top: int = _root(parent, _index[i])
		_clump[i / 3] = top
		var own := AABB(corner(i), Vector3.ZERO).expand(corner(i + 1)).expand(corner(i + 2))
		if not _members.has(top):
			_members[top] = PackedInt32Array()
			_bounds[top] = own
		else:
			_bounds[top] = _bounds[top].merge(own)
		_members[top].append(i)
	var tints: PackedColorArray = _arrays[Mesh.ARRAY_COLOR] if _arrays.size() > Mesh.ARRAY_COLOR and _arrays[Mesh.ARRAY_COLOR] != null else _colors
	if tints.is_empty():
		return
	for top: int in _members:
		var tone := Vector3.ZERO
		for i: int in _members[top]:
			var tint: Color = tints[_index[i]]
			tone += Vector3(tint.r, tint.g, tint.b)
		tone /= _members[top].size()
		if _lawn or tone.y > tone.x * 1.08 and tone.y > tone.z * 1.12:
			_leafy[top] = true


func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func _weed(shape: DigShape, at: Vector3, reach: float) -> void:
	var clumps: Dictionary[int, bool] = {}
	for i: int in around(at, reach):
		clumps[_clump[i / 3]] = true
	var pulled: Array[AABB] = []
	var edge: Array[int] = []
	for top: int in clumps:
		var own: AABB = _bounds[top]
		var root_at: Vector3 = own.get_center()
		root_at.y = own.position.y
		if shape.size() == 0 or own.size.length() > BIG:
			_set_clump(top, false)
		elif shape.inside(root_at, 0.12):
			pulled.append(own.grow(0.05))
			_set_clump(top, true)
		else:
			edge.append(top)
	for top: int in edge:
		var own: AABB = _bounds[top]
		var pull: bool = false
		if shape.inside(own.get_center(), 0.75):
			for box_near: AABB in pulled:
				if box_near.intersects(own):
					pull = true
					break
		_set_clump(top, pull)


func _set_clump(top: int, gone: bool) -> void:
	for i: int in _members[top]:
		if _gone.has(i) != gone:
			index_changed = true
			if gone:
				_gone[i] = true
			else:
				_gone.erase(i)


func wraps(eye: Vector3) -> bool:
	for top: int in _bounds:
		var own: AABB = _bounds[top]
		if own.size.y < 0.9 or _under.has(top) or not own.grow(0.4).has_point(eye):
			continue
		var from: Vector3 = (eye - own.get_center()) / (own.size * 0.5 + Vector3.ONE * 0.4)
		if from.length_squared() < 1.3:
			return true
	return false


func chunk_keys() -> Array[Vector2i]:
	return _chunks.keys()


func chunk_faces(key: Vector2i) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for i: int in _chunks[key]:
		if not _gone.has(i):
			faces.append(_points[_index[i]])
			faces.append(_points[_index[i + 1]])
			faces.append(_points[_index[i + 2]])
	return faces


func corner(i: int) -> Vector3:
	return _points[_index[i]] + _origin


func around(at: Vector3, reach: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var wide: float = reach + _spread
	for x: int in range(floori((at.x - wide) / CHUNK), floori((at.x + wide) / CHUNK) + 1):
		for z: int in range(floori((at.z - wide) / CHUNK), floori((at.z + wide) / CHUNK) + 1):
			for i: int in _chunks.get(Vector2i(x, z), PackedInt32Array()):
				var a: Vector3 = corner(i)
				var b: Vector3 = corner(i + 1)
				var c: Vector3 = corner(i + 2)
				var low: Vector3 = a.min(b).min(c)
				var high: Vector3 = a.max(b).max(c)
				var dx: float = clampf(at.x, low.x, high.x) - at.x
				var dz: float = clampf(at.z, low.z, high.z) - at.z
				if dx * dx + dz * dz < reach * reach:
					found.append(i)
	return found


func touches_disc(at: Vector3, reach: float, low: float, high: float) -> bool:
	var flat := Vector2(at.x, at.z)
	for i: int in around(at, reach):
		var a: Vector3 = corner(i)
		var b: Vector3 = corner(i + 1)
		var c: Vector3 = corner(i + 2)
		if minf(minf(a.y, b.y), c.y) > at.y + high or maxf(maxf(a.y, b.y), c.y) < at.y + low:
			continue
		var pa := Vector2(a.x, a.z)
		var pb := Vector2(b.x, b.z)
		var pc := Vector2(c.x, c.z)
		if Geometry2D.point_is_inside_triangle(flat, pa, pb, pc):
			return true
		for pair: Array in [[pa, pb], [pb, pc], [pc, pa]]:
			if Geometry2D.get_closest_point_to_segment(flat, pair[0], pair[1]).distance_squared_to(flat) < reach * reach:
				return true
	return false


func cover_at(at: Vector3) -> Dictionary:
	var flat := Vector2(at.x, at.z)
	var best: float = 0.6
	var found: Dictionary = {}
	for i: int in around(at, 0.05):
		var a: Vector3 = corner(i)
		var b: Vector3 = corner(i + 1)
		var c: Vector3 = corner(i + 2)
		if not Geometry2D.point_is_inside_triangle(flat, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			continue
		var weight: Vector3 = Geometry3D.get_triangle_barycentric_coords(Vector3(at.x, (a.y + b.y + c.y) / 3.0, at.z), a, b, c)
		var high: float = weight.x * a.y + weight.y * b.y + weight.z * c.y
		if absf(high - at.y) > best:
			continue
		best = absf(high - at.y)
		found = {
			"color": _colors[_index[i]] * weight.x + _colors[_index[i + 1]] * weight.y + _colors[_index[i + 2]] * weight.z,
			"trait": _uvs[_index[i]].x * weight.x + _uvs[_index[i + 1]].x * weight.y + _uvs[_index[i + 2]].x * weight.z,
			"up": (_normals[_index[i]] * weight.x + _normals[_index[i + 1]] * weight.y + _normals[_index[i + 2]] * weight.z).normalized().y,
		}
	return found


func work(shape: DigShape, at: Vector3, reach: float) -> void:
	next_faces.clear()
	next_patches.clear()
	index_changed = false
	var dirty: Dictionary[Vector2i, bool] = {}
	if role == Role.GREEN:
		_weed(shape, at, reach)
	for i: int in (around(at, reach) if role != Role.GREEN else PackedInt32Array()):
		var a: Vector3 = corner(i)
		var b: Vector3 = corner(i + 1)
		var c: Vector3 = corner(i + 2)
		var mid: Vector3 = (a + b + c) / 3.0
		var was: bool = _gone.has(i)
		var cut: bool = false
		var some: DigShape = shape
		if shape.size() > 0 and (b - a).cross(c - a).normalized().y < -FACING:
			some = shape.part(a.min(b).min(c), a.max(b).max(c))
			cut = some.size() > 0
		if cut:
			_gone[i] = true
			_cut[i] = _slice(some, i, a, b, c)
		else:
			_gone.erase(i)
			_cut.erase(i)
		if cut != was:
			index_changed = true
		if cut or was:
			dirty[Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK))] = true
	if role == Role.BODY:
		for key: Vector2i in dirty:
			var faces: PackedVector3Array = chunk_faces(key)
			for i: int in _chunks[key]:
				if _cut.has(i):
					faces.append_array(_cut[i].points)
			next_faces[key] = faces
		return
	if index_changed:
		_reindex()
	if role == Role.GROUND:
		for key: Vector2i in dirty:
			var whole := Piece.new()
			for i: int in _chunks[key]:
				if _cut.has(i):
					var piece: Piece = _cut[i]
					whole.points.append_array(piece.points)
					whole.normals.append_array(piece.normals)
					whole.colors.append_array(piece.colors)
					whole.uvs.append_array(piece.uvs)
					whole.soils.append_array(piece.soils)
			next_patches[key] = whole


func _reindex() -> void:
	next_index = PackedInt32Array()
	for i: int in range(0, _index.size(), 3):
		if not _gone.has(i) and (_under.is_empty() or not _under.has(_clump[i / 3])):
			next_index.append(_index[i])
			next_index.append(_index[i + 1])
			next_index.append(_index[i + 2])


func covered() -> int:
	return _under.size()


func shelter(boxes: Array[AABB]) -> void:
	var under: Dictionary[int, bool] = {}
	var rooms: Array[AABB] = []
	for laid: AABB in boxes:
		var sheet: bool = laid.size.y < 0.45 and minf(laid.size.x, laid.size.z) > 1.2
		rooms.append(AABB(laid.position, laid.size + Vector3.UP * HEADROOM) if sheet else laid)
	for top: int in _bounds if not boxes.is_empty() else {}:
		var own: AABB = _bounds[top]
		if own.size.length() > (BUSH if _leafy.has(top) else BIG):
			continue
		for box_near: AABB in rooms if _leafy.has(top) else boxes:
			if box_near.intersects(own):
				under[top] = true
				break
	index_changed = under != _under
	_under = under
	if index_changed:
		_reindex()


func rest_mesh(from: Mesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i: int in from.get_surface_count():
		var arrays: Array = _arrays if i == surface else from.surface_get_arrays(i)
		var format: int = _format if i == surface else from.surface_get_format(i)
		if i == surface:
			arrays[Mesh.ARRAY_INDEX] = next_index if not next_index.is_empty() else PackedInt32Array([0, 0, 0])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1))
		mesh.surface_set_material(i, from.surface_get_material(i))
	return mesh


func collect_bed(group: DigShape, center: Vector3, reach: float, bed: PackedVector3Array) -> float:
	# 只取真正挖低的三角面，接回原地表的最低點就是溢水高度。
	var spill: float = INF
	for i: int in around(center, reach):
		if not _cut.has(i):
			continue
		var piece: Piece = _cut[i]
		for k: int in range(0, piece.points.size(), 3):
			var inside: bool = false
			for j: int in range(k, k + 3):
				var depth: float = piece.soils[j].y
				if depth > 0.0 and group.inside(piece.points[j] + _origin + Vector3.UP * depth):
					inside = true
					break
			if not inside:
				continue
			for j: int in range(k, k + 3):
				var point: Vector3 = piece.points[j] + _origin
				if piece.soils[j].y <= 0.0:
					spill = minf(spill, point.y)
				bed.append(point)
	return spill


func _slice(shape: DigShape, i: int, a: Vector3, b: Vector3, c: Vector3) -> Piece:
	var piece := Piece.new()
	var corners := PackedVector3Array([a, b, c])
	var weights := PackedVector3Array([Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)])
	var normals := PackedVector3Array()
	if role == Role.GROUND:
		normals = PackedVector3Array([_normals[_index[i]], _normals[_index[i + 1]], _normals[_index[i + 2]]])
	_split(shape, piece, corners, weights, normals, i)
	return piece


func _split(shape: DigShape, piece: Piece, points: PackedVector3Array, weights: PackedVector3Array, normals: PackedVector3Array, i: int) -> void:
	var low: Vector3 = points[0]
	var high: Vector3 = points[0]
	for point: Vector3 in points:
		low = low.min(point)
		high = high.max(point)
	var first := Vector2i(floori(low.x / STEP + 0.002) + 1, floori(low.z / STEP + 0.002) + 1)
	var last := Vector2i(ceili(high.x / STEP - 0.002) - 1, ceili(high.z / STEP - 0.002) - 1)
	var lines: Vector2i = last - first + Vector2i.ONE
	if (lines.x < 1 and lines.y < 1) or not shape.any_touch(low.x, low.z, high.x, high.z):
		_lay(shape, piece, points, weights, normals, i)
		return
	var axis: int = 0 if lines.x >= lines.y else 2
	var line: float = float(first.x + lines.x / 2 if axis == 0 else first.y + lines.y / 2) * STEP
	for side: float in [1.0, -1.0]:
		var half := PackedVector3Array()
		var share := PackedVector3Array()
		for k: int in points.size():
			var from: Vector3 = points[k]
			var to: Vector3 = points[(k + 1) % points.size()]
			var here: float = (from[axis] - line) * side
			var there: float = (to[axis] - line) * side
			if here >= 0.0:
				half.append(from)
				share.append(weights[k])
			if (here > 0.0 and there < 0.0) or (here < 0.0 and there > 0.0):
				var t: float = here / (here - there)
				var cut: Vector3 = from.lerp(to, t)
				cut[axis] = line
				half.append(cut)
				share.append(weights[k].lerp(weights[(k + 1) % points.size()], t))
		if half.size() > 2:
			_split(shape, piece, half, share, normals, i)


func _lay(shape: DigShape, piece: Piece, points: PackedVector3Array, weights: PackedVector3Array, normals: PackedVector3Array, i: int) -> void:
	var count: int = points.size()
	var moved := PackedVector3Array()
	var leans := PackedVector3Array()
	var soils := PackedVector2Array()
	for k: int in count:
		var at: Vector3 = points[k]
		var both: Vector3 = shape.drop(at.x, at.y, at.z)
		var down: float = both.x - both.y
		moved.append(Vector3(at.x, at.y - down, at.z) - _origin)
		if role == Role.BODY:
			continue
		var lean: Vector3 = (normals[0] * weights[k].x + normals[1] * weights[k].y + normals[2] * weights[k].z).normalized()
		if both.x + both.y > 0.0:
			var slope_x: float = (shape.fall(at.x + 0.08, at.y, at.z) - shape.fall(at.x - 0.08, at.y, at.z)) / 0.16
			var slope_z: float = (shape.fall(at.x, at.y, at.z + 0.08) - shape.fall(at.x, at.y, at.z - 0.08)) / 0.16
			var up: float = maxf(lean.y, 0.2)
			lean = Vector3(lean.x / up + slope_x, 1.0, lean.z / up + slope_z).normalized()
		leans.append(lean)
		soils.append(Vector2(both.z, both.x))
	for k: int in range(1, count - 1):
		for q: int in [0, k, k + 1]:
			piece.points.append(moved[q])
			if role == Role.BODY:
				continue
			piece.normals.append(leans[q])
			piece.colors.append(_colors[_index[i]] * weights[q].x + _colors[_index[i + 1]] * weights[q].y + _colors[_index[i + 2]] * weights[q].z)
			piece.uvs.append(_uvs[_index[i]] * weights[q].x + _uvs[_index[i + 1]] * weights[q].y + _uvs[_index[i + 2]] * weights[q].z)
			piece.soils.append(soils[q])
