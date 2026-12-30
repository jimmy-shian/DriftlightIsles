extends Persona

const Lib = preload("res://tests/pierce_lib.gd")
const WATCHED: Array[int] = [0, 4, 6, 8, 11, 15]

var _lib: RefCounted


func _initialize() -> void:
	title = "TEST_CLIPPING"
	limit_ms = 170000
	run.call_deferred()


func run() -> void:
	wipe("user://test_clipping.json")
	await open("user://test_clipping.json")
	await steps(90)
	_lib = Lib.new()
	_lib.build(scene, game)
	var ball: TriangleMesh = SphereMesh.new().generate_triangle_mesh()
	check("the ruler tells inside from outside", Lib.inside(ball, Vector3(0.2, 0.1, 0.0)) and not Lib.inside(ball, Vector3(0.2, 0.9, 0.0)))
	_map()
	_buried()
	_frogs()
	await _herds()
	await _friend()
	wipe("user://test_clipping.json")
	finish()


func _met(points: PackedVector3Array, pose: Transform3D, room: float, share: float) -> Array:
	var moved := PackedVector3Array()
	for point: Vector3 in points:
		moved.append(pose * point)
	var got: Dictionary = _lib.pierce(moved, pose.origin, room)
	return got.keys().filter(func(i: int) -> bool: return _lib.blobs[i]["group"] != "land" and got[i] >= share and not (_lib.blobs[i]["at"] as Vector3).distance_to(pose.origin) < 0.02).map(func(i: int) -> String: return _lib.blobs[i]["name"])


func _map() -> void:
	var missed: Array = []
	for sector: Grove.Sector in scene.scenery.flora.grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if crop.kind in ["bramble", "azalea", "hydrangea", "mossrock", "coldrock"]:
				for row: Array in crop.spots:
					if Thicket.bits(Vector3(row[0], row[1], row[2])) == 0:
						missed.append([crop.kind, row[0], row[2]])
	check("obstacle map knows the bushes", missed.size() <= 6, missed.slice(0, 8))


func _buried() -> void:
	var hidden: Array = []
	for sector: Grove.Sector in scene.scenery.flora.grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if crop.group != "cover" or crop.kind == "vine":
				continue
			var points: PackedVector3Array = Lib.samples(scene.scenery.flora.grove._mesh(crop.kind), 16)
			for row: Array in crop.spots:
				var pose := Transform3D(Basis(Vector3.UP, float(row[3])).scaled(Vector3.ONE * float(row[4])), Vector3(row[0], row[1], row[2]))
				if not _met(points, pose, 1.2, 0.5).is_empty():
					hidden.append([crop.kind, pose.origin])
	check("no plants are swallowed", hidden.is_empty(), hidden.slice(0, 6))
	var lost: Array = []
	for node: Dictionary in game.gather.nodes:
		if not _met(Lib.samples(node["view"].mesh, 16), node["view"].global_transform, 1.0, 0.35).is_empty():
			lost.append(node["id"])
	check("everything to gather can be seen", lost.is_empty(), lost)


func _frogs() -> void:
	var critters: RiverCritters = scene.scenery.river_critters
	var points: PackedVector3Array = Lib.samples(critters._frog_mesh, 24)
	var stuck: Array = []
	seed(7)
	for turn: int in 200:
		for frog: RiverCritters.Frog in critters.frogs:
			critters._live_frog(frog, 0.5, Vector3(9999.0, 0.0, 0.0), false)
			if frog.air == 0.0 and not _met(points, Transform3D((Basis(Quaternion(Vector3.UP, frog.up)) * Basis(Vector3.UP, frog.heading)).scaled(Vector3.ONE * frog.size), frog.at), 0.7, 0.2).is_empty():
				stuck.append(frog.at)
	check("frogs stay in the open", stuck.is_empty() and critters.frogs.size() > 3, [critters.frogs.size(), stuck.slice(0, 4)])


func _pose(animal: Wildlife.Animal) -> Transform3D:
	var tilt: Vector3 = Vector3.UP.lerp(animal.up, scene.scenery.wildlife.lean(animal)).normalized()
	return Transform3D((Basis(Quaternion(Vector3.UP, tilt)) * Basis(Vector3.UP, animal.heading)).scaled(Vector3.ONE * animal.size), animal.at)


func _herds() -> void:
	var wild: Wildlife = scene.scenery.wildlife
	while not wild.roaming():
		await physics_frame
	for index: int in WATCHED:
		var kind: String = Wildlife.HERDS[index]["kind"]
		var points: PackedVector3Array = Lib.samples(wild.cast.dress(kind), 32)
		await put(wild._homes[index] + Vector3.UP * 26.0)
		player.process_mode = Node.PROCESS_MODE_DISABLED
		var seen: int = 0
		var met: Array = []
		for turn: int in 40:
			await steps(15)
			for animal: Wildlife.Animal in wild._members[index]:
				if animal.mood != Wildlife.Mood.FLY:
					seen += 1
					met.append_array(_met(points, _pose(animal), 1.6, 0.07))
		player.process_mode = Node.PROCESS_MODE_INHERIT
		check("%s of herd %d keep clear" % [kind, index], met.size() <= seen / 100 and wild._members[index].size() == int(Wildlife.HERDS[index]["count"]), [met.size(), seen, met.slice(0, 3)])


func _friend() -> void:
	for i: int in 900:
		if game.life._awake:
			break
		await physics_frame
	var wild: Wildlife = scene.scenery.wildlife
	var sheep: Wildlife.Animal = wild.animals.filter(func(a: Wildlife.Animal) -> bool: return a.kind == "sheep")[0]
	await put(sheep.at + Vector3(1.6, 0.3, 0.0))
	var id: String = game.life.name_wild(sheep, "小圓")
	var friends: Companions = game.life.companions
	friends.order(id, "follow")
	var points: PackedVector3Array = Lib.samples(wild.cast.dress("sheep"), 32)
	var from: Vector3 = player.global_position
	var met: int = 0
	var seen: int = 0
	for leg: int in 6:
		var goal: Vector3 = from + Vector3(cos(leg * 1.1), 0.0, sin(leg * 1.1)) * 9.0
		for i: int in 6:
			await walk(goal, 0.6, 25)
			seen += 1
			if not _met(points, _pose(friends.body(id).animal), 1.6, 0.1).is_empty():
				met += 1
	check("a friend walks around bushes", met <= 1 and friends.position_of(id).distance_to(player.global_position) < 14.0, [met, seen])
