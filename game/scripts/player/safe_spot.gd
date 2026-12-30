class_name SafeSpot
extends RefCounted

const RINGS: Array[float] = [0.0, 1.0, 1.8, 2.6, 3.6, 4.8, 6.2, 8.0, 10.0]
const TURNS: int = 12
const LEVEL: float = 1.6
const SKY: float = 7.0
const FLAT: float = 0.85
const LIFT: float = 0.06
const CLIMB: float = 80.0


static func find(player: Player, at: Vector3) -> Vector3:
	for ring: float in RINGS:
		for i: int in (1 if ring == 0.0 else TURNS):
			var turn: float = i * TAU / TURNS + ring
			var spot: Vector3 = _stand(player, at + Vector3(cos(turn), 0.0, sin(turn)) * ring, at.y)
			if spot.is_finite():
				return spot
	return Vector3.INF


static func above(player: Player, at: Vector3) -> Vector3:
	var best: Vector3 = at + Vector3.UP * CLIMB
	var height: float = 1.5
	while height < CLIMB:
		var spot: Vector3 = at + Vector3.UP * height
		if is_clear(player, spot) and is_clear(player, spot + Vector3.UP * 1.6) and _open_sky(player, spot):
			return spot
		height += 0.5
	return best


static func is_clear(player: Player, at: Vector3) -> bool:
	for child: Node in player.get_children():
		var body := child as CollisionShape3D
		if body == null or body.disabled or body.shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body.shape
		query.transform = Transform3D(player.global_basis, at) * body.transform
		query.collision_mask = player.collision_mask
		query.exclude = [player.get_rid()]
		if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return false
	return true


static func _open_sky(player: Player, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * CLIMB, at + Vector3.UP, player.collision_mask, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _stand(player: Player, over: Vector3, level: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(over.x, level + SKY, over.z), Vector3(over.x, level - LEVEL, over.z), player.collision_mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < FLAT:
		return Vector3.INF
	var spot: Vector3 = (hit["position"] as Vector3) + Vector3.UP * LIFT
	if spot.y > level + LEVEL or not is_clear(player, spot) or WaterBody.find(player.get_tree(), spot) != null:
		return Vector3.INF
	return spot
