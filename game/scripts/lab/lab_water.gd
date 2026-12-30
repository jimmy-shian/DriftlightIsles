class_name LabWater
extends Node3D

const FULL: int = 1000
const FILM: int = 20
const DRIP: int = 10
const NEAR_FULL: int = 900
const LEVEL_GAP: int = 4
const PRESSURE_GAP: int = 8
const SQUEEZE_REACH: int = 4096
const POUR_RISE: int = 4
const DRAW_FILM: int = 30
const TOP_TINT: Color = Color(0.11, 0.42, 0.52)

static var paint: ShaderMaterial
static var cascade: ShaderMaterial

var volume: LabVolume
var cells: PackedInt32Array = PackedInt32Array()
var cell_budget: int = 1500
var probe_budget: int = 600
var draw_every_ms: float = 100.0
var last_step_ms: float = 0.0
var last_draw_ms: float = 0.0
var last_processed: int = 0

var _sx: int = 0
var _layer: int = 0
var _tick: int = 0
var _now: PackedInt32Array = PackedInt32Array()
var _now_at: int = 0
var _next: PackedInt32Array = PackedInt32Array()
var _queued: PackedByteArray = PackedByteArray()
var _rim: PackedByteArray = PackedByteArray()
var _known: PackedByteArray = PackedByteArray()
var _wet: PackedInt32Array = PackedInt32Array()
var _seeds: Dictionary = {}
var _mark: PackedByteArray = PackedByteArray()
var _body: PackedInt32Array = PackedInt32Array()
var _body_at: int = 0
var _edge: PackedInt32Array = PackedInt32Array()
var _spill: Dictionary = {}
var _changed: bool = true
var _drawn_at: int = -1
var _look: MeshInstance3D
var _mesh: ArrayMesh
var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()
var _indices: PackedInt32Array = PackedInt32Array()
var _corners: Dictionary = {}
var _banks: Dictionary = {}
var _tops: Dictionary[int, float] = {}
var _falls: Dictionary[int, float] = {}
var _roll: Dictionary[int, Vector3] = {}
var _curtain: PackedVector3Array = PackedVector3Array()
var _fall_uv: PackedVector2Array = PackedVector2Array()


func setup(shape: LabVolume) -> void:
	volume = shape
	if cells.size() != shape.data.size():
		cells = PackedInt32Array()
		cells.resize(shape.data.size())
		_spill.clear()
	_rebuild()


func pour(cell: Vector3i, amount: int) -> int:
	if amount <= 0 or not _usable(cell):
		return 0
	var i: int = volume.index_of(cell)
	var left: int = amount
	var filled: int = 0
	while left > 0 and filled < POUR_RISE and _rim[i] == 0 and volume.data[i] < LabVolume.SOLID:
		var part: int = mini(left, FULL - cells[i])
		if part > 0:
			cells[i] += part
			left -= part
			filled += 1
			_gain(i)
		i += _layer
	return amount - left


func take(cell: Vector3i, amount: int) -> int:
	if amount <= 0 or not _usable(cell):
		return 0
	var i: int = volume.index_of(cell)
	var part: int = mini(amount, cells[i])
	if part > 0:
		cells[i] -= part
		_lose(i)
	return part


func step() -> void:
	var from: int = Time.get_ticks_usec()
	_tick += 1
	if _now_at >= _now.size():
		_now = _next
		_next = PackedInt32Array()
		_now.sort()
		_now_at = 0
	var stop: int = mini(_now.size(), _now_at + maxi(cell_budget, 1))
	last_processed = stop - _now_at
	if last_processed > 0:
		_flow(stop)
	if not _seeds.is_empty() or not _body.is_empty():
		_probe()
	last_step_ms = (Time.get_ticks_usec() - from) / 1000.0


func _flow(stop: int) -> void:
	var land: PackedByteArray = volume.data
	var sides: Array[int] = [1, -_sx, -1, _sx]
	var turn: int = _tick & 3
	for k: int in range(_now_at, stop):
		var i: int = _now[k]
		_queued[i] = 0
		var had: int = cells[i]
		if had == 0 or land[i] >= LabVolume.SOLID:
			continue
		var w: int = had
		var below: int = i - _layer
		var held: bool = land[below] >= LabVolume.SOLID
		if not held:
			if _rim[below] != 0:
				_drop(below, w)
				w = 0
			else:
				var part: int = mini(w, FULL - cells[below])
				if part > 0:
					cells[below] += part
					w -= part
					_gain(below)
		if w > 0:
			for s: int in 4:
				var j: int = i + sides[(s + turn) & 3]
				if land[j] >= LabVolume.SOLID:
					continue
				var n: int = cells[j]
				if n >= w:
					continue
				if _rim[j] != 0:
					_drop(j, w)
					w = 0
					break
				var under: int = j - _layer
				var part: int = 0
				if land[under] < LabVolume.SOLID and cells[under] < FULL:
					if w <= DRIP:
						continue
					part = mini(w, FULL - n)
				elif n == 0:
					if w <= FILM:
						continue
					part = w >> 1
				else:
					if w - n < LEVEL_GAP:
						continue
					part = (w - n) >> 1
				cells[j] = n + part
				w -= part
				_gain(j)
				if w == 0:
					break
		if w != had:
			cells[i] = w
			_lose(i)
		elif w == FULL or (not held and cells[below] == FULL):
			_seeds[i] = true
	_now_at = stop


func _gain(i: int) -> void:
	_changed = true
	if _known[i] == 0:
		_known[i] = 1
		_wet.append(i)
	if _queued[i] == 0:
		_queued[i] = 1
		_next.append(i)


func _wake(i: int) -> void:
	if _queued[i] == 0 and cells[i] > 0:
		_queued[i] = 1
		_next.append(i)


func _lose(i: int) -> void:
	_changed = true
	var above: int = i + _layer
	for j: int in [i, above, i + 1, i - 1, i + _sx, i - _sx, above + 1, above - 1, above + _sx, above - _sx]:
		if cells[j] > 0 and _queued[j] == 0:
			_queued[j] = 1
			_next.append(j)


func _drop(i: int, amount: int) -> void:
	_drop_at(volume.cell_of(i), amount)


func _drop_at(cell: Vector3i, amount: int) -> void:
	_spill[cell] = int(_spill.get(cell, 0)) + amount


func _probe() -> void:
	var land: PackedByteArray = volume.data
	if _body.is_empty():
		var tries: int = 64
		while tries > 0 and _body.is_empty() and not _seeds.is_empty():
			tries -= 1
			var first: int = -1
			for seed_index: int in _seeds:
				first = seed_index
				break
			_seeds.erase(first)
			if cells[first] != FULL:
				first -= _layer
			if land[first] < LabVolume.SOLID and cells[first] == FULL:
				_mark[first] = 1
				_body.append(first)
		if _body.is_empty():
			return
	var steps: Array[int] = [_layer, 1, -1, _sx, -_sx, -_layer]
	var stop: int = _body_at + maxi(probe_budget, 1)
	while _body_at < _body.size() and _body_at < stop:
		var i: int = _body[_body_at]
		_body_at += 1
		_seeds.erase(i)
		var w: int = cells[i]
		if w < NEAR_FULL:
			continue
		for offset: int in steps:
			var j: int = i + offset
			if _mark[j] != 0 or land[j] >= LabVolume.SOLID or _rim[j] != 0:
				continue
			if offset == _layer and w < FULL:
				continue
			var n: int = cells[j]
			if n < NEAR_FULL and offset == -_layer:
				continue
			_mark[j] = 1
			if n >= NEAR_FULL:
				_body.append(j)
			if n < FULL:
				_edge.append(j)
				_seeds.erase(j)
	if _body_at >= _body.size():
		_balance()
		_clear_probe()


func _clear_probe() -> void:
	for i: int in _body:
		_mark[i] = 0
	for i: int in _edge:
		_mark[i] = 0
	_body.clear()
	_edge.clear()
	_body_at = 0


func _balance() -> void:
	var land: PackedByteArray = volume.data
	var spots := PackedInt32Array()
	var heads := PackedInt32Array()
	var spare := PackedInt32Array()
	var room := PackedInt32Array()
	var low: int = 1 << 30
	var high: int = 0
	for i: int in _edge:
		var below: int = i - _layer
		var deep: bool = land[below] < LabVolume.SOLID
		if deep and cells[below] < FULL:
			continue
		var w: int = cells[i]
		@warning_ignore("integer_division")
		var head: int = (i / _layer) * FULL + w
		var gives: int = w if w > 0 or not deep else FULL
		spots.append(i)
		heads.append(head)
		spare.append(gives)
		room.append(FULL - w)
		low = mini(low, head)
		if gives > 0:
			high = maxi(high, head)
	if high - low < PRESSURE_GAP:
		return
	var a: int = low
	var b: int = high - 1
	while a < b:
		var middle: int = (a + b) >> 1
		var surplus: int = 0
		for k: int in heads.size():
			var gap: int = heads[k] - middle
			surplus += mini(gap, spare[k]) if gap > 0 else maxi(gap, -room[k])
		if surplus <= 0:
			b = middle
		else:
			a = middle + 1
	var sink: int = 0
	for k: int in spots.size():
		var left: int = mini(heads[k] - a, spare[k])
		if left <= 0:
			continue
		var source: int = spots[k] if cells[spots[k]] > 0 else spots[k] - _layer
		left = mini(left, cells[source])
		var moved: int = 0
		while left > 0 and sink < spots.size():
			var part: int = mini(left, mini(a - heads[sink], room[sink]))
			if part <= 0:
				sink += 1
				continue
			cells[spots[sink]] += part
			heads[sink] += part
			room[sink] -= part
			left -= part
			moved += part
			_gain(spots[sink])
		if moved > 0:
			cells[source] -= moved
			_lose(source)
		if sink >= spots.size():
			break


func terrain_changed(low: Vector3i, high: Vector3i) -> void:
	_stop_probe()
	var a: Vector3i = (low - Vector3i.ONE * 2).max(Vector3i.ONE)
	var b: Vector3i = (high + Vector3i.ONE * 2).min(volume.size - Vector3i.ONE * 2)
	var stuck: Dictionary = {}
	var span: Vector3i = (b - a + Vector3i.ONE).max(Vector3i.ZERO)
	if span.x * span.y * span.z > _wet.size():
		for i: int in _wet:
			var cell: Vector3i = volume.cell_of(i)
			if cells[i] > 0 and cell.clamp(a, b) == cell:
				_check_ground(i, stuck)
	else:
		for y: int in range(a.y, b.y + 1):
			for z: int in range(a.z, b.z + 1):
				var i: int = a.x + _sx * z + _layer * y
				for x: int in span.x:
					if cells[i + x] > 0:
						_check_ground(i + x, stuck)
	if not stuck.is_empty():
		_squeeze(stuck)


func _check_ground(i: int, stuck: Dictionary) -> void:
	if volume.data[i] >= LabVolume.SOLID:
		stuck[i] = cells[i]
	else:
		_wake(i)


func _squeeze(stuck: Dictionary) -> void:
	for i: int in stuck:
		cells[i] = 0
		_lose(i)
	while not stuck.is_empty():
		var group := PackedInt32Array([stuck.keys()[0]])
		var amount: int = stuck[group[0]]
		stuck.erase(group[0])
		var at: int = 0
		while at < group.size():
			for offset: int in [_layer, 1, -1, _sx, -_sx, -_layer]:
				var j: int = group[at] + offset
				if stuck.has(j):
					amount += int(stuck[j])
					stuck.erase(j)
					group.append(j)
			at += 1
		_spread(group, amount)


func _spread(starts: PackedInt32Array, amount: int) -> void:
	var origin_index: int = starts[0]
	var queue: PackedInt32Array = starts.duplicate()
	var seen: Dictionary = {}
	for i: int in queue:
		seen[i] = true
	var at: int = 0
	while amount > 0 and at < queue.size() and at < SQUEEZE_REACH:
		var i: int = queue[at]
		at += 1
		if volume.data[i] < LabVolume.SOLID and cells[i] < FULL:
			var part: int = mini(amount, FULL - cells[i])
			cells[i] += part
			amount -= part
			_gain(i)
		for offset: int in [_layer, 1, -1, _sx, -_sx, -_layer]:
			var j: int = i + offset
			if _rim[j] == 0 and volume.data[j] < LabVolume.SOLID and not seen.has(j):
				seen[j] = true
				queue.append(j)
	if amount > 0:
		_drop(origin_index, amount)


func remap(low_pad: Vector3i, old_size: Vector3i) -> void:
	_stop_probe()
	var old_cells: PackedInt32Array = cells
	var old_wet: PackedInt32Array = _wet
	var old_active: PackedInt32Array = _now.slice(_now_at)
	old_active.append_array(_next)
	var old_seeds: Array = _seeds.keys()
	cells = PackedInt32Array()
	cells.resize(volume.data.size())
	_prepare()
	for i: int in old_wet:
		if old_cells[i] > 0:
			var to: int = _shifted(i, old_size, low_pad)
			cells[to] = old_cells[i]
			_known[to] = 1
			_wet.append(to)
	for i: int in old_active:
		_wake(_shifted(i, old_size, low_pad))
	for i: int in old_seeds:
		_seeds[_shifted(i, old_size, low_pad)] = true
	var spilled: Dictionary = {}
	for cell: Vector3i in _spill:
		spilled[cell + low_pad] = _spill[cell]
	_spill = spilled
	_changed = true


func move_part(target: LabWater, part_low: Vector3i, cells_moved: Dictionary) -> void:
	_stop_probe()
	_compact()
	var order: PackedInt32Array = _wet.duplicate()
	order.sort()
	var owner_child: Dictionary = {}
	for i: int in order:
		var child: bool = false
		var at: int = i
		while at >= 0:
			if owner_child.has(at):
				child = owner_child[at]
				break
			if volume.data[at] >= LabVolume.SOLID:
				break
			if cells_moved.has(at):
				var place: Vector3i = volume.cell_of(at) - part_low
				if target.volume.solid(place):
					child = true
					break
			at -= _layer
		owner_child[i] = child
		if child:
			var amount: int = cells[i]
			cells[i] = 0
			_lose(i)
			target._receive(volume.cell_of(i) - part_low, amount)
	for i: int in _wet:
		_wake(i)


func take_part_back(source: LabWater, shift: Vector3i) -> void:
	_stop_probe()
	for i: int in source._wet:
		var amount: int = source.cells[i]
		if amount > 0:
			_receive(source.volume.cell_of(i) + shift, amount)
	for cell: Vector3i in source._spill:
		_drop_at(cell + shift, source._spill[cell])
	source._spill.clear()
	source.cells.fill(0)
	source._rebuild()
	for i: int in _wet:
		_wake(i)


func _receive(cell: Vector3i, amount: int) -> void:
	if cell.y > volume.size.y - 2:
		cell.y = volume.size.y - 2
	if not _usable(cell):
		_drop_at(cell, amount)
		return
	var i: int = volume.index_of(cell)
	if volume.data[i] < LabVolume.SOLID and cells[i] + amount <= FULL:
		cells[i] += amount
		_gain(i)
	else:
		_spread(PackedInt32Array([i]), amount)


func total() -> int:
	var sum: int = 0
	for i: int in _wet:
		sum += cells[i]
	return sum


func pending_spill() -> int:
	var sum: int = 0
	for cell: Vector3i in _spill:
		sum += int(_spill[cell])
	return sum


func take_spill() -> Array:
	var made: Array = []
	for cell: Vector3i in _spill:
		made.append({"at": volume.to_point(cell), "amount": _spill[cell]})
	_spill.clear()
	return made


func active_count() -> int:
	return _now.size() - _now_at + _next.size() + _seeds.size() + _body.size() - _body_at


func level_at(point: Vector3) -> float:
	var i: int = _surface_near(point)
	if i < 0:
		return NAN
	return volume.origin.y + volume.cell_of(i).y - 0.5 + cells[i] / float(FULL)


func depth_at(point: Vector3) -> float:
	var i: int = _surface_near(point)
	if i < 0:
		return 0.0
	var sum: int = cells[i]
	i -= _layer
	while i >= 0 and cells[i] == FULL:
		sum += FULL
		i -= _layer
	return sum / float(FULL)


func tops() -> Array:
	return _tops.keys()


func _surface_near(point: Vector3) -> int:
	var cell: Vector3i = volume.to_cell(point)
	cell.y = 1
	if not _usable(cell):
		return -1
	var i: int = volume.index_of(cell)
	var best: int = -1
	var nearest: float = INF
	for y: int in range(1, volume.size.y - 1):
		if cells[i] > 0 and cells[i + _layer] == 0:
			var away: float = absf(volume.origin.y + y - 0.5 + cells[i] / float(FULL) - point.y)
			if away < nearest:
				nearest = away
				best = i
		i += _layer
	return best


func export_state() -> Dictionary:
	var lost: Array = []
	for cell: Vector3i in _spill:
		lost.append([cell.x, cell.y, cell.z, _spill[cell]])
	return {
		"count": cells.size(),
		"cells": Marshalls.raw_to_base64(cells.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)),
		"spill": lost,
	}


func import_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var count: int = int(state["count"])
	if volume != null and count != volume.data.size():
		push_error("water grid does not match terrain")
		return
	cells = Marshalls.base64_to_raw(state["cells"]).decompress(count * 4, FileAccess.COMPRESSION_ZSTD).to_int32_array()
	_spill.clear()
	for lost: Array in state["spill"]:
		_drop_at(Vector3i(int(lost[0]), int(lost[1]), int(lost[2])), int(lost[3]))
	if volume != null:
		_rebuild()


func memory_bytes() -> int:
	return cells.size() * 8 + (_now.size() + _next.size() + _wet.size() + _body.size() + _edge.size()) * 4


func redraw() -> void:
	if not _changed:
		return
	var from: int = Time.get_ticks_usec()
	if _drawn_at >= 0 and (from - _drawn_at) / 1000.0 < maxf(draw_every_ms, last_draw_ms * 8.0):
		return
	_changed = false
	_compact()
	_points.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	_corners.clear()
	_banks.clear()
	_tops.clear()
	_falls.clear()
	_roll.clear()
	_curtain.clear()
	_fall_uv.clear()
	var land: PackedByteArray = volume.data
	for i: int in _wet:
		if cells[i + _layer] == 0:
			_trace_column(i, land)
	for i: int in _tops:
		_draw_cell(i, land)
	for i: int in _banks:
		_draw_bank(i)
	if _look == null:
		_make_look()
	_mesh.clear_surfaces()
	if not _indices.is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _indices
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_mesh.surface_set_material(0, paint)
	if not _curtain.is_empty():
		var falls: Array = []
		falls.resize(Mesh.ARRAY_MAX)
		falls[Mesh.ARRAY_VERTEX] = _curtain
		falls[Mesh.ARRAY_TEX_UV] = _fall_uv
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, falls)
		_mesh.surface_set_material(_mesh.get_surface_count() - 1, cascade)
	_drawn_at = Time.get_ticks_usec()
	last_draw_ms = (_drawn_at - from) / 1000.0


func triangle_count() -> int:
	@warning_ignore("integer_division")
	return (_indices.size() + _curtain.size()) / 3


func _make_look() -> void:
	if paint == null:
		paint = LabIsland.materials().water
		cascade = ShaderMaterial.new()
		cascade.shader = preload("res://shaders/lab_cascade.gdshader")
		cascade.set_shader_parameter("wc_water", SoftMaterials.WC_WATER)
		cascade.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
		cascade.set_shader_parameter("land_tiles", SoftMaterials.LAND_TILES)
		ShaderFeed.watch(cascade)
	_mesh = ArrayMesh.new()
	_look = MeshInstance3D.new()
	_look.mesh = _mesh
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)


func _trace_column(i: int, land: PackedByteArray) -> void:
	var bottom: int = i
	var amount: int = cells[i]
	while cells[bottom - _layer] > 0:
		bottom -= _layer
		amount += cells[bottom]
	if amount <= DRAW_FILM:
		if amount <= DRIP or maxi(maxi(cells[i - 1], cells[i + 1]), maxi(cells[i - _sx], cells[i + _sx])) <= DRAW_FILM:
			return
	var level: float = volume.to_point(volume.cell_of(i)).y - 0.5 + cells[i] / float(FULL)
	var floor_index: int = bottom - _layer
	if land[floor_index] >= LabVolume.SOLID:
		if amount < FULL:
			var surface: float = volume.to_point(volume.cell_of(bottom)).y - 1.0
			surface += float(land[floor_index] - LabVolume.SOLID) / (land[floor_index] - land[bottom])
			level = maxf(level, surface + minf(0.16, amount * 0.0025))
	elif bottom != i:
		_falls[i] = volume.to_point(volume.cell_of(bottom)).y - 0.5
	_tops[i] = level


func _draw_cell(i: int, land: PackedByteArray) -> void:
	var a := _corner(i, i)
	var b := _corner(i + 1, i)
	var c := _corner(i + _sx + 1, i)
	var d := _corner(i + _sx, i)
	_indices.append_array(PackedInt32Array([a, b, c, a, c, d]))
	if _falls.has(i):
		_draw_side(i, i - _sx, a, b)
		_draw_side(i, i + 1, b, c)
		_draw_side(i, i + _sx, c, d)
		_draw_side(i, i - 1, d, a)
	elif not _falls.is_empty():
		if _falls.has(i - 1) or _falls.has(i + 1):
			_draw_apron(i, i - _sx, a, b, 1)
			_draw_apron(i, i + _sx, c, d, -1)
		if _falls.has(i - _sx) or _falls.has(i + _sx):
			_draw_apron(i, i + 1, b, c, _sx)
			_draw_apron(i, i - 1, d, a, -_sx)
	if not _falls.has(i) and (cells[i] > 240 or cells[i - _layer] >= NEAR_FULL):
		for j: int in [i - _sx - 1, i - _sx, i - _sx + 1, i - 1, i + 1, i + _sx - 1, i + _sx, i + _sx + 1]:
			if land[j] >= LabVolume.SOLID and land[j - _layer] >= LabVolume.SOLID:
				_banks[j] = true


func _draw_bank(i: int) -> void:
	var keys: Array[int] = [i, i + 1, i + 1 + _sx, i + _sx]
	var center := volume.to_point(volume.cell_of(i))
	var height := center.y
	for k: int in keys:
		if _corners.has(k):
			height = minf(height, _points[_corners[k]].y)
	var hub := _bank_point(Vector3(center.x, height, center.z))
	var sides: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	for edge: int in 4:
		var a: int = _corners.get(keys[edge], -1)
		var b: int = _corners.get(keys[(edge + 1) % 4], -1)
		if a < 0 and b < 0:
			continue
		if a < 0 or b < 0:
			var mid := center + sides[edge] * 0.5
			mid.y = minf(center.y, _points[maxi(a, b)].y)
			if a < 0:
				a = _bank_point(mid)
			else:
				b = _bank_point(mid)
		_indices.append_array(PackedInt32Array([hub, a, b]))


func _bank_point(point: Vector3) -> int:
	_points.append(point)
	_normals.append(Vector3.UP)
	_colors.append(TOP_TINT)
	return _points.size() - 1


func _draw_apron(i: int, j: int, a: int, b: int, along: int) -> void:
	if _tops.has(j):
		return
	var start := _falls.has(i - along) and not _tops.has(j - along)
	var end := _falls.has(i + along) and not _tops.has(j + along)
	if not start and not end:
		return
	var left := _points[a]
	var right := _points[b]
	var push_l: Vector3 = _roll.get(a, Vector3.ZERO) * 0.36 if start else Vector3.ZERO
	var push_r: Vector3 = _roll.get(b, Vector3.ZERO) * 0.36 if end else Vector3.ZERO
	var low_l := left + push_l + Vector3.DOWN * (1.48 if start else 0.39)
	var low_r := right + push_r + Vector3.DOWN * (1.48 if end else 0.39)
	_curl(left, right, push_l, push_r, low_l, low_r, 0.36, 1.48)


func _draw_side(i: int, j: int, a: int, b: int) -> void:
	if _tops.has(j):
		return
	var left := _points[a]
	var right := _points[b]
	var floor_y := minf(_falls[i], minf(left.y, right.y) - 0.15)
	var deep := minf(left.y, right.y) - floor_y
	var bend := minf(0.36, deep * 0.48)
	var push_l: Vector3 = _roll.get(a, Vector3.ZERO) * bend
	var push_r: Vector3 = _roll.get(b, Vector3.ZERO) * bend
	var low_l := Vector3(left.x + push_l.x, floor_y, left.z + push_l.z)
	var low_r := Vector3(right.x + push_r.x, floor_y, right.z + push_r.z)
	_curl(left, right, push_l, push_r, low_l, low_r, bend, deep)


func _curl(left: Vector3, right: Vector3, push_l: Vector3, push_r: Vector3, low_l: Vector3, low_r: Vector3, bend: float, deep: float) -> void:
	var crest_l := left + push_l * 0.39 + Vector3.DOWN * bend * 0.075
	var crest_r := right + push_r * 0.39 + Vector3.DOWN * bend * 0.075
	var lip_l := left + push_l * 0.74 + Vector3.DOWN * bend * 0.28
	var lip_r := right + push_r * 0.74 + Vector3.DOWN * bend * 0.28
	var turn_l := left + push_l + Vector3.DOWN * bend
	var turn_r := right + push_r + Vector3.DOWN * bend
	_fall_band(left, right, crest_l, crest_r, 0.0, bend * 0.075, deep)
	_fall_band(crest_l, crest_r, lip_l, lip_r, bend * 0.075, bend * 0.28, deep)
	_fall_band(lip_l, lip_r, turn_l, turn_r, bend * 0.28, bend, deep)
	_fall_band(turn_l, turn_r, low_l, low_r, bend, deep, deep)


func _fall_band(left: Vector3, right: Vector3, low_l: Vector3, low_r: Vector3, start: float, end: float, deep: float) -> void:
	var head := Vector2(start, deep - start)
	var foot := Vector2(end, deep - end)
	_curtain.append_array(PackedVector3Array([right, left, low_l, right, low_l, low_r]))
	_fall_uv.append_array(PackedVector2Array([head, head, foot, head, foot, foot]))


func _corner(k: int, source: int) -> int:
	if _corners.has(k):
		return _corners[k]
	var base := volume.to_point(volume.cell_of(k)) - Vector3.ONE * 0.5
	var sum := Vector3.ZERO
	var count := 0
	var supported := 0
	var thin := true
	var fall := false
	var open := Vector3.ZERO
	var depth := 0.0
	var higher := -INF
	for j: int in [k - _sx - 1, k - _sx, k - 1, k]:
		var neighbor := j
		if not _tops.has(j):
			if _tops.has(j - _layer) and volume.data[j] < LabVolume.SOLID:
				neighbor -= _layer
			elif _tops.has(j + _layer) and volume.data[j + _layer] < LabVolume.SOLID:
				neighbor += _layer
			else:
				continue
		var height: float = _tops[neighbor]
		if absf(height - _tops[source]) > 1.12:
			continue
		var offset := Vector3(0.5 if j == k or j == k - _sx else -0.5, 0, 0.5 if j >= k - 1 else -0.5)
		sum += Vector3(offset.x, height, offset.z)
		higher = maxf(higher, height)
		count += 1
		depth += minf(1.0, (cells[neighbor] + cells[neighbor - _layer]) / float(FULL))
		if _falls.has(neighbor):
			fall = true
			open += offset
		else:
			supported += 1
		if cells[neighbor] > 240 or cells[neighbor - _layer] >= NEAR_FULL:
			thin = false
	var point := base
	point.y = sum.y / count
	if thin and not fall:
		point.y = lerpf(point.y, higher, 0.40)
		var inset := Vector3(sum.x, 0.0, sum.z) / count
		point += inset * (0.64 if count == 1 else 0.30)
	if fall and supported > 0 and not open.is_zero_approx():
		_roll[_points.size()] = -open.normalized() * 0.44
	if fall and supported == 0:
		point.y -= 0.18 if count > 1 else 0.10
		point += open * (-0.08 if count == 1 else -0.05)
		_roll[_points.size()] = -open.normalized() * 0.91
	var made := _points.size()
	_points.append(point)
	_normals.append(Vector3.UP)
	var shore := 1.0 - smoothstep(0.0, 1.0, depth * 0.25)
	_colors.append(TOP_TINT.lerp(Color(0.65, 0.91, 0.88), 0.92 if fall else shore * 0.86))
	_corners[k] = made
	return made


func _usable(cell: Vector3i) -> bool:
	return volume != null and volume.inside(cell) and _rim[volume.index_of(cell)] == 0


func _shifted(i: int, old_size: Vector3i, low_pad: Vector3i) -> int:
	var layer: int = old_size.x * old_size.z
	var rest: int = i % layer
	@warning_ignore("integer_division")
	return volume.index_of(Vector3i(rest % old_size.x, i / layer, rest / old_size.x) + low_pad)


func _stop_probe() -> void:
	for i: int in _body:
		if cells[i] > 0:
			_seeds[i] = true
			break
	_clear_probe()


func _compact() -> void:
	var kept := PackedInt32Array()
	for i: int in _wet:
		if cells[i] > 0:
			kept.append(i)
		else:
			_known[i] = 0
	_wet = kept


func _prepare() -> void:
	var size: Vector3i = volume.size
	var count: int = volume.data.size()
	_sx = size.x
	_layer = size.x * size.z
	_now = PackedInt32Array()
	_now_at = 0
	_next = PackedInt32Array()
	_wet = PackedInt32Array()
	_seeds.clear()
	_body.clear()
	_edge.clear()
	_body_at = 0
	_queued = PackedByteArray()
	_queued.resize(count)
	_known = _queued.duplicate()
	_mark = _queued.duplicate()
	_rim = _queued.duplicate()
	for y: int in size.y:
		for z: int in size.z:
			var row: int = _sx * z + _layer * y
			if y == 0 or z == 0 or y == size.y - 1 or z == size.z - 1:
				for x: int in size.x:
					_rim[row + x] = 1
			else:
				_rim[row] = 1
				_rim[row + _sx - 1] = 1


func _rebuild() -> void:
	_prepare()
	_changed = true
	for i: int in cells.size():
		if cells[i] > 0:
			if _rim[i] != 0:
				_drop(i, cells[i])
				cells[i] = 0
			else:
				_gain(i)
