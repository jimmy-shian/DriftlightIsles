class_name LabPool
extends WaterBody

const REFRESH: float = 0.75
const FISH_DEPTH: float = 1.6
const FISH_LEAST: int = 40
const FISH_COUNT: int = 7

var land: LabIsland
var deepest: Vector3 = Vector3.INF
var school: FishSchool

var _wait: float = 0.0
var _count: int = 0


func _init() -> void:
	built = false


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	refresh()


func refresh() -> void:
	var best: float = 0.0
	deepest = Vector3.INF
	_count = 0
	for index: int in land.water.tops():
		var at: Vector3 = land.volume.to_point(land.volume.cell_of(index))
		_count += 1
		var deep: float = land.water.depth_at(at)
		if deep > best:
			best = deep
			deepest = Vector3(at.x, land.water.level_at(at), at.z)
	depth = best
	_keep_fish()


func _keep_fish() -> void:
	var wanted: bool = depth >= FISH_DEPTH and _count >= FISH_LEAST
	if not wanted:
		if school != null:
			school.queue_free()
			school = null
		return
	if school == null:
		school = FishSchool.new()
		school.belly = 0.5
		school.count = FISH_COUNT
	school.reach = clampf(sqrt(_count / PI) * 0.4, 1.0, 6.0)
	school.position = deepest + Vector3.DOWN * depth * 0.5
	if school.get_parent() == null:
		add_child(school)


func _local(point: Vector3) -> Vector3:
	return land.to_island(point)


func _reaches(local: Vector3, more: float = 2.0) -> bool:
	return local.distance_squared_to(land.middle) < (land.reach + more) * (land.reach + more)


func surface_y() -> float:
	return land.to_scene(deepest).y if deepest.is_finite() else land.position.y


func level_at(point: Vector3) -> float:
	var level: float = land.water.level_at(_local(point))
	return land.position.y + level if is_finite(level) else surface_y()


func covers(point: Vector3) -> bool:
	var local: Vector3 = _local(point)
	if not _reaches(local):
		return false
	var level: float = land.water.level_at(local)
	return is_finite(level) and local.y < level + 1.5 and local.y > level - land.water.depth_at(local) - 1.0


func depth_at(point: Vector3) -> float:
	return land.water.depth_at(_local(point))


func flow_at(_point: Vector3) -> Vector3:
	return Vector3.ZERO


func open_water(at: Vector3, reach: float, spacing: float) -> Array:
	var rows: Array = []
	var local: Vector3 = _local(at)
	if not _reaches(local, reach):
		return rows
	var span: int = ceili(reach / spacing)
	var home := Vector2i((Vector2(local.x, local.z) / spacing).round())
	for x: int in range(-span, span + 1):
		for z: int in range(-span, span + 1):
			var spot := Vector3((home.x + x) * spacing, local.y, (home.y + z) * spacing)
			if Vector2(spot.x - local.x, spot.z - local.z).length() > reach:
				continue
			var level: float = land.water.level_at(spot)
			if is_finite(level) and absf(level - local.y) < 3.5 and land.water.depth_at(spot) > 0.4:
				rows.append([land.to_scene(Vector3(spot.x, level, spot.z)), "pond"])
	return rows
