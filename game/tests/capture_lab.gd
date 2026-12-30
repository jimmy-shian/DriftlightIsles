extends SceneTree

const SIZE := Vector2i(1280, 720)
const ART_SAVE := "user://lab_art_split.json"

var _out: String
var _scene: LabScene
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _wait(count: int) -> void:
	for i: int in count:
		await process_frame


func _shot(title: String) -> void:
	await _wait(3)
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(_out.path_join(title + ".png"))
	if result != OK:
		push_error("實拍寫入失敗 " + title)
		quit(1)


func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	_camera.reset_physics_interpolation()


func _measure(what: String, count: int) -> void:
	var values: Array[float] = []
	for i: int in count:
		var from: int = Time.get_ticks_usec()
		await process_frame
		values.append((Time.get_ticks_usec() - from) / 1000.0)
	values.sort()
	var sum: float = 0.0
	for value: float in values:
		sum += value
	print("FRAME ", what, " avg ", snappedf(sum / count, 0.01), " p95 ", snappedf(values[int(count * 0.95)], 0.01), " max ", snappedf(values.back(), 0.01), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " video MB ", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1))


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _wait(90)
	_scene.get_node("Board").visible = false
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_camera = _scene.follow.get_node("Camera3D")
	_camera.fov = 55.0
	_camera.far = 1500.0
	var world: LabWorld = _scene.world
	var home: LabIsland = world.island("home")
	await _measure("still", 120)
	_look(home.to_scene(Vector3(-21, 31, 40)), home.to_scene(Vector3(0, -1, 0)))
	await _shot("01_home")
	_look(home.to_scene(Vector3(-2, 9, 16)), home.to_scene(Vector3(-9, 0, 4)))
	await _shot("02_lake")
	await _hut_shot(home, "02b_hut")
	_scene._tie(LabLinks.BRIDGE, "isle")
	await _span_shot(world, LabLinks.BRIDGE, "11_bridge")
	for id: String in world.links.links.keys():
		if world.links.links[id]["kind"] == LabLinks.BRIDGE and world.links.links[id]["b"] == "isle":
			world.links.untie(id)
	for i: int in 9:
		world.dig(home.to_scene(Vector3(-15.0 - i * 1.4, 0.4 - i * 0.35, 4)), 1.9)
		await _wait(4)
	await _wait(30)
	_look(home.to_scene(Vector3(-40, 8, 20)), home.to_scene(Vector3(-18, -2, 4)))
	await _shot("03_channel_early")
	await _measure("flowing", 120)
	await _shot("04_channel_late")
	_look(home.to_scene(Vector3(-29, 3, 10)), home.to_scene(Vector3(-21, -3, 4)))
	await _shot("04b_outlet")
	for z: int in range(-32, 33, 2):
		for y: int in range(-16, 9, 2):
			world.dig(home.to_scene(Vector3(5, y, z)), 2.0)
		await _wait(1)
	await _measure("after split", 60)
	world.finish_meshes()
	print("ISLANDS ", world.islands.keys(), " split ms ", world.split_ms)
	_split_view(home)
	await _shot("05_split_now")
	await _wait(300)
	_split_view(home)
	await _shot("06_split_later")
	_camera.fov = 55.0
	_scene._tie(LabLinks.ROPE, "tow")
	if world.islands.has("home/1"):
		_scene._tie(LabLinks.BRIDGE, "home/1")
	world.helm.throttle = 1.0
	world.helm.turn = -0.4
	world.helm.climb = 0.3
	await _measure("driving", 240)
	await _wait(400)
	_look(home.to_scene(Vector3(-46, 34, 52)), home.to_scene(Vector3(4, -4, 10)))
	await _shot("07_drive_tow")
	var walker: Player = _scene.player
	_look(walker.global_position + home.basis * Vector3(4, 3, 6), walker.global_position + Vector3.UP)
	await _shot("08_rider")
	world.helm.cancel()
	print("RIDER ", home.to_island(walker.global_position), " floor ", walker.is_on_floor())
	await _details(world, home)
	_scene.queue_free()
	await _wait(3)
	quit()


func _split_view(home: LabIsland) -> void:
	_camera.fov = 49.0
	_look(home.to_scene(Vector3(11, 26, 46)), home.to_scene(Vector3(1, -4, 0)))


func _hut_shot(land: LabIsland, title: String) -> void:
	var foot: Vector3 = land.props["hut:walls"]["at"]
	_look(land.to_scene(foot + Vector3(-3.6, 3.6, 7.1)), land.to_scene(foot + Vector3.UP * 1.65))
	await _shot(title)


func _span_shot(world: LabWorld, kind: String, title: String) -> void:
	for link: Dictionary in world.links.links.values():
		if link["kind"] != kind:
			continue
		var a := world.island(link["a"]).to_scene(link["at_a"])
		var b := world.island(link["b"]).to_scene(link["at_b"])
		var axis := a.direction_to(b)
		var side := axis.cross(Vector3.UP).normalized()
		var center := a.lerp(b, 0.5)
		var span := a.distance_to(b)
		var eye := center + side * span * 0.75 + Vector3.UP * (span * 0.38 + 1.6) - axis * span * 0.19
		if kind == LabLinks.BRIDGE:
			eye = center + side * span * 0.85 + Vector3.UP * (span * 0.23 + 0.3) + axis * span * 0.12
		else:
			center.y += 1.5
		_look(eye, center)
		await _shot(title)
		return
	push_error("未建立連接 " + kind)


func _details(world: LabWorld, home: LabIsland) -> void:
	world.running = false
	world.finish_meshes()
	if world.save_to(ART_SAVE) == 0 or not world.islands.has("home/1"):
		push_error("分島實拍存檔失敗")
		return
	await _span_shot(world, LabLinks.ROPE, "09_rope")
	var restored := world.history.restore("起點", true)
	if restored["refuse"] != "":
		push_error(restored["refuse"])
		return
	world.finish_meshes()
	world.running = true
	await _wait(90)
	world.running = false
	home.water.redraw()
	print("ART restored rider ", home.to_island(_scene.player.global_position), " floor ", _scene.player.is_on_floor())
	_split_view(home)
	await _shot("10_restored")
	_camera.fov = 55.0
	var site := Vector3(-8, 0, -4)
	site.y = home.volume.top_at(site)
	_look(home.to_scene(site + Vector3(6, 5.6, 8)), home.to_scene(site + Vector3.UP * 2.1))
	await _shot("12_tree")
	_look(home.to_scene(site + Vector3(2.8, 7.7, 3.9)), home.to_scene(site - Vector3.UP * 0.35))
	var cut := world.dig(home.to_scene(site), 2.1)
	world.finish_meshes()
	await _shot("13_dug")
	var fill := world.fill(home.to_scene(site - Vector3.UP * 1.6), 1.95, LabVolume.GRASS)
	world.finish_meshes()
	await _shot("14_filled")
	print("ART dug ", not cut.is_empty(), " filled ", not fill.is_empty())
	if not world.load_from(ART_SAVE):
		push_error("分島實拍讀檔失敗")
		return
	world.finish_meshes()
	for land: LabIsland in world.islands.values():
		land.water.redraw()
	world.links.draw()
	var child := world.island("home/1")
	print("ART hut ", world.where_is("hut:walls"), " ", world.where_is("hut:roof"))
	await _hut_shot(child, "15_loaded_hut")
	var core := child.get_node("GrowthCore") as Node3D
	var focus := core.global_position + Vector3.UP * 0.88
	_look(focus + child.basis * Vector3(2.5, 1.55, 3.5), focus)
	for phase: float in [0.44, 1.0]:
		for beat: int in 32:
			if child.maturity >= phase:
				break
			world.growth.step(240.0)
		world.finish_meshes()
		await _wait(70)
		print("ART maturity ", child.maturity, " core ", child.core_id)
		await _shot("16_bud" if phase < 1.0 else "17_core")
