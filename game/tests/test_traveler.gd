extends SceneTree

const POSES: Array[String] = ["idle", "walk", "run", "jump", "land", "hover", "open_hover", "glide", "thrust", "float", "swim", "dive", "play", "cast", "wait", "reel", "caught", "place"]

var _scene: MilestoneOne
var _failed: bool = false


func _initialize() -> void:
	_run()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	var shooting: bool = folder != "" and DisplayServer.get_name() != "headless"
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _steps(90)
	var player: Player = _scene.player
	var game: Gameplay = _scene.gameplay
	var rig := player.visual.get_node("body/rig") as TravelerRig
	_check(rig.skeleton.get_bone_count() == 15, "fifteen bones")
	var home: Vector3 = player.global_position
	var camera := Camera3D.new()
	camera.fov = 34.0
	root.add_child(camera)
	var pool: Vector3 = game.pool.global_position
	game.follow.set_process(false)
	game.follow.set_physics_process(false)
	game.hud.visible = false
	game.hints.visible = false
	_scene.touch.visible = false
	for pose: String in POSES:
		player.set_physics_process(false)
		player.intent.release_all()
		game.fishing.set_process(false)
		game.fishing.set_physics_process(false)
		game.fishing.phase = FishingSystem.Phase.IDLE
		game.hud.instrument().hide()
		player.global_position = home
		player.velocity = Vector3.ZERO
		player.visual.global_rotation = Vector3.ZERO
		var state: Player.State = Player.State.GROUND
		match pose:
			"walk":
				player.velocity = Vector3(0, 0, -player.walk_speed)
			"run":
				player.velocity = Vector3(0, 0, -player.run_speed)
			"jump":
				state = Player.State.JUMP
				player.velocity = Vector3(0, 4, -1)
			"hover", "open_hover", "glide", "thrust":
				state = Player.State.CLOSED_HOVER if pose == "hover" else Player.State.OPEN_WING
				player.global_position = home + Vector3.UP * 14.0
				player.velocity = Vector3.ZERO if pose in ["hover", "open_hover"] else Vector3(0, 0, -10)
				player._flight_speed = 0.0 if pose in ["hover", "open_hover"] else 10.0
				player.intent.thrust = pose == "thrust"
			"float", "swim", "dive":
				state = Player.State.DIVE if pose == "dive" else Player.State.SWIM
				player.global_position = pool + Vector3(0, -3.0 if pose == "dive" else -0.85, 0)
				player.velocity = Vector3.ZERO if pose == "float" else Vector3(0, 0, -3)
			"play":
				game.hud.instrument().show()
			"cast", "wait", "reel", "caught":
				game.fishing.phase = {"cast": FishingSystem.Phase.CASTING, "wait": FishingSystem.Phase.WAITING, "reel": FishingSystem.Phase.REELING, "caught": FishingSystem.Phase.CAUGHT}[pose]
				game.fishing.bobber_target = home + Vector3(0, 0, -4)
		if pose == "land":
			player._set_state(Player.State.JUMP)
		player._set_state(state)
		if pose == "land":
			player.landed.emit(8.0)
			await _steps(6)
		elif pose == "place":
			await _steps(30)
			game.build.placed_piece.emit()
			await _steps(18)
		else:
			await _steps(50)
		var expected: String = "idle" if pose == "land" else pose
		_check(rig.action == expected, "%s plays %s" % [pose, rig.action])
		if pose in ["hover", "open_hover"]:
			for bone: String in ["cape_l", "cape_r"]:
				var rotation := rig.skeleton.get_bone_pose_rotation(rig.skeleton.find_bone(bone))
				var angle := absf(rotation.get_euler().z)
				_check(angle > 1.0 if pose == "open_hover" else angle < 0.95, "%s 懸停披肩 %s %s" % [pose, bone, angle])
		for i: int in rig.skeleton.get_bone_count():
			_check_bone(rig, i, pose)
		if shooting:
			await _steps(1)
			var target: Vector3 = player.global_position + Vector3.UP * 0.85
			camera.global_position = target + (Vector3(2.4, 2.6, 2.0) if pose in ["float", "swim"] else Vector3(3.2, 1.0, 3.0))
			camera.look_at(target)
			camera.make_current()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().get_region(Rect2i(360, 80, 560, 560)).save_png(folder.path_join(pose + ".png"))
	if shooting:
		await _film(player, game, camera, home, folder)
	camera.queue_free()
	_scene.queue_free()
	await _steps(4)
	if not _failed:
		print("TEST_TRAVELER PASSED")
	quit(1 if _failed else 0)


func _film(player: Player, game: Gameplay, camera: Camera3D, home: Vector3, folder: String) -> void:
	game.hud.instrument().hide()
	game.fishing.phase = FishingSystem.Phase.IDLE
	player.global_position = home
	player.velocity = Vector3.ZERO
	player._set_state(Player.State.GROUND)
	player.set_physics_process(true)
	player.camera_yaw = 0.0
	await _steps(30)
	player.intent.move = Vector2(0.0, -1.0)
	await _steps(40)
	for i: int in 8:
		await _steps(4)
		var target: Vector3 = player.global_position + Vector3.UP * 0.8
		camera.global_position = target + Vector3(3.4, 0.5, 0.6)
		camera.look_at(target)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(360, 80, 560, 560)).save_png(folder.path_join("film%d.png" % i))


func _check_bone(rig: TravelerRig, index: int, pose: String) -> void:
	var origin: Vector3 = rig.skeleton.get_bone_global_pose(index).origin
	if not origin.is_finite() or origin.length() > 3.0:
		_check(false, "bone %d out of range in %s" % [index, pose])


func _steps(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		print("FAIL ", label)
