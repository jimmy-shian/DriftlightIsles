class_name PondWater
extends WaterBody

const CELL: float = 0.5
const PROBE_DEPTH: float = 8.0
const SEAM: float = 0.02

var _cells: Dictionary = {}


func add_triangle(a: Vector2, b: Vector2, c: Vector2) -> void:
	var low := a.min(b).min(c)
	var high := a.max(b).max(c)
	for x: int in range(floori(low.x / CELL), ceili(high.x / CELL) + 1):
		for z: int in range(floori(low.y / CELL), ceili(high.y / CELL) + 1):
			var spot := Vector2(x, z) * CELL
			if Geometry2D.point_is_inside_triangle(spot, a, b, c) or _on_seam(spot, a, b) or _on_seam(spot, b, c) or _on_seam(spot, c, a):
				_cells[Vector2i(x, z)] = true


func _on_seam(spot: Vector2, a: Vector2, b: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(spot, a, b).distance_squared_to(spot) < SEAM * SEAM


func over_water(point: Vector3) -> bool:
	return _cells.has(Vector2i(roundi(point.x / CELL), roundi(point.z / CELL)))


func covers(point: Vector3) -> bool:
	return point.y > surface_y() - PROBE_DEPTH and point.y < surface_y() + 1.5 and over_water(point)


func depth_at(point: Vector3) -> float:
	var from := Vector3(point.x, surface_y() + 0.05, point.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * PROBE_DEPTH, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return PROBE_DEPTH
	return maxf(surface_y() - (hit["position"] as Vector3).y, 0.0)
