extends WaterBody

## 露天窪地以降雨集水、緩慢滲乾。以實際坑面近似水量，不建立第二份碰撞。
const RAIN_RATE: float = 0.008
const SEEP_RATE: float = 0.0016
const BIN: float = 0.02
const DRY: float = 0.00001


class Bed:
	var members: Array[Dictionary] = []
	var shape: DigShape
	var points := PackedVector3Array()
	var volumes := PackedFloat64Array()
	var low: float = INF
	var area: float = 0.0
	var center: Vector3
	var reach: float


	func collect(ground: Array[DigPlate]) -> void:
		shape = DigShape.new(members)
		var bounds := AABB(members[0]["at"], Vector3.ZERO)
		var spill: float = INF
		for pit: Dictionary in members:
			bounds = bounds.expand(pit["at"])
			spill = minf(spill, pit["at"].y)
		center = bounds.get_center()
		reach = bounds.size.length() * 0.5 + DigShape.reach(DigShape.TOP_LEVEL)
		for plate: DigPlate in ground:
			if plate.box.grow(reach).has_point(center):
				spill = minf(spill, plate.collect_bed(shape, center, reach, points))
		for point: Vector3 in points:
			low = minf(low, point.y)
		if spill - low < BIN:
			return
		# 三角形投影面積分給三頂點，按高度積分，雨天免逐幀重算網格。
		var count: int = floori((spill - low) / BIN)
		var areas := PackedFloat64Array()
		areas.resize(count + 1)
		for i: int in range(0, points.size(), 3):
			var a: Vector3 = points[i]
			var projected: float = absf((points[i + 1] - a).cross(points[i + 2] - a).y) * 0.5
			area += projected
			for j: int in range(i, i + 3):
				areas[clampi(roundi((points[j].y - low) / BIN), 0, count)] += projected / 3.0
		volumes.append(0.0)
		var cross_section: float = 0.0
		for i: int in count:
			cross_section += areas[i]
			volumes.append(volumes[i] + cross_section * BIN)


	func height_for(volume: float) -> float:
		var index: int = clampi(volumes.bsearch(volume), 1, volumes.size() - 1)
		var t: float = inverse_lerp(volumes[index - 1], volumes[index], volume)
		return low + (float(index - 1) + t) * BIN


var bed: Bed
var volume: float = 0.0
var _surface: MeshInstance3D
var _paint: ShaderMaterial
var _exposed: float = 0.0
var _check_sky: float = 0.0


func _init() -> void:
	built = false


func configure(profile: Bed, paint: ShaderMaterial) -> void:
	bed = profile
	_paint = paint
	radius = bed.reach
	global_position = bed.center
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var stored: float = 0.0
	for pit: Dictionary in bed.members:
		stored += float(pit.get("water", 0.0))
	_store(stored)


func advance(seconds: float, raining: bool) -> bool:
	if not raining and volume <= DRY:
		_check_sky = 0.0
		return false
	_check_sky -= seconds
	if raining and _check_sky <= 0.0:
		_check_sky = 2.0
		_exposed = 0.0
		for pit: Dictionary in bed.members:
			var at: Vector3 = pit["at"]
			var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.UP * 25.0, 5)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				_exposed += 1.0 / bed.members.size()
	var rate: float = RAIN_RATE * _exposed if raining and _exposed > 0.0 else -SEEP_RATE
	var before: float = volume
	_store(volume + rate * seconds * bed.area)
	return before != volume


func _store(amount: float) -> void:
	if bed.volumes.is_empty():
		volume = 0.0
		share_out()
		visible = false
		if is_in_group(GROUP):
			remove_from_group(GROUP)
		return
	volume = clampf(amount, 0.0, bed.volumes[-1])
	if volume <= DRY:
		volume = 0.0
	else:
		global_position.y = bed.height_for(volume)
	share_out()
	visible = volume > 0.0
	if not visible:
		if is_in_group(GROUP):
			remove_from_group(GROUP)
		return
	if not is_in_group(GROUP):
		add_to_group(GROUP)
	depth = global_position.y - bed.low
	if _surface == null:
		_make_surface()


func share_out() -> void:
	var open: Array[Dictionary] = []
	for pit: Dictionary in bed.members:
		if int(pit["level"]) > 0:
			open.append(pit)
	var shares := PackedFloat64Array()
	var whole: float = 0.0
	for pit: Dictionary in open:
		var level: int = int(pit["level"])
		var deep: float = maxf(surface_y() - ((pit["at"] as Vector3).y - DigShape.DEPTHS[level]), 0.0)
		shares.append(DigShape.RADII[level] * DigShape.RADII[level] * deep)
		whole += shares[-1]
	for i: int in open.size():
		open[i]["water"] = volume * (shares[i] / whole if whole > 0.0 else 1.0 / open.size())


func _make_surface() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fract_offset := fposmod(bed.center.x * 0.37 + bed.center.z * 0.61, 1.0)
	for point: Vector3 in bed.points:
		tool.set_uv(Vector2(point.y, fract_offset))
		tool.add_vertex(Vector3(point.x - bed.center.x, 0.0, point.z - bed.center.z))
	_surface = MeshInstance3D.new()
	_surface.mesh = tool.commit()
	_surface.material_override = _paint
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.visibility_range_end = 110.0
	add_child(_surface)


func covers(point: Vector3) -> bool:
	if volume <= 0.0 or point.y < bed.low - 0.3 or point.y > surface_y() + 1.5:
		return false
	if Vector2(point.x - global_position.x, point.z - global_position.z).length_squared() > radius * radius:
		return false
	return bed.shape.inside(Vector3(point.x, bed.center.y, point.z)) and depth_at(point) > 0.005


func depth_at(point: Vector3) -> float:
	var start := Vector3(point.x, surface_y() + 0.05, point.z)
	var end := Vector3(point.x, bed.low - 0.25, point.z)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, 1))
	return 0.0 if hit.is_empty() else maxf(surface_y() - (hit["position"] as Vector3).y, 0.0)
