extends SceneTree

var _failed: int = 0
var _passed: int = 0
var _exact: bool = true
var _bounded: bool = true


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _sum(water: LabWater) -> int:
	var sum: int = 0
	for i: int in water.cells.size():
		var value: int = water.cells[i]
		if value != 0:
			sum += value
			_bounded = _bounded and value > 0 and value <= LabWater.FULL and water.volume.data[i] < LabVolume.SOLID
	return sum + water.pending_spill()


func _settle(water: LabWater, expected: int, limit: int = 4000) -> int:
	for n: int in limit:
		if water.active_count() == 0:
			return n
		water.step()
		if _sum(water) != expected:
			_exact = false
	print("STUCK active ", water.active_count())
	return -1


func _block(size: Vector3i) -> LabVolume:
	var made: LabVolume = LabVolume.blank(size, Vector3.ZERO)
	_paint(made, Vector3i.ONE, size - Vector3i.ONE * 2, 255)
	return made


func _paint(shape: LabVolume, low: Vector3i, high: Vector3i, value: int) -> void:
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			for x: int in range(low.x, high.x + 1):
				shape.data[shape.index_of(Vector3i(x, y, z))] = value


func _water(shape: LabVolume) -> LabWater:
	var made := LabWater.new()
	root.add_child(made)
	made.setup(shape)
	return made


func _box_sum(water: LabWater, low: Vector3i, high: Vector3i) -> int:
	var sum: int = 0
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			for x: int in range(low.x, high.x + 1):
				sum += water.cells[water.volume.index_of(Vector3i(x, y, z))]
	return sum


func _pour_box(water: LabWater, low: Vector3i, high: Vector3i, amount: int) -> int:
	var sum: int = 0
	for y: int in range(low.y, high.y + 1):
		for z: int in range(low.z, high.z + 1):
			for x: int in range(low.x, high.x + 1):
				sum += water.pour(Vector3i(x, y, z), amount)
	return sum


func _run() -> void:
	_test_basins()
	_test_tube()
	_test_squeeze()
	_test_split()
	_test_budget()
	_test_island()
	_check(_exact, "every step keeps every unit")
	_check(_bounded, "cells stay inside 0..FULL and out of solid ground")
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _test_basins() -> void:
	var land: LabVolume = _block(Vector3i(24, 14, 12))
	_paint(land, Vector3i(3, 7, 3), Vector3i(9, 12, 8), 0)
	_paint(land, Vector3i(12, 4, 3), Vector3i(20, 12, 8), 0)
	_paint(land, Vector3i(10, 11, 3), Vector3i(11, 12, 8), 0)
	var water: LabWater = _water(land)
	var put: int = _pour_box(water, Vector3i(3, 7, 3), Vector3i(9, 9, 8), 1000)
	var steps: int = _settle(water, put)
	_check(steps >= 0 and _box_sum(water, Vector3i(3, 7, 3), Vector3i(9, 9, 8)) == put, "a basin holds its water")
	_check(is_equal_approx(water.level_at(Vector3(5, 9, 5)), 9.5) and is_equal_approx(water.depth_at(Vector3(5, 9, 5)), 3.0) and is_nan(water.level_at(Vector3(15, 9, 5))) and water.depth_at(Vector3(15, 9, 5)) == 0.0, "level and depth read true")
	put += _pour_box(water, Vector3i(3, 10, 3), Vector3i(9, 11, 8), 1000)
	steps = _settle(water, put)
	var low_pool: int = _box_sum(water, Vector3i(12, 4, 3), Vector3i(20, 10, 8))
	print("OVERFLOW steps ", steps, " low pool ", low_pool)
	_check(steps >= 0 and low_pool > 30000 and water.pending_spill() == 0, "a full basin overflows into the next")
	_paint(land, Vector3i(10, 7, 5), Vector3i(11, 8, 6), 0)
	water.terrain_changed(Vector3i(10, 7, 5), Vector3i(11, 8, 6))
	steps = _settle(water, put)
	var after: int = _box_sum(water, Vector3i(12, 4, 3), Vector3i(20, 10, 8))
	print("BREACH steps ", steps, " low pool ", after)
	_check(steps >= 0 and after > low_pool + 80000, "a cut bank sends the water to the low pool")
	_paint(land, Vector3i(15, 1, 5), Vector3i(15, 3, 5), 0)
	water.terrain_changed(Vector3i(15, 1, 5), Vector3i(15, 3, 5))
	steps = _settle(water, put)
	print("HOLE steps ", steps, " spill ", water.pending_spill(), " left ", water.total())
	_check(steps >= 0 and water.pending_spill() > put * 0.9, "a hole through the bottom drains the pool")
	var spilled: int = water.pending_spill()
	var got: int = 0
	for drop: Dictionary in water.take_spill():
		got += int(drop["amount"])
	_check(got == spilled and water.pending_spill() == 0 and water.total() + got == put, "spill is handed over once")
	water.free()


func _test_tube() -> void:
	var land: LabVolume = _block(Vector3i(20, 16, 9))
	_paint(land, Vector3i(3, 4, 3), Vector3i(6, 14, 5), 0)
	_paint(land, Vector3i(13, 4, 3), Vector3i(15, 14, 5), 0)
	_paint(land, Vector3i(7, 4, 4), Vector3i(12, 4, 4), 0)
	var water: LabWater = _water(land)
	var put: int = _pour_box(water, Vector3i(3, 4, 3), Vector3i(6, 12, 5), 1000)
	var steps: int = _settle(water, put)
	var left: float = water.level_at(Vector3(4, 9, 4))
	var right: float = water.level_at(Vector3(14, 9, 4))
	print("TUBE steps ", steps, " levels ", left, " ", right)
	_check(steps >= 0 and left > 7.0 and absf(left - right) < 0.05, "joined shafts reach one level")
	var old_size: Vector3i = land.size
	var point := Vector3(4, 9, 4)
	put += water.pour(Vector3i(4, 13, 4), 700)
	land.pad(Vector3i(2, 1, 3), Vector3i(1, 0, 2))
	water.remap(Vector3i(2, 1, 3), old_size)
	_check(water.active_count() > 0 and _sum(water) == put and absf(water.level_at(point) - left) < 0.05, "a grown grid keeps water in place")
	_check(_settle(water, put) >= 0, "water settles after the grid grows")
	water.free()


func _test_squeeze() -> void:
	var land: LabVolume = _block(Vector3i(14, 14, 14))
	_paint(land, Vector3i(3, 4, 3), Vector3i(10, 12, 10), 0)
	var water: LabWater = _water(land)
	var put: int = _pour_box(water, Vector3i(3, 4, 3), Vector3i(10, 6, 10), 1000)
	_settle(water, put)
	var before: float = water.level_at(Vector3(4, 7, 4))
	var packed: Dictionary = land.fill(Vector3(7, 5, 7), 2.2, LabVolume.SOIL)
	water.terrain_changed(packed["low"], packed["high"])
	_check(_sum(water) == put and water.pending_spill() == 0, "filling pushes water aside")
	var steps: int = _settle(water, put)
	print("SQUEEZE steps ", steps, " level ", before, " to ", water.level_at(Vector3(4, 7, 4)))
	_check(steps >= 0 and water.level_at(Vector3(4, 7, 4)) > before + 0.2, "displaced water raises the pool")
	_paint(land, Vector3i.ONE, land.size - Vector3i.ONE * 2, 255)
	water.terrain_changed(Vector3i.ONE, land.size - Vector3i.ONE * 2)
	_check(water.total() == 0 and water.pending_spill() == put, "water with no room becomes spill")
	water.free()


func _test_split() -> void:
	var land: LabVolume = _block(Vector3i(30, 12, 12))
	_paint(land, Vector3i(3, 5, 3), Vector3i(25, 10, 8), 0)
	_paint(land, Vector3i(13, 5, 3), Vector3i(15, 9, 8), 255)
	var water: LabWater = _water(land)
	var put: int = _pour_box(water, Vector3i(3, 5, 3), Vector3i(12, 7, 8), 1000)
	put += _pour_box(water, Vector3i(16, 5, 3), Vector3i(25, 6, 8), 1000)
	_settle(water, put)
	_paint(land, Vector3i(14, 1, 1), Vector3i(14, 10, 10), 0)
	var parts: Array[PackedInt32Array] = land.components()
	_check(parts.size() == 2, "the cut makes two pieces")
	var whole: LabVolume = land.copy()
	var made: Dictionary = land.take_part(parts[1])
	var child: LabWater = _water(made["volume"])
	water.move_part(child, made["low"], made["cells"])
	print("SPLIT mother ", water.total(), " child ", child.total(), " all ", put)
	_check(_sum(water) + _sum(child) == put and mini(_sum(water), _sum(child)) == 120000, "a split shares the water exactly")
	var mother_part: int = _sum(water)
	_check(_settle(water, mother_part) >= 0 and _settle(child, put - mother_part) >= 0, "both pieces settle")
	_check(water.pending_spill() == 0 and child.pending_spill() == 0, "each pool stays on its own ground")
	land.put_back(child.volume)
	water.take_part_back(child, made["low"])
	_check(land.data == whole.data and _sum(water) == put and _sum(child) == 0, "joining returns every unit")
	_check(_settle(water, put) >= 0, "joined water settles")
	child.free()
	water.free()


func _test_budget() -> void:
	var land: LabVolume = _block(Vector3i(20, 14, 20))
	_paint(land, Vector3i(3, 3, 3), Vector3i(16, 12, 16), 0)
	var water: LabWater = _water(land)
	water.cell_budget = 40
	water.probe_budget = 25
	var put: int = _pour_box(water, Vector3i(3, 6, 3), Vector3i(8, 10, 8), 1000)
	var most: int = 0
	for n: int in 300:
		water.step()
		most = maxi(most, water.last_processed)
		_exact = _exact and _sum(water) == put
	_check(most <= 40 and _sum(water) == put, "a small budget delays water without losing it")
	var steps: int = _settle(water, put, 30000)
	print("BUDGET 40 steps ", steps)
	_check(steps >= 0, "a small budget still settles")
	water.free()


func _test_island() -> void:
	var land: LabVolume = LabVolume.island(7, 24.0, 12.0, 3.0, Vector4(0, 0, 11, 5))
	var water: LabWater = _water(land)
	water.draw_every_ms = 0.0
	var bottom: float = land.top_at(Vector3.ZERO)
	var source: Vector3i = land.to_cell(Vector3(3, bottom + 6.0, 2))
	var times := PackedFloat64Array()
	var draws := PackedFloat64Array()
	var put: int = 0
	var most: int = 0
	var busiest: int = 0
	for n: int in 900:
		if n < 500:
			for x: int in 2:
				put += water.pour(source + Vector3i(x, 0, 0), 1000)
		water.step()
		times.append(water.last_step_ms)
		most = maxi(most, water.active_count())
		busiest = maxi(busiest, water.last_processed)
		if n % 10 == 0:
			_exact = _exact and _sum(water) == put
			water._drawn_at = -1
			water.redraw()
			draws.append(water.last_draw_ms)
	print("ISLAND grid ", land.size, " cells ", land.data.size(), " poured ", put, " spill ", water.pending_spill(), " level ", water.level_at(Vector3(0, bottom, 0)), " depth ", water.depth_at(Vector3(0, bottom, 0)))
	print("ACTIVE most ", most, " processed most ", busiest, " wet ", water._wet.size())
	_report("STEP", times)
	_report("REDRAW", draws)
	print("TRIANGLES ", water.triangle_count(), " vertices ", water._points.size(), " memory ", water.memory_bytes())
	var calm := PackedFloat64Array()
	while water.active_count() > 0 and calm.size() < 4000:
		water.step()
		calm.append(water.last_step_ms)
		if calm.size() % 10 == 0:
			_exact = _exact and _sum(water) == put
	_report("CALMING", calm)
	var steps: int = calm.size() if water.active_count() == 0 else -1
	print("REST after ", steps, " active ", water.active_count())
	_check(steps >= 0 and water.active_count() == 0 and water.total() > 100000, "an island lake comes to rest")
	water._drawn_at = -1
	water.redraw()
	water.last_draw_ms = -1.0
	water._drawn_at = -1
	water.redraw()
	_check(water.last_draw_ms < 0.0 and water.triangle_count() > 0, "a still lake is not drawn again")
	var text: String = JSON.stringify(water.export_state())
	print("SAVE bytes ", text.length(), " raw ", water.cells.size() * 4)
	var again := LabWater.new()
	again.import_state(JSON.parse_string(text))
	root.add_child(again)
	again.setup(land)
	_check(again.cells == water.cells and again.pending_spill() == water.pending_spill(), "water survives saving")
	_check(_settle(again, put) >= 0 and again.cells == water.cells, "a loaded still lake stays still")
	again.free()
	var from: int = Time.get_ticks_usec()
	var kept: int = water.total()
	var spilled: int = water.pending_spill()
	var peak := PackedFloat64Array()
	for drop: int in range(ceili(bottom) + 1, -16, -2):
		var dug: Dictionary = land.carve(Vector3(0, drop, 0), 2.0)
		water.terrain_changed(dug["low"], dug["high"])
	print("DIG ms ", (Time.get_ticks_usec() - from) / 1000.0)
	for n: int in 1500:
		if water.active_count() == 0:
			break
		water.step()
		peak.append(water.last_step_ms)
		if n % 10 == 0:
			_exact = _exact and _sum(water) == put
	_report("DRAIN", peak)
	print("DRAINED ", water.pending_spill() - spilled, " of ", kept, " active ", water.active_count())
	_check(water.pending_spill() - spilled > kept * 0.7 and _sum(water) == put, "a hole through the island empties the lake")
	water.free()


func _report(what: String, times: PackedFloat64Array) -> void:
	var sorted: PackedFloat64Array = times.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted:
		sum += value
	print("MS ", what, " count ", sorted.size(), " average ", snappedf(sum / sorted.size(), 0.001), " p95 ", sorted[int(sorted.size() * 0.95)], " max ", sorted[sorted.size() - 1])
