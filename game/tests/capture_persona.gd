extends Persona

const OUT: String = "res://../docs/screens_persona/"


func _initialize() -> void:
	title = "CAPTURE_PERSONA"
	_run()


func _shot(name: String) -> void:
	await steps(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")


func _turn(yaw: float, count: int = 50) -> float:
	scene.follow.yaw = yaw
	await steps(count)
	var eye: Vector3 = (scene.follow.get_node("Camera3D") as Camera3D).global_position
	return eye.distance_to(player.global_position + Vector3.UP * scene.follow.target_height)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	wipe("user://persona/capture.json")
	await open("user://persona/capture.json")
	game.settings.put("time", "day")
	game.settings.put("weather", "rain")
	var spot: Vector3 = flat_spot(scene.world.point("spawn"))
	var rows: Array = []
	for item: Dictionary in BuildCatalog.parts("hut"):
		var at: Vector3 = spot + (item["offset"] as Vector3)
		rows.append({"id": item["id"], "x": at.x, "y": at.y, "z": at.z, "turn": item["turn"], "group": 1})
	build.import_state(rows)
	await put(spot + Vector3(-1, 0.6, 5.5), 0.0)
	await steps(240)
	await _shot("house_outside_rain")
	await put(spot + Vector3(-0.6, 0.5, 0.2), PI)
	await steps(120)
	var tight: Array = []
	for i: int in 8:
		var gap: float = await _turn(i * TAU / 8.0)
		print("VIEW ", i, " gap ", snappedf(gap, 0.01), " faded ", scene.follow._veil.count())
		if gap < 1.2 or not player.visual.visible:
			tight.append([i, snappedf(gap, 0.01)])
	check("屋內轉一圈都看得到旅人", tight.is_empty(), tight)
	await _turn(PI, 60)
	await _shot("house_inside_rain")
	await _turn(0.0, 60)
	await _shot("house_inside_door")
	build.import_state([])
	await put(game.world.isles.center("caveland") + Vector3(0, 1.0, 0), 0.0)
	await steps(150)
	await _shot("cave_rain")
	game.settings.put("weather", "petals")
	await put(scene.world.point("spawn") + Vector3.UP * 0.4, 0.4)
	await steps(200)
	await _shot("petals")
	scene.queue_free()
	await steps(4)
	var lab: LabScene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	await steps(60)
	for i: int in 3:
		lab.act("bridge")
		lab.act("rope")
	lab.act("separate")
	await steps(150)
	lab.follow.pitch = -0.5
	lab.follow.distance = lab.follow.maximum_distance
	await steps(60)
	await _shot("lab_cut_and_linked")
	check("連按三次仍是一橋一繩", lab.world.links.links.size() == 2, lab.world.links.links.size())
	finish()
