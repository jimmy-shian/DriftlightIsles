extends SceneTree

const SIZE := Vector2i(1280, 720)
const STAGE := Vector3(0, 140, 300)
const GROUND_POSES: Array = [
	[["stand", 2.5, 0.0, 0.0, 0.0], ["front", PI, 0.0, 0.0, 0.0], ["walk", 1.57, 1.2, 1.0, 0.0]],
	[["graze", 1.57, 0.0, 0.0, 1.0], ["rest", 2.2, 0.0, 0.0, -1.0], ["sleep", 2.2, 0.0, 0.0, -2.0]],
]
const AIR_POSES: Array = [
	[["glide", 2.5, 0.0, 0.3, 0.0], ["up", PI, 1.57, 1.0, 0.0]],
	[["down", 1.9, 4.71, 1.0, 0.0], ["land", 2.2, 0.6, 1.0, 1.0]],
]

var _out: String
var _only: PackedStringArray
var _camera: Camera3D
var _scene: MilestoneOne
var _life: Wildlife


func _initialize() -> void:
	_run()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	var mode: String = args[1] if args.size() > 1 else "world"
	_only = args[2].split(",") if args.size() > 2 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	for i: int in 20:
		await physics_frame
	_scene.gameplay.settings.put("weather", "clear")
	_scene.gameplay.settings.put("time", "day")
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: Node in _scene.find_children("*", "CanvasLayer", true, false):
		if layer.name != "Paper":
			(layer as CanvasLayer).visible = false
	_camera = _scene.follow.get_node("Camera3D")
	_camera.top_level = true
	_camera.fov = 50.0
	_life = _scene.scenery.wildlife
	match mode:
		"studio":
			await _studio()
		"night":
			await _night()
		"cost":
			await _cost()
		_:
			await _world()
	quit()


func _studio() -> void:
	_life.process_mode = Node.PROCESS_MODE_DISABLED
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(40, 40)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("a9b98a")
	paint.roughness = 1.0
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	floor_mesh.material = paint
	var stage := MeshInstance3D.new()
	stage.mesh = floor_mesh
	stage.position = STAGE
	_scene.add_child(stage)
	_camera.fov = 26.0
	for kind: String in _life.cast.traits:
		if not _only.is_empty() and kind not in _only:
			continue
		var flies: bool = _life.cast.trait_of(kind, "flap") > 0.0
		var poses: Array = AIR_POSES if flies else GROUND_POSES
		var box: AABB = _life.cast.dress(kind).get_aabb()
		var wide: float = maxf(box.size.x, box.size.z) * (1.05 if flies else 1.12)
		for page: int in poses.size():
			var row: Array = poses[page]
			var spot: Vector3 = STAGE + Vector3.UP * (wide * 0.35 if flies else 0.0)
			var crowd: MultiMesh = _life.cast.crowd(_scene, _life.cast.dress(kind), row.size(), AABB(STAGE - Vector3.ONE * 20.0, Vector3.ONE * 40.0), 0.0, true)
			for i: int in row.size():
				var pose: Array = row[i]
				var at: Vector3 = spot + Vector3((i - (row.size() - 1) * 0.5) * wide, 0, 0)
				crowd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, pose[1]), at))
				crowd.set_instance_custom_data(i, Color(pose[2], pose[3], pose[4], 0.0))
			var far: float = maxf(wide * row.size() * 1.28, box.size.y * 2.7)
			_camera.look_at_from_position(spot + Vector3(0, far * 0.24 + box.size.y * 0.4, far), spot + Vector3.UP * box.size.y * (0.0 if flies else 0.42))
			await _shot("%s_%d" % [kind, page])
			crowd.visible_instance_count = 0


func _portrait(animal: Wildlife.Animal, label: String) -> void:
	var tall: float = _life.cast.trait_of(_life.kind_of(animal), "height")
	var from: Vector3 = animal.at
	for turn: float in [2.3, -2.3, 1.7, -1.7, 2.9, 1.1, -1.1]:
		from = animal.at + Vector3(sin(animal.heading + turn), 0.0, cos(animal.heading + turn)) * (1.0 + tall * 1.9) + Vector3.UP * (tall * 0.6 + 0.35)
		if _clear(from):
			break
	_camera.look_at_from_position(from, animal.at + Vector3.UP * tall * 0.45)
	await _shot(label)


func _world() -> void:
	var seen: Array[String] = []
	for animal: Wildlife.Animal in _life.animals:
		var kind: String = _life.kind_of(animal)
		if kind in seen or not _only.is_empty() and kind not in _only:
			continue
		seen.append(kind)
		_camera.global_position = animal.at + Vector3(0, 6, 0)
		await _wait(60)
		await _portrait(animal, "near_" + kind)
	if not _only.is_empty() and "scene" not in _only:
		return
	for i: int in Wildlife.HERDS.size():
		if i in [0, 5, 7, 10, 11]:
			var home: Vector3 = _life._homes[i]
			_camera.look_at_from_position(home + (Vector3(-10, 6, 12) if i != 7 else Vector3(-20, 6, -4)), home)
			if i in [0, 5, 10]:
				Engine.time_scale = 6.0
				await _wait(420)
				Engine.time_scale = 1.0
				var head: Wildlife.Animal = _life._heads[i]
				_camera.look_at_from_position(head.at + Vector3(-5, 4.5, 7), head.at)
			await _wait(20)
			await _shot("herd_%d_%s" % [i, Wildlife.HERDS[i]["kind"]])
	for animal: Wildlife.Animal in _life.animals:
		if _life.kind_of(animal) == "crane" and animal.herd == 7:
			_camera.global_position = animal.at + Vector3.UP * 8.0
			await _wait(30)
			if animal.nod < -0.1 or not _life.launch(animal):
				continue
			for part: float in [0.02, 0.09, 0.3, 0.6, 0.92, 0.985]:
				while animal.mood == Wildlife.Mood.FLY and animal.trip < part:
					await process_frame
				var side := Vector3(cos(animal.heading), 0.25, -sin(animal.heading)) * -animal.side
				_camera.look_at_from_position(animal.at + side * 4.5 + Vector3.UP, animal.at + Vector3.UP * 0.7)
				await _shot("crane_flight_%d" % roundi(part * 1000.0), 1)
			break
	for i: int in [0, 3]:
		var flight: Dictionary = WildlifeSky.FLOCKS[i]
		var ahead: Vector3 = _life.sky_life.flight_point(flight, 0, _life.sky_life.time + 0.6)
		_camera.look_at_from_position(_life.sky_life.flight_point(flight, 0, _life.sky_life.time) + Vector3(5, -2, 7), ahead)
		await _shot("flock_%s" % flight["kind"])
	var moth: Vector3 = _life.sky_life.moths[1]["at"]
	_camera.look_at_from_position(moth + Vector3(3.5, 2.0, 4.5), moth + Vector3.UP * 0.9)
	await _wait(120)
	await _shot("butterfly")
	for i: int in _life.owls.owls.size():
		for perch: Dictionary in _life.owls.owls[i].perches:
			print("PERCH ", i, " ", perch)
		await _owl_shot(_life.owls.owls[i], "owl_day_%d" % i)


func _owl_shot(owl: WildlifeOwls.Owl, label: String) -> void:
	var front := Vector3(-sin(owl.heading + 0.5), 0.0, -cos(owl.heading + 0.5))
	_camera.look_at_from_position(owl.at + front * 2.6 + Vector3.UP * 0.7, owl.at + Vector3.UP * 0.25)
	await _shot(label)


func _night() -> void:
	_scene.gameplay.settings.put("time", "night")
	Engine.time_scale = 6.0
	for index: int in [0, 2, 10, 11, 12, 7]:
		_camera.look_at_from_position(_life._homes[index] + Vector3(-10, 7, 12), _life._homes[index])
		await _wait(700)
		Engine.time_scale = 1.0
		for animal: Wildlife.Animal in _life.animals:
			if animal.herd == index:
				await _portrait(animal, "night_%d_%s" % [index, _life.kind_of(animal)])
				_camera.look_at_from_position(animal.at + Vector3(-4, 3.2, 5), animal.at)
				await _shot("night_%d_group" % index)
				break
		Engine.time_scale = 6.0
	Engine.time_scale = 1.0
	var owl: WildlifeOwls.Owl = _life.owls.owls[0]
	if owl.mood != WildlifeOwls.Mood.FLY:
		await _owl_shot(owl, "owl_night")
		_life.owls.take_off(owl)
	for part: float in [0.03, 0.4, 0.97]:
		while owl.mood == WildlifeOwls.Mood.FLY and owl.trip < part:
			await process_frame
		var front := Vector3(-sin(owl.heading + 0.8), 0.15, -cos(owl.heading + 0.8))
		_camera.look_at_from_position(owl.at + front * 3.2, owl.at + Vector3.UP * 0.1)
		await _shot("owl_flight_%d" % roundi(part * 100.0), 1)


func _cost() -> void:
	var stops: Dictionary[String, Array] = {
		"home_sheep": [Vector3(4, 8, 46), Vector3(14, 3, 28)], "home_pond": [Vector3(-14, 8, 6), Vector3(-30, 3, -10)],
		"wetland": [Vector3(268, 2, -254), Vector3(290, -7, -250)], "coldland": [Vector3(318, 48, 262), Vector3(332, 41, 244)],
	}
	var rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for label: String in stops:
		_camera.look_at_from_position(stops[label][0], stops[label][1])
		await _wait(90)
		var sums: Dictionary = {true: [], false: []}
		for round: int in 24:
			var on: bool = round % 2 == 0
			_life.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			_life.visible = on
			await _wait(6)
			for i: int in 30:
				var from: int = Time.get_ticks_usec()
				await process_frame
				sums[on].append([(Time.get_ticks_usec() - from) / 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)])
		_life.process_mode = Node.PROCESS_MODE_INHERIT
		_life.visible = true
		var script: Array[float] = []
		for i: int in 200:
			await process_frame
			var from: int = Time.get_ticks_usec()
			_life._process(0.0001)
			script.append((Time.get_ticks_usec() - from) / 1000.0)
		script.sort()
		print("COST ", label, " frame +%.3f ms  render_cpu +%.3f  gpu +%.3f  script median %.3f p95 %.3f  (off frame %.3f)" % [
			_mid(sums[true], 0) - _mid(sums[false], 0), _mid(sums[true], 1) - _mid(sums[false], 1), _mid(sums[true], 2) - _mid(sums[false], 2), script[100], script[190], _mid(sums[false], 0)])


func _mid(rows: Array, column: int) -> float:
	var list: Array = rows.map(func(row: Array) -> float: return row[column])
	list.sort()
	return list[list.size() / 2]


func _clear(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.3)
	query.collision_mask = 1
	return _scene.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(label: String, settle: int = 3) -> void:
	await _wait(settle)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	print("SHOT ", label)
