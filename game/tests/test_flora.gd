extends SceneTree

const KINDS: Array[String] = ["starbloom", "meadow", "fern", "bamboo", "reed", "lily", "plume", "shroom", "crystal", "frost"]
const MOST: Dictionary = {"bamboo": 3000, "crystal": 900}
const VIEWS: Array[Array] = [
	["", Vector3(34, 5.0, 24), Vector3(20, 2.6, 6), 600000],
	["", Vector3(8, 4.5, 40), Vector3(22, 3.0, 56), 362000],
	["", Vector3(-4, 4.5, 30), Vector3(-26, 1.0, 40), 563000],
	["", Vector3(-38, 7.0, -8), Vector3(-46, 6.0, -30), 469000],
	["home_isle", Vector3(26, 5.0, 4), Vector3(8, 3.0, -4), 311000],
	["wetland", Vector3(-24, 5.0, -4), Vector3(-10, 0.4, -14), 179000],
	["windland", Vector3(6, 4.0, 24), Vector3(-6, 7.0, 4), 139000],
	["caveland", Vector3(3, 4.0, 27), Vector3(0, 4.0, 0), 362000],
	["coldland", Vector3(-10, 5.0, 20), Vector3(4, 2.0, 4), 210000],
]

var _failures: int = 0
var _scene: MilestoneOne
var _flora: Flora


func _initialize() -> void:
	_run()


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	for i: int in 30:
		await physics_frame
	_flora = _scene.scenery.flora
	_check("mounts kept", _scene.scenery.wildlife != null and _scene.scenery.leaves != null)
	for kind: String in KINDS:
		var has: bool = _flora.book.has(kind)
		_check(kind + " grown", has and _flora.spots(kind).size() > 0, _flora.spots(kind).size() if has else 0)
		if has:
			_check(kind + " light mesh", int(_flora.book[kind]["tris"]) <= int(MOST.get(kind, 330)), _flora.book[kind]["tris"])
	_ground()
	_ways()
	_continuity()
	_budget()
	await _motion()
	_check("shore ripples", _scene.scenery.shore.count > 100, _scene.scenery.shore.count)
	_check("spray on every fall", _scene.scenery.mist_count() == 8, _scene.scenery.mist_count())
	print("TEST_FLORA ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _ray(from: Vector3, to: Vector3, skip: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, skip)
	return _scene.get_world_3d().direct_space_state.intersect_ray(query)


func _posts() -> Array[RID]:
	var own: Array[RID] = [_scene.player.get_rid()]
	for body: Node in _flora.find_children("*", "StaticBody3D", true, false):
		own.append((body as StaticBody3D).get_rid())
	return own


func _ground() -> void:
	var skip: Array[RID] = _posts()
	var bad: Array = []
	for kind: String in KINDS:
		for row: Array in _flora.spots(kind):
			var at := Vector3(row[0], row[1], row[2])
			if kind == "lily":
				var center: Vector3 = _scene.world.isles.center("wetland")
				if absf(at.y - center.y) > 0.15 or Vector2(at.x - center.x, at.z - center.z).length() > 16.0:
					bad.append([kind, at])
				continue
			var hit: Dictionary = _ray(at + Vector3.UP * 1.6, at + Vector3.DOWN * 1.6, skip)
			if hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) > 0.45:
				bad.append([kind, at, (hit["position"] as Vector3).y - at.y if not hit.is_empty() else "none"])
	_check("plants stand on ground", bad.is_empty(), [bad.size(), bad.slice(0, 5)])


func _ways() -> void:
	var stops: Array[Vector3] = [_scene.world.point("spawn"), _scene.world.point("isle_landing"), _scene.world.core_room.spot("entry")]
	for id: String in ["wetland", "windland", "caveland", "coldland"]:
		stops.append(_scene.world.isles.spot(id, "landing"))
	var built: Array[Dictionary] = []
	for part: String in ["arch", "altar", "bridge", "isle_stairs", "terrace_stairs"]:
		for piece: MeshInstance3D in _scene.world.get_node(part).find_children("*", "MeshInstance3D", true, false):
			var corners := PackedVector3Array()
			for corner: Vector3 in piece.mesh.get_faces():
				corners.append(piece.global_transform * corner)
			built.append({"box": (piece.global_transform * piece.mesh.get_aabb()).grow(1.0), "corners": corners})
	var cave: Vector3 = _scene.world.isles.center("caveland")
	var close: Array = []
	var inside: Array = []
	var tunnel: Array = []
	for kind: String in KINDS:
		for row: Array in _flora.spots(kind):
			var at := Vector3(row[0], row[1], row[2])
			for stop: Vector3 in stops:
				if at.distance_to(stop) < 3.5:
					close.append([kind, at])
			for piece: Dictionary in built:
				if (piece["box"] as AABB).has_point(at) and _touches(piece["corners"], at):
					inside.append([kind, at])
			if absf(at.x - cave.x) < 3.3 and absf(at.z - cave.z) < 32.0:
				tunnel.append([kind, at - cave])
	_check("landings clear", close.is_empty(), close.slice(0, 5))
	_check("stairs, bridge, arch, altar clear", inside.is_empty(), inside.slice(0, 5))
	_check("cave path clear", tunnel.is_empty(), tunnel.slice(0, 5))


func _touches(corners: PackedVector3Array, at: Vector3) -> bool:
	for i: int in range(0, corners.size(), 3):
		var middle: Vector3 = (corners[i] + corners[i + 1] + corners[i + 2]) / 3.0
		if Vector2(middle.x - at.x, middle.z - at.z).length() < 0.9 and absf(middle.y - at.y) < 3.0:
			return true
	return false


func _continuity() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var early: int = 0
	var seen: int = 0
	for i: int in 200:
		var patch: Flora.Patch = _flora.patches[random.randi() % _flora.patches.size()]
		var eye: Vector3 = patch.box.get_center() + Vector3(random.randf_range(-60, 60), random.randf_range(0, 20), random.randf_range(-60, 60))
		_flora.thin(eye)
		for j: int in range(patch.crowd.visible_instance_count, patch.crowd.instance_count):
			seen += 1
			var reach: float = patch.crowd.get_instance_custom_data(j).a
			if eye.distance_to(patch.crowd.get_instance_transform(j).origin) / reach < 0.98:
				early += 1
	_check("nothing vanishes before it has melted", early == 0 and seen > 100, [early, seen])


func _budget() -> void:
	var camera: Camera3D = _scene.follow.get_node("Camera3D")
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	camera.top_level = true
	for view: Array in VIEWS:
		var origin := Vector3.ZERO
		if view[0] == "home_isle":
			origin = _scene.world.point("isle_center")
		elif view[0] != "":
			origin = _scene.world.isles.center(view[0])
		camera.look_at_from_position(origin + view[1], origin + view[2])
		_flora.thin(camera.global_position)
		var cost: int = _flora.cost(camera)
		_check("budget %s %s" % [view[0], view[1]], cost <= int(view[3]) / 10, "%d of %d" % [cost, int(view[3])])


func _motion() -> void:
	var skin: ShaderMaterial = _flora.skin("starbloom")
	_scene.gameplay.settings.put("weather", "rain")
	_scene.gameplay.settings.put("time", "night")
	# 亮度按秒漸變，無上限的繪製幀數不能代表實際經過時間。
	await create_timer(7.0).timeout
	_check("wind reaches plants", float(skin.get_shader_parameter("wind_power")) > 1.0, skin.get_shader_parameter("wind_power"))
	_check("night glow", _flora.night() > 0.95 and float(skin.get_shader_parameter("glow")) > 0.3, skin.get_shader_parameter("glow"))
	_check("cave light stronger at night", float(_flora.skin("shroom").get_shader_parameter("glow")) > float(Flora.LOOKS["shroom"]["day"]))
	_scene.gameplay.settings.put("time", "day")
	_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.player.global_position += Vector3(3.0, 0.0, 0.0)
	await create_timer(6.0).timeout
	_check("day glow gone", is_zero_approx(float(skin.get_shader_parameter("glow"))))
	var stroke: Vector4 = skin.get_shader_parameter("brush")
	_check("plants feel the traveler", Vector3(stroke.x, stroke.y, stroke.z).distance_to(_scene.player.global_position) < 0.2, stroke)
	var post: Array = _flora.spots("bamboo")[0]
	var base := Vector3(post[0], float(post[1]) + 1.5, post[2])
	_check("bamboo is solid", not _ray(base + Vector3(3, 0, 0), base).is_empty())
