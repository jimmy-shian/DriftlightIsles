class_name LabVolume
extends RefCounted

const SOLID: int = 128
const FULL: int = 255
const CHUNK: int = 16
const SOIL: int = 0
const SAND: int = 1
const STONE: int = 2
const GRASS: int = 3
const SLOPE: float = 110.0

var size: Vector3i
var origin: Vector3
var data: PackedByteArray = PackedByteArray()
var kinds: PackedByteArray = PackedByteArray()


static func blank(new_size: Vector3i, new_origin: Vector3) -> LabVolume:
	var made := LabVolume.new()
	made.size = new_size
	made.origin = new_origin
	made.data.resize(new_size.x * new_size.y * new_size.z)
	made.kinds.resize(made.data.size())
	return made


static func island(seed_value: int, radius: float, depth: float, rise: float = 3.0, basin: Vector4 = Vector4.ZERO) -> LabVolume:
	var half: int = ceili(radius * 1.15) + 3
	var below: int = ceili(depth) + 3
	var above: int = ceili(rise) + 10
	var made: LabVolume = blank(Vector3i(half * 2 + 1, below + above + 1, half * 2 + 1), Vector3(-half, -below, -half))
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.045
	var layer: int = made.size.x * made.size.z
	for z: int in range(1, made.size.z - 1):
		for x: int in range(1, made.size.x - 1):
			var at := Vector2(x - half, z - half)
			var edge: float = radius * (1.0 + 0.13 * noise.get_noise_2d(at.x * 1.7, at.y * 1.7))
			var far: float = at.length()
			if far > edge + 1.5:
				continue
			var share: float = clampf(1.0 - far / edge, 0.0, 1.0)
			var top: float = rise * (0.5 + noise.get_noise_2d(at.x, at.y)) * smoothstep(0.0, 0.35, share)
			if basin.z > 0.0:
				var dip: float = clampf(1.0 - Vector2(at.x - basin.x, at.y - basin.y).length() / basin.z, 0.0, 1.0)
				top -= basin.w * smoothstep(0.0, 0.6, dip)
			var low: float = -depth * pow(share, 0.6) - 1.4 + noise.get_noise_2d(at.x * 2.5 + 90.0, at.y * 2.5) * 1.5
			var side: float = edge - far
			for y: int in range(1, made.size.y - 1):
				var h: float = y - below
				var inside: float = minf(minf(top - h, h - low), side)
				if inside < -1.2:
					continue
				var index: int = x + made.size.x * z + layer * y
				made.data[index] = clampi(roundi(SOLID + inside * SLOPE), 0, FULL)
				var under: float = top - h
				made.kinds[index] = GRASS if under < 1.0 else (SOIL if under < 4.0 else STONE)
	var pieces: Array[PackedInt32Array] = made.components()
	pieces.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return run_cells(a) > run_cells(b))
	for i: int in range(1, pieces.size()):
		made.take_part(pieces[i], false)
	return made


func index_of(cell: Vector3i) -> int:
	return cell.x + size.x * (cell.z + size.z * cell.y)


func cell_of(index: int) -> Vector3i:
	var layer: int = size.x * size.z
	@warning_ignore("integer_division")
	var y: int = index / layer
	var rest: int = index % layer
	@warning_ignore("integer_division")
	return Vector3i(rest % size.x, y, rest / size.x)


func inside(cell: Vector3i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.z >= 0 and cell.x < size.x and cell.y < size.y and cell.z < size.z


func solid(cell: Vector3i) -> bool:
	return inside(cell) and data[index_of(cell)] >= SOLID


func to_cell(point: Vector3) -> Vector3i:
	return Vector3i((point - origin).round())


func to_point(cell: Vector3i) -> Vector3:
	return origin + Vector3(cell)


func density(point: Vector3) -> float:
	var at: Vector3 = point - origin
	var low := Vector3i(at.floor())
	if low.x < 0 or low.y < 0 or low.z < 0 or low.x >= size.x - 1 or low.y >= size.y - 1 or low.z >= size.z - 1:
		return 0.0
	var part: Vector3 = at - Vector3(low)
	var layer: int = size.x * size.z
	var i: int = index_of(low)
	var a: float = lerpf(data[i], data[i + 1], part.x)
	var b: float = lerpf(data[i + size.x], data[i + size.x + 1], part.x)
	var c: float = lerpf(data[i + layer], data[i + layer + 1], part.x)
	var d: float = lerpf(data[i + layer + size.x], data[i + layer + size.x + 1], part.x)
	return lerpf(lerpf(a, b, part.z), lerpf(c, d, part.z), part.y)


func top_at(point: Vector3) -> float:
	var y: float = origin.y + size.y - 1.0
	while y > origin.y:
		if density(Vector3(point.x, y, point.z)) >= SOLID:
			var low: float = y
			var high: float = y + 0.5
			for i: int in 6:
				var middle: float = (low + high) * 0.5
				if density(Vector3(point.x, middle, point.z)) >= SOLID:
					low = middle
				else:
					high = middle
			return low
		y -= 0.5
	return NAN


func mass() -> int:
	var total: int = 0
	for value: int in data:
		total += value
	return total


func solid_count() -> int:
	var total: int = 0
	for value: int in data:
		if value >= SOLID:
			total += 1
	return total


func brush_box(center: Vector3, radius: float) -> Array[Vector3i]:
	var at: Vector3 = center - origin
	var reach: float = radius + 1.3
	var low := Vector3i((at - Vector3.ONE * reach).floor()).max(Vector3i.ONE)
	var high := Vector3i((at + Vector3.ONE * reach).ceil()).min(size - Vector3i.ONE * 2)
	return [low, high]


func carve(center: Vector3, radius: float) -> Dictionary:
	return _brush(center, radius, true, 0, 0x7fffffff)


func fill(center: Vector3, radius: float, kind: int, budget: int = 0x7fffffff) -> Dictionary:
	return _brush(center, radius, false, kind, budget)


func _brush(center: Vector3, radius: float, cutting: bool, kind: int, budget: int) -> Dictionary:
	var box: Array[Vector3i] = brush_box(center, radius)
	var at: Vector3 = center - origin
	var gained: Dictionary = {}
	var spent: int = 0
	var touched: bool = false
	for y: int in range(box[0].y, box[1].y + 1):
		for z: int in range(box[0].z, box[1].z + 1):
			var index: int = box[0].x + size.x * (z + size.z * y)
			for x: int in range(box[0].x, box[1].x + 1):
				var near: float = radius - Vector3(x - at.x, y - at.y, z - at.z).length()
				if near > -1.2:
					var value: int = clampi(roundi(SOLID + near * SLOPE), 0, FULL)
					var old: int = data[index]
					if cutting:
						var left: int = mini(old, FULL - value)
						if left != old:
							gained[kinds[index]] = int(gained.get(kinds[index], 0)) + old - left
							data[index] = left
							touched = true
					else:
						var more: int = mini(maxi(old, value), old + budget - spent)
						if more != old:
							spent += more - old
							if old < SOLID:
								kinds[index] = kind
							data[index] = more
							touched = true
				index += 1
	return {"low": box[0], "high": box[1], "gained": gained, "spent": spent, "touched": touched}


func copy_box(low: Vector3i, high: Vector3i) -> Dictionary:
	var values := PackedByteArray()
	var types := PackedByteArray()
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			var index: int = low.x + size.x * (z + size.z * y)
			values.append_array(data.slice(index, index + high.x - low.x + 1))
			types.append_array(kinds.slice(index, index + high.x - low.x + 1))
	return {"low": low, "high": high, "origin": origin, "data": values, "kinds": types}


func paste_box(patch: Dictionary) -> void:
	var shift := Vector3i((Vector3(patch["origin"]) - origin).round())
	var low: Vector3i = patch["low"] + shift
	var high: Vector3i = patch["high"] + shift
	var from: PackedByteArray = patch["data"]
	var types: PackedByteArray = patch["kinds"]
	var i: int = 0
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			var index: int = low.x + size.x * (z + size.z * y)
			for x: int in range(low.x, high.x + 1):
				if x >= 0 and y >= 0 and z >= 0 and x < size.x and y < size.y and z < size.z:
					data[index] = from[i]
					kinds[index] = types[i]
				index += 1
				i += 1


func pad(low_pad: Vector3i, high_pad: Vector3i) -> void:
	var made: LabVolume = blank(size + low_pad + high_pad, origin - Vector3(low_pad))
	for y: int in size.y:
		for z: int in size.z:
			var index: int = size.x * (z + size.z * y)
			var to: int = made.index_of(Vector3i(low_pad.x, y + low_pad.y, z + low_pad.z))
			for x: int in size.x:
				made.data[to + x] = data[index + x]
				made.kinds[to + x] = kinds[index + x]
	size = made.size
	origin = made.origin
	data = made.data
	kinds = made.kinds


func room_for(center: Vector3, radius: float) -> Array[Vector3i]:
	var at: Vector3 = center - origin
	var reach: float = radius + 3.0
	var low := Vector3i((Vector3.ONE * reach - at).ceil()).max(Vector3i.ZERO)
	var high := Vector3i((at + Vector3.ONE * reach).ceil()) - size + Vector3i.ONE
	return [low, high.max(Vector3i.ZERO)]


func may_split(low: Vector3i, high: Vector3i) -> bool:
	return components(low - Vector3i.ONE, high + Vector3i.ONE).size() > 1


func components(low: Vector3i = Vector3i.ZERO, high: Vector3i = Vector3i(1 << 20, 1 << 20, 1 << 20)) -> Array[PackedInt32Array]:
	low = low.max(Vector3i.ZERO)
	high = high.min(size - Vector3i.ONE)
	var starts := PackedInt32Array()
	var ends := PackedInt32Array()
	var parent := PackedInt32Array()
	var width: int = high.z - low.z + 1
	var rows := PackedInt32Array()
	rows.resize(width * (high.y - low.y + 1) + 1)
	var row: int = 0
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			rows[row] = starts.size()
			var base: int = size.x * (z + size.z * y)
			var open: int = -1
			for x: int in range(low.x, high.x + 1):
				if data[base + x] >= SOLID:
					if open < 0:
						open = x
				elif open >= 0:
					parent.append(starts.size())
					starts.append(base + open)
					ends.append(base + x - 1)
					open = -1
			if open >= 0:
				parent.append(starts.size())
				starts.append(base + open)
				ends.append(base + high.x)
			row += 1
	rows[row] = starts.size()
	var layer: int = size.x * size.z
	for r: int in row:
		if r % width > 0:
			_join(rows, r, r - 1, size.x, starts, ends, parent)
		if r >= width:
			_join(rows, r, r - width, layer, starts, ends, parent)
	var groups: Dictionary = {}
	for i: int in starts.size():
		var top: int = _root(parent, i)
		if not groups.has(top):
			groups[top] = []
		(groups[top] as Array).append(i)
	var found: Array[PackedInt32Array] = []
	for top: int in groups:
		var runs := PackedInt32Array()
		for i: int in groups[top]:
			runs.append(starts[i])
			runs.append(ends[i])
		found.append(runs)
	return found


static func run_cells(runs: PackedInt32Array) -> int:
	var total: int = 0
	for i: int in range(0, runs.size(), 2):
		total += runs[i + 1] - runs[i] + 1
	return total


func _join(rows: PackedInt32Array, here: int, there: int, offset: int, starts: PackedInt32Array, ends: PackedInt32Array, parent: PackedInt32Array) -> void:
	var a: int = rows[here]
	var b: int = rows[there]
	while a < rows[here + 1] and b < rows[there + 1]:
		if starts[a] <= ends[b] + offset and starts[b] + offset <= ends[a]:
			var one: int = _root(parent, a)
			var two: int = _root(parent, b)
			if one != two:
				parent[maxi(one, two)] = mini(one, two)
		if ends[a] < ends[b] + offset:
			a += 1
		else:
			b += 1


func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func take_part(runs: PackedInt32Array, listed: bool = true) -> Dictionary:
	var low := size
	var high := Vector3i.ZERO
	var mask := PackedByteArray()
	mask.resize(data.size())
	for i: int in range(0, runs.size(), 2):
		var a: Vector3i = cell_of(runs[i])
		low = low.min(a)
		high = high.max(Vector3i(a.x + runs[i + 1] - runs[i], a.y, a.z))
		for index: int in range(runs[i], runs[i + 1] + 1):
			mask[index] = 1
	low = (low - Vector3i.ONE * 2).max(Vector3i.ZERO)
	high = (high + Vector3i.ONE * 2).min(size - Vector3i.ONE)
	var layer: int = size.x * size.z
	var steps: Array[int] = [1, -1, size.x, -size.x, layer, -layer]
	var shell := PackedInt32Array()
	for i: int in range(0, runs.size(), 2):
		var from: int = runs[i]
		var length: int = runs[i + 1] - from + 1
		_shell_at(from - 1, mask, steps, shell)
		_shell_at(from + length, mask, steps, shell)
		for step: int in [size.x, -size.x, layer, -layer]:
			var start: int = from + step
			if start < 0 or start + length > data.size():
				continue
			var row: PackedByteArray = data.slice(start, start + length)
			if row.count(FULL) + row.count(0) == length:
				continue
			for k: int in length:
				if row[k] > 0 and row[k] < SOLID:
					_shell_at(start + k, mask, steps, shell)
	for index: int in shell:
		mask[index] = 1
	var part: LabVolume = blank(high - low + Vector3i.ONE, to_point(low))
	var cells: Dictionary = {}
	for i: int in range(0, runs.size(), 2):
		var to: int = part.index_of(cell_of(runs[i]) - low) - runs[i]
		for index: int in range(runs[i], runs[i + 1] + 1):
			part.data[index + to] = data[index]
			part.kinds[index + to] = kinds[index]
			data[index] = 0
			if listed:
				cells[index] = true
	for index: int in shell:
		if mask[index] == 2:
			continue
		mask[index] = 2
		var to: int = part.index_of(cell_of(index) - low)
		part.data[to] = data[index]
		part.kinds[to] = kinds[index]
		data[index] = 0
		if listed:
			cells[index] = true
	return {"volume": part, "low": low, "high": high, "cells": cells}


func _shell_at(side: int, mask: PackedByteArray, steps: Array[int], shell: PackedInt32Array) -> void:
	if side < 0 or side >= data.size() or data[side] == 0 or data[side] >= SOLID or mask[side] != 0:
		return
	for other: int in steps:
		var beyond: int = side + other
		if beyond >= 0 and beyond < data.size() and data[beyond] >= SOLID and mask[beyond] != 1:
			return
	shell.append(side)


func put_back(part: LabVolume) -> void:
	var shift := Vector3i((part.origin - origin).round())
	for index: int in part.data.size():
		var value: int = part.data[index]
		if value == 0:
			continue
		var cell: Vector3i = part.cell_of(index) + shift
		if inside(cell):
			var to: int = index_of(cell)
			if value > data[to]:
				data[to] = value
				kinds[to] = part.kinds[index]


func chunk_count() -> Vector3i:
	return Vector3i((Vector3(size - Vector3i.ONE) / CHUNK).ceil())


func copy() -> LabVolume:
	var made := LabVolume.new()
	made.size = size
	made.origin = origin
	made.data = data.duplicate()
	made.kinds = kinds.duplicate()
	return made


func mesh_chunk(chunk: Vector3i) -> Dictionary:
	var low: Vector3i = chunk * CHUNK
	var high: Vector3i = (low + Vector3i.ONE * CHUNK).min(size - Vector3i.ONE)
	var from: Vector3i = (low - Vector3i.ONE).max(Vector3i.ZERO)
	var span: Vector3i = high - from
	var points := PackedVector3Array()
	var gradients := PackedVector3Array()
	var materials := PackedColorArray()
	var lookup := PackedInt32Array()
	lookup.resize(span.x * span.y * span.z)
	lookup.fill(-1)
	var sx: int = size.x
	var layer: int = size.x * size.z
	var faces := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for y: int in range(from.y, high.y):
		for z: int in range(from.z, high.z):
			var base: int = from.x + sx * (z + size.z * y)
			var a: int = data[base]
			var b: int = data[base + sx]
			var c: int = data[base + layer]
			var d: int = data[base + layer + sx]
			var left: int = int(a >= SOLID) + int(b >= SOLID) + int(c >= SOLID) + int(d >= SOLID)
			var slot: int = span.x * ((z - from.z) + span.z * (y - from.y))
			for x: int in range(from.x, high.x):
				base += 1
				var e: int = data[base]
				var f: int = data[base + sx]
				var g: int = data[base + layer]
				var h: int = data[base + layer + sx]
				var right: int = int(e >= SOLID) + int(f >= SOLID) + int(g >= SOLID) + int(h >= SOLID)
				var count: int = left + right
				if count != 0 and count != 8:
					var sum := Vector3.ZERO
					var hits: int = 0
					if (a >= SOLID) != (e >= SOLID):
						sum += Vector3(float(SOLID - a) / (e - a), 0, 0)
						hits += 1
					if (b >= SOLID) != (f >= SOLID):
						sum += Vector3(float(SOLID - b) / (f - b), 0, 1)
						hits += 1
					if (c >= SOLID) != (g >= SOLID):
						sum += Vector3(float(SOLID - c) / (g - c), 1, 0)
						hits += 1
					if (d >= SOLID) != (h >= SOLID):
						sum += Vector3(float(SOLID - d) / (h - d), 1, 1)
						hits += 1
					if (a >= SOLID) != (b >= SOLID):
						sum += Vector3(0, 0, float(SOLID - a) / (b - a))
						hits += 1
					if (c >= SOLID) != (d >= SOLID):
						sum += Vector3(0, 1, float(SOLID - c) / (d - c))
						hits += 1
					if (e >= SOLID) != (f >= SOLID):
						sum += Vector3(1, 0, float(SOLID - e) / (f - e))
						hits += 1
					if (g >= SOLID) != (h >= SOLID):
						sum += Vector3(1, 1, float(SOLID - g) / (h - g))
						hits += 1
					if (a >= SOLID) != (c >= SOLID):
						sum += Vector3(0, float(SOLID - a) / (c - a), 0)
						hits += 1
					if (b >= SOLID) != (d >= SOLID):
						sum += Vector3(0, float(SOLID - b) / (d - b), 1)
						hits += 1
					if (e >= SOLID) != (g >= SOLID):
						sum += Vector3(1, float(SOLID - e) / (g - e), 0)
						hits += 1
					if (f >= SOLID) != (h >= SOLID):
						sum += Vector3(1, float(SOLID - f) / (h - f), 1)
						hits += 1
					lookup[slot] = points.size()
					var point := origin + Vector3(x, y, z) + sum / hits
					points.append(point)
					var gradient := Vector3(
						a + b + c + d - e - f - g - h,
						a + b + e + f - c - d - g - h,
						a + c + e + g - b - d - f - h
					).normalized()
					if absf(gradient.y) < 0.97:
						var broad := Vector3(
							density(point + Vector3.LEFT) - density(point + Vector3.RIGHT),
							density(point + Vector3.DOWN) - density(point + Vector3.UP),
							density(point + Vector3.FORWARD) - density(point + Vector3.BACK)
						)
						if broad.dot(gradient) > 0.0:
							gradient = gradient.lerp(broad.normalized(), 1.0 - smoothstep(0.68, 0.97, absf(gradient.y))).normalized()
					gradients.append(gradient)
					var blend := Color(0, 0, 0, 0)
					for sample: int in [base - 1, base, base - 1 + sx, base + sx, base - 1 + layer, base + layer, base - 1 + layer + sx, base + layer + sx]:
						if data[sample] >= SOLID:
							blend[kinds[sample]] += 1.0
					materials.append(blend / float(count))
					if x >= low.x and y >= low.y and z >= low.z:
						var here: bool = a >= SOLID
						if here != (e >= SOLID) and y > from.y and z > from.z:
							_quad(points, lookup, slot, slot - span.x, slot - span.x - span.x * span.z, slot - span.x * span.z, here, gradients, materials, faces, normals, colors)
						if here != (c >= SOLID) and x > from.x and z > from.z:
							_quad(points, lookup, slot, slot - 1, slot - 1 - span.x, slot - span.x, here, gradients, materials, faces, normals, colors)
						if here != (b >= SOLID) and x > from.x and y > from.y:
							_quad(points, lookup, slot, slot - span.x * span.z, slot - 1 - span.x * span.z, slot - 1, here, gradients, materials, faces, normals, colors)
				a = e
				b = f
				c = g
				d = h
				left = right
				slot += 1
	return {"faces": faces, "normals": normals, "colors": colors}


func _quad(points: PackedVector3Array, lookup: PackedInt32Array, i: int, j: int, k: int, l: int, forward: bool, gradients: PackedVector3Array, materials: PackedColorArray, faces: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> void:
	if lookup[i] < 0 or lookup[j] < 0 or lookup[k] < 0 or lookup[l] < 0:
		return
	var p: int = lookup[i]
	var q: int = lookup[j if forward else l]
	var r: int = lookup[k]
	var s: int = lookup[l if forward else j]
	for corner: Array in [[p, q, r], [p, r, s]]:
		var normal: Vector3 = (points[corner[2]] - points[p]).cross(points[corner[1]] - points[p])
		if normal.length_squared() < 0.0000001:
			continue
		for point: int in corner:
			faces.append(points[point])
			normals.append(gradients[point] if gradients[point] != Vector3.ZERO else normal.normalized())
			colors.append(materials[point])


func export_state() -> Dictionary:
	return {
		"size": [size.x, size.y, size.z],
		"origin": [origin.x, origin.y, origin.z],
		"data": Marshalls.raw_to_base64(data.compress(FileAccess.COMPRESSION_ZSTD)),
		"kinds": Marshalls.raw_to_base64(kinds.compress(FileAccess.COMPRESSION_ZSTD)),
	}


func pack() -> Dictionary:
	return pack_grid({"size": size, "origin": origin, "data": data, "kinds": kinds})


static func unpack(packed: Dictionary) -> LabVolume:
	var grid: Dictionary = open_grid(packed)
	var made := LabVolume.new()
	made.size = grid["size"]
	made.origin = grid["origin"]
	made.data = grid["data"]
	made.kinds = grid["kinds"]
	return made


static func pack_grid(grid: Dictionary) -> Dictionary:
	var packed: Dictionary = grid.duplicate()
	packed["raw"] = (grid["data"] as PackedByteArray).size()
	for key: String in ["data", "kinds"]:
		packed[key] = (grid[key] as PackedByteArray).compress(FileAccess.COMPRESSION_ZSTD)
	return packed


static func open_grid(packed: Dictionary) -> Dictionary:
	var grid: Dictionary = packed.duplicate()
	for key: String in ["data", "kinds"]:
		grid[key] = (packed[key] as PackedByteArray).decompress(int(packed["raw"]), FileAccess.COMPRESSION_ZSTD)
	return grid


static func from_state(state: Dictionary) -> LabVolume:
	var s: Array = state["size"]
	var o: Array = state["origin"]
	var made: LabVolume = blank(Vector3i(int(s[0]), int(s[1]), int(s[2])), Vector3(o[0], o[1], o[2]))
	var count: int = made.data.size()
	made.data = Marshalls.base64_to_raw(state["data"]).decompress(count, FileAccess.COMPRESSION_ZSTD)
	made.kinds = Marshalls.base64_to_raw(state["kinds"]).decompress(count, FileAccess.COMPRESSION_ZSTD)
	return made
