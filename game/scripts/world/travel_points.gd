class_name TravelPoints
extends Node3D

const BODY_RADIUS: float = 0.38
const BODY_HEIGHT: float = 1.7
const BODY_GAP: float = 0.04
const RINGS: int = 6
const RING_STEP: float = 1.4
const RING_POINTS: int = 12
const GENTLE: float = 0.9
const FOOT_REACH: float = 0.5
const FOOT_DROP: float = 0.45
const PIECE_RISE: float = 0.6
const BLOCKED: String = "落點被擋住，挪開附近的建物就能傳送"

var log: DiscoveryLog
var marks: MapMarks


func _ready() -> void:
	marks = MapMarks.new()
	marks.name = "MapMarks"
	marks.log = log
	marks.game = get_parent() as Gameplay
	add_child(marks)


func found_ids() -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in log.places:
		if row["id"] == DiscoveryLog.HOME or log.known(row["id"]):
			ids.append(row["id"])
	return ids


func open_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in found_ids():
		if point_of(id).is_finite():
			ids.append(id)
	return ids


func is_open(id: String) -> bool:
	return id in found_ids() and point_of(id).is_finite()


func title_of(id: String) -> String:
	if id == ShapeIsle.ROOT:
		return ShapeIsle.TITLE
	return str(log.place(id).get("title", id))


func point_of(id: String) -> Vector3:
	var row: Dictionary = log.place(id)
	if row.is_empty():
		return Vector3.INF
	var landing: Vector3 = row["landing"]
	var hit: Dictionary = _ground(landing)
	if not hit.is_empty() and _clear(hit, landing, BuildSystem.PIECE_LAYER):
		return hit["position"]
	for ring: int in range(1, RINGS + 1):
		for step: int in RING_POINTS:
			var way := Vector2.from_angle((step + 0.5 * (ring % 2)) * TAU / RING_POINTS) * ring * RING_STEP
			var spot: Dictionary = _ground(landing + Vector3(way.x, 0.0, way.y))
			if not spot.is_empty() and _gentle(spot) and _clear(spot, landing, BuildSystem.WORLD_LAYER | BuildSystem.PIECE_LAYER):
				return spot["position"]
	return Vector3.INF


func _ground(at: Vector3) -> Dictionary:
	return _ray(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, BuildSystem.WORLD_LAYER))


func _gentle(hit: Dictionary) -> bool:
	if (hit["normal"] as Vector3).y < GENTLE:
		return false
	var at: Vector3 = hit["position"]
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var foot: Vector3 = at + way * FOOT_REACH
		if _ray(foot + Vector3.UP * FOOT_DROP, foot + Vector3.DOWN * FOOT_DROP).is_empty():
			return false
	return true


func _clear(hit: Dictionary, landing: Vector3, mask: int) -> bool:
	var at: Vector3 = hit["position"]
	var body := hit["collider"] as CollisionObject3D
	if body != null and body.collision_layer & BuildSystem.PIECE_LAYER and at.y - landing.y > PIECE_RISE:
		return false
	if WaterBody.find(get_tree(), at) != null:
		return false
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	var lift: float = BODY_RADIUS * (1.0 / maxf((hit["normal"] as Vector3).y, 0.5) - 1.0) + BODY_GAP
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform.origin = at + Vector3.UP * (BODY_HEIGHT * 0.5 + lift)
	query.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
