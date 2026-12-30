class_name FloraCover
extends Node

const CELL: float = 4.0
const REACH: float = 1.0
const PIT_EDGE: float = 0.3


class Plant:
	var patch: Flora.Patch
	var sector: Grove.Sector
	var crop: Grove.Crop
	var index: int = 0
	var foot: Vector3
	var tall: float = 0.0
	var wide: float = 0.0
	var holds: int = 0


var _build: BuildSystem
var _flora: Flora
var _pits: DigPits
var _cells: Dictionary[Vector2i, Array] = {}
var _boxes: Dictionary[AABB, Array] = {}
var _holes: Dictionary[Vector4, Array] = {}
var _meadow: MeadowGrass
var _due: bool = true


func setup(build: BuildSystem, flora: Flora, pits: DigPits, meadow: MeadowGrass = null) -> void:
	_meadow = meadow
	_pits = pits
	_build = build
	_flora = flora
	_build.laid.connect(mark)
	if _pits != null:
		_pits.settled.connect(mark)


func mark() -> void:
	_due = true


func hidden() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for cell: Array in _cells.values():
		for plant: Plant in cell:
			if plant.holds > 0:
				found.append(plant.foot)
	return found


func touching(box: AABB) -> Array[Plant]:
	var found: Array[Plant] = []
	var area: AABB = box.grow(REACH)
	for x: int in range(floori(area.position.x / CELL), floori(area.end.x / CELL) + 1):
		for z: int in range(floori(area.position.z / CELL), floori(area.end.z / CELL) + 1):
			for plant: Plant in _cells.get(Vector2i(x, z), []):
				if plant.foot.y > box.end.y or plant.foot.y + plant.tall < box.position.y:
					continue
				var near: Vector3 = plant.foot.clamp(box.position, box.end)
				if Vector2(plant.foot.x - near.x, plant.foot.z - near.z).length() < plant.wide:
					found.append(plant)
	return found


func _process(_delta: float) -> void:
	if not _due or not is_instance_valid(_build) or not is_instance_valid(_flora) or _flora.patches.is_empty():
		return
	_due = false
	if _cells.is_empty():
		_survey()
	refresh()


func refresh() -> void:
	var standing: Dictionary[AABB, bool] = {}
	var boxes: Array[AABB] = _build.boxes()
	for box: AABB in boxes:
		standing[box] = true
	if is_instance_valid(_pits) and (standing.size() != _boxes.size() or not _boxes.has_all(standing.keys())):
		_pits.cover(boxes)
	if is_instance_valid(_meadow):
		_meadow.shelter(boxes, _pits.pits if is_instance_valid(_pits) else [] as Array[Dictionary])
	for box: AABB in standing:
		if _boxes.has(box):
			continue
		_boxes[box] = touching(box)
		_hold(_boxes[box])
	for box: AABB in _boxes.keys():
		if standing.has(box):
			continue
		_release(_boxes[box])
		_boxes.erase(box)
	var open: Dictionary[Vector4, bool] = {}
	for pit: Dictionary in _pits.pits if is_instance_valid(_pits) else [] as Array[Dictionary]:
		var level: int = pit["level"]
		var at: Vector3 = pit["at"]
		var key := Vector4(at.x, at.y, at.z, level)
		if level <= 0:
			continue
		open[key] = true
		if not _holes.has(key):
			_holes[key] = _in_pit(pit)
			_hold(_holes[key])
	for key: Vector4 in _holes.keys():
		if not open.has(key):
			_release(_holes[key])
			_holes.erase(key)


func _hold(plants: Array) -> void:
	for plant: Plant in plants:
		plant.holds += 1
		if plant.holds == 1:
			_show(plant, false)


func _release(plants: Array) -> void:
	for plant: Plant in plants:
		plant.holds -= 1
		if plant.holds == 0:
			_show(plant, true)


func _in_pit(pit: Dictionary) -> Array[Plant]:
	var found: Array[Plant] = []
	var alone: Array[Dictionary] = [pit]
	var shape := DigShape.new(alone)
	var at: Vector3 = pit["at"]
	var reach: float = DigShape.reach(int(pit["level"])) + PIT_EDGE
	for x: int in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z: int in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			for plant: Plant in _cells.get(Vector2i(x, z), []):
				if plant.crop != null and shape.inside(plant.foot, PIT_EDGE):
					found.append(plant)
	return found


func _show(plant: Plant, seen: bool) -> void:
	if plant.crop != null:
		if seen:
			plant.crop.trod.erase(plant.index)
		else:
			plant.crop.trod[plant.index] = true
		plant.sector.eye = Vector3.INF
		return
	var row: Array = plant.patch.rows[plant.index]
	plant.patch.crowd.set_instance_custom_data(plant.index, Color(row[6], row[7], row[8], float(row[5]) if seen else 0.0))
	_flora.show_shade(row[0], row[2], seen)


func _survey() -> void:
	for patch: Flora.Patch in _flora.patches:
		if Flora.SOLIDS.has(patch.kind):
			continue
		for i: int in patch.rows.size():
			var plant: Plant = _plant(patch.rows[i], _flora.book[patch.kind])
			plant.patch = patch
			plant.index = i
	for sector: Grove.Sector in _flora.grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if crop.group == "tree" or Grove.TRUNKS.has(crop.kind) or crop.kind == "vine":
				continue
			var look: Dictionary = _flora.grove.book.get(crop.kind, _flora.book.get(crop.kind, {}))
			if look.is_empty():
				continue
			for i: int in crop.spots.size():
				var plant: Plant = _plant(crop.spots[i], look)
				plant.sector = sector
				plant.crop = crop
				plant.index = i


func _plant(row: Array, look: Dictionary) -> Plant:
	var plant := Plant.new()
	plant.foot = Vector3(row[0], row[1], row[2])
	plant.tall = float(look["height"]) * float(row[4])
	plant.wide = clampf(float(look["radius"]) * float(row[4]) * 0.66, 0.15, REACH)
	var cell := Vector2i(floori(plant.foot.x / CELL), floori(plant.foot.z / CELL))
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(plant)
	return plant
