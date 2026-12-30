extends Persona

const DECKS: Dictionary = {"home": Vector3(52.8, 2.0, 5.0), "wetland": Vector3(329.8, -6.0, -234.3), "forest": Vector3(-364.4, 19.2, -140.3)}
const ROCKS: Array[String] = ["home_rocks", "home_ground", "boulders", "arch"]


func _initialize() -> void:
	title = "TEST_PIERCE"
	limit_ms = 110000
	run.call_deferred()


func run() -> void:
	wipe("user://test_pierce.json")
	await open("user://test_pierce.json")
	_solid()
	_plants()
	await _walls()
	for key: String in DECKS:
		await _deck(key, DECKS[key])
	wipe("user://test_pierce.json")
	finish()


func _key(at: Vector3) -> Vector3i:
	return Vector3i((at * 50.0).round())


func _solid() -> void:
	var have: Dictionary[Vector3i, bool] = {}
	for shape: CollisionShape3D in scene.world.get_node("solid_home").find_children("*", "CollisionShape3D", true, false):
		var faces: PackedVector3Array = (shape.shape as ConcavePolygonShape3D).get_faces()
		for i: int in range(0, faces.size(), 3):
			have[_key(shape.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0))] = true
	for name_of: String in ROCKS:
		var total: int = 0
		var met: int = 0
		for piece: MeshInstance3D in scene.world.get_node(name_of).find_children("*", "MeshInstance3D", true, false):
			var faces: PackedVector3Array = piece.mesh.get_faces()
			for i: int in range(0, faces.size(), 3):
				total += 1
				if have.has(_key(piece.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0))):
					met += 1
		check(name_of + " collision follows the model", float(met) / maxf(total, 1.0) > 0.9, "%d/%d" % [met, total])


func _plants() -> void:
	var skip: Array[RID] = [player.get_rid()]
	for body: Node in scene.scenery.flora.find_children("*", "StaticBody3D", true, false):
		skip.append((body as StaticBody3D).get_rid())
	var buried: Array = []
	for sector: Grove.Sector in scene.scenery.flora.grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if crop.kind in ["lily", "log", "snowlog", "vine"]:
				continue
			for row: Array in crop.spots:
				var at := Vector3(row[0], row[1], row[2])
				var above: Dictionary = _ray(at + Vector3.UP * 34.0, at + Vector3.DOWN, skip)
				if not above.is_empty() and (above["position"] as Vector3).y > at.y + 0.5 and _ray(at + Vector3.UP * 0.2, at + Vector3.UP * 34.0, skip).is_empty():
					buried.append([crop.kind, at])
	check("plants are not buried in rock", buried.size() <= 5, [buried.size(), buried.slice(0, 5)])


func _ray(from: Vector3, to: Vector3, skip: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, skip)
	query.hit_back_faces = false
	return scene.get_world_3d().direct_space_state.intersect_ray(query)


func _walls() -> void:
	for row: Array in [[Vector3(-38.53, 5.0, -31.04), Vector3(0.33, 0.0, -0.94), 3.0], [Vector3(26.77, 2.3, -52.96), Vector3(-0.9, 0.0, 0.44), 3.0]]:
		var way: Vector3 = (row[1] as Vector3).normalized()
		await put(row[0])
		key_down(KEY_W, true)
		for i: int in 110:
			scene.follow.yaw = atan2(-way.x, -way.z)
			await physics_frame
		key_down(KEY_W, false)
		check("cliff stops the traveler", player.global_position.distance_to(row[0]) < float(row[2]), player.global_position)
		await steps(10)


func _deck(key: String, at: Vector3) -> void:
	await put(at + Vector3(4.5, 3.0, 0.0))
	await steps(20)
	var top: float = -INF
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			var hit: Dictionary = ground(at + Vector3(x, 1.0, z))
			if not hit.is_empty():
				top = maxf(top, (hit["position"] as Vector3).y)
	var rows: Array = []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			rows.append({"id": "floor_wood", "x": at.x + x, "y": top - 0.08, "z": at.z + z, "turn": 0, "group": 1})
	var room := AABB(Vector3(at.x - 2.0, top + 0.16, at.z - 2.0), Vector3(4.0, 1.3, 4.0))
	await _calm()
	var before: int = _inside(room)
	build.import_state(rows)
	await _calm()
	check(key + " deck hides plants", _inside(room) == 0, _inside(room))
	build.import_state([])
	await _calm()
	check(key + " plants return", _inside(room) == before, [_inside(room), before])


func _calm() -> void:
	for i: int in 1500:
		await process_frame
		if i > 60 and game.dig.pits.is_idle():
			return


func _inside(room: AABB) -> int:
	var count: int = 0
	for piece: MeshInstance3D in scene.world.find_children("*", "MeshInstance3D", true, false):
		var path: String = str(scene.world.get_path_to(piece))
		if piece.mesh == null or not (path.contains("clutter_near") or path.contains("turf") or path.contains("land_green")) or not (piece.global_transform * piece.mesh.get_aabb()).intersects(room):
			continue
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			if room.has_point(piece.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)):
				count += 1
	return count
