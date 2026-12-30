extends SceneTree

const LEAST: Dictionary = {"home": 6, "forest": 5, "wetland": 3, "windland": 3, "caveland": 4, "coldland": 3}
const LYING: Array[String] = ["vine", "reed", "lily"]
const FOOT: float = 0.38

var _failures: int = 0
var _world: IslandWorld
var _flora: Flora
var _grove: Grove


func _initialize() -> void:
	_run()


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	_world = IslandWorld.new()
	stage.add_child(_world)
	_flora = Flora.new()
	stage.add_child(_flora)
	for i: int in 10:
		await physics_frame
	_grove = _flora.grove
	_kinds()
	_ground()
	_open()
	_trunks()
	_routes()
	_levels()
	print("TEST_GROVE ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _kinds() -> void:
	var identities: Dictionary = {}
	for isle: String in LEAST:
		var trees: Array[String] = []
		var plants: Dictionary = {}
		for sector: Grove.Sector in _grove.sectors:
			if sector.id != isle:
				continue
			for crop: Grove.Crop in sector.crops:
				plants[crop.kind] = int(plants.get(crop.kind, 0)) + crop.spots.size()
				if crop.group == "tree" and crop.kind not in trees:
					trees.append(crop.kind)
		trees.sort()
		identities[str(trees)] = true
		_check(isle + " tree shapes", trees.size() >= int(LEAST[isle]), trees)
	_check("each isle has its own trees", identities.size() == LEAST.size())


func _ray(from: Vector3, to: Vector3, skip: Array[RID] = []) -> Dictionary:
	return _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, skip))


func _planted() -> Array[RID]:
	var own: Array[RID] = []
	for body: Node in _flora.find_children("*", "StaticBody3D", true, false):
		own.append((body as StaticBody3D).get_rid())
	return own


func _each(call: Callable) -> void:
	for sector: Grove.Sector in _grove.sectors:
		for crop: Grove.Crop in sector.crops:
			for row: Array in crop.spots:
				call.call(sector.id, crop, row, Vector3(row[0], row[1], row[2]))


func _ground() -> void:
	var skip: Array[RID] = _planted()
	var bad: Array = []
	_each(func(_isle: String, crop: Grove.Crop, _row: Array, at: Vector3) -> void:
		if crop.kind in LYING:
			return
		var hit: Dictionary = _ray(at + Vector3.UP * 1.8, at + Vector3.DOWN * 1.6, skip)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) > 0.5:
			bad.append([crop.kind, at]))
	_check("grove stands on ground", bad.is_empty(), [bad.size(), bad.slice(0, 4)])


func _open() -> void:
	var stops: Array[Vector3] = [_world.point("spawn"), _world.point("isle_landing"), _world.core_room.spot("entry")]
	for id: String in ["wetland", "windland", "caveland", "coldland"]:
		stops.append(_world.isles.spot(id, "landing"))
	var close: Array = []
	var inside: Array = []
	_each(func(isle: String, crop: Grove.Crop, _row: Array, at: Vector3) -> void:
		if crop.kind in LYING:
			return
		for stop: Vector3 in stops:
			if at.distance_to(stop) < 4.0:
				close.append([crop.kind, at])
		if Grove.TRUNKS.has(crop.kind):
			for spot: Dictionary in _grove.clear_spots:
				if spot["isle"] == isle and spot["use"] in ["build", "ruin", "fishing"] and (spot["at"] as Vector2).distance_to(Vector2(at.x, at.z)) < float(spot["radius"]):
					inside.append([crop.kind, spot["use"], at]))
	_check("landings open", close.is_empty(), close.slice(0, 4))
	_check("building ground, ruins and shores open", inside.is_empty(), inside.slice(0, 4))


func _trunks() -> void:
	var checked: int = 0
	var open_crown: int = 0
	for kind: String in ["linden", "tallfir", "alder", "swept", "gnarl", "birch"]:
		for isle: String in LEAST:
			var rows: Array[Array] = _grove.rows(isle, kind)
			if rows.is_empty():
				continue
			var row: Array = rows[0]
			var at := Vector3(row[0], float(row[1]) + 0.9 * float(row[4]), row[2])
			checked += 0 if _ray(at + Vector3(2.0, 0.0, 0.0), at).is_empty() else 1
			var high := Vector3(row[0], float(row[1]) + 4.2 * float(row[4]), row[2])
			open_crown += 1 if _ray(high + Vector3(3.0, 0.0, 0.0), high - Vector3(3.0, 0.0, 0.0)).is_empty() else 0
			break
	_check("trunks are solid", checked == 6, checked)
	_check("leaves let the traveler through", open_crown >= 5, open_crown)


func _routes() -> void:
	var routes: Array[Array] = [
		[Vector2(-14.5, 46.2), Vector2(-4, 42), Vector2(8, 28), Vector2(20, 20)],
		[Vector2(-27.6, 37.8), Vector2(-41, 27), Vector2(-47, 10), Vector2(-45, -6), Vector2(-43.6, -24.5)],
		[Vector2(-332.8, -112.9), Vector2(-351, -121)],
		[Vector2(-170, 392), Vector2(-170, 328)],
	]
	var posts: Array[Vector3] = []
	_each(func(_isle: String, crop: Grove.Crop, row: Array, at: Vector3) -> void:
		if Grove.TRUNKS.has(crop.kind):
			posts.append(Vector3(at.x, at.z, float(Grove.TRUNKS[crop.kind][0]) * float(row[4]))))
	var blocked: Array = []
	for route: Array in routes:
		for i: int in route.size() - 1:
			for post: Vector3 in posts:
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(post.x, post.y), route[i], route[i + 1])
				if near.distance_to(Vector2(post.x, post.y)) < post.z + FOOT + 0.7:
					blocked.append(post)
	_check("paths stay open", blocked.is_empty(), blocked.slice(0, 4))


func _levels() -> void:
	var row: Array = _grove.rows("forest", "linden")[0]
	var at := Vector3(row[0], row[1], row[2])
	var counts: Array[int] = []
	for gap: float in [10.0, 80.0, 700.0]:
		_grove.refresh(at + Vector3(0.0, 0.0, gap))
		var near: int = 0
		var far: int = 0
		for sector: Grove.Sector in _grove.sectors:
			for crop: Grove.Crop in sector.crops:
				if sector.id == "forest" and crop.kind == "linden":
					near += crop.near.multimesh.visible_instance_count if crop.near.visible else 0
					far += crop.far.multimesh.visible_instance_count if crop.far.visible else 0
		counts.append_array([near, far])
	_check("near and far stand-ins swap", counts[0] > 0 and counts[2] == 0 and counts[3] > 0 and counts[4] + counts[5] == 0, counts)
	_grove.refresh(at)
	var started: int = Time.get_ticks_usec()
	for i: int in 20:
		_grove.refresh(at + Vector3(i, 0, 0))
	print("REFRESH_ALL_MS ", snappedf((Time.get_ticks_usec() - started) / 20000.0, 0.01))
