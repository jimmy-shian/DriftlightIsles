extends SceneTree

var _scene: MilestoneOne
var _failed: bool = false


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _steps(60)
	var game: Gameplay = _scene.gameplay
	var player: Player = _scene.player
	_check(game.hud.instrument_point.is_finite(), "instrument stand placed")
	var lyre := game.find_child("SkyLyre", true, false) as MeshInstance3D
	_check(lyre != null and lyre.mesh.get_surface_count() == 1, "豎琴合併為單一繪製表面")
	if lyre != null:
		var box := lyre.get_aabb()
		_check(is_zero_approx(box.position.y) and box.size.z > 0.25, "琴座貼地且琴身具有厚度")
		_check(lyre.global_position.is_equal_approx(game.hud.instrument_point), "琴身與互動位置一致")
	_settings()
	_check(game.pool != null and game.pool.depth_at(game.pool.global_position) >= 2.0, "pool deep enough to dive")
	for id: String in ["sky_lyre", "stone_chime", "wind_flute"]:
		_check(game.hud.instrument().notes(id).size() == 15, "fifteen notes " + id)
	game.hud.open_instrument()
	await _steps(3)
	_check(game.hud.overlay_open() and not _scene.touch.visible, "instrument hides touch controls")
	game.hud.toggle_settings()
	await _steps(3)
	_check(game.hud.overlay_open() and not game.hud.instrument().visible, "settings replaces instrument")
	game.hud.toggle_settings()
	await _steps(3)
	_check(not game.hud.overlay_open() and _scene.touch.visible, "closing restores touch controls")
	for phase: String in ["dawn", "day", "dusk", "night"]:
		game.settings.put("time", phase)
		await _steps(5)
		_check(game.sky.phase() == phase, "time " + phase)
	for weather: String in ["clear", "cloudy", "rain", "petals"]:
		game.settings.put("weather", weather)
		await _steps(5)
		_check(game.sky.weather == weather, "weather " + weather)
	await _fuzz(game, player)
	quit(1 if _failed else 0)
	if not _failed:
		print("TEST_FEATURES PASSED")


func _settings() -> void:
	var path: String = "user://settings_test.json"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"time":"sunset","button_scale":9.0,"music":0.3,"mirrored":"yes"}')
	file.close()
	var loaded := GameSettings.new()
	loaded.load_file(path)
	_check(loaded.value("time") == "auto", "bad choice falls back")
	_check(is_equal_approx(loaded.value("button_scale"), 1.3), "range clamped")
	_check(is_equal_approx(loaded.value("music"), 0.3) and loaded.value("mirrored") == false, "good value kept, wrong type ignored")
	loaded.step("weather", -1)
	var again := GameSettings.new()
	again.load_file(path)
	_check(again.value("weather") == "petals", "setting persisted")
	DirAccess.remove_absolute(path)


func _fuzz(game: Gameplay, player: Player) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 2026
	var seen: Dictionary = {}
	var broken: String = ""
	var pool: Vector3 = game.pool.global_position
	for round_index: int in 60:
		var spot: Vector3 = [pool + Vector3(0, 6, 0), pool + Vector3(0, -2, 0), _scene.world.point("spawn") + Vector3.UP, Vector3(random.randf_range(-60, 60), random.randf_range(5, 40), random.randf_range(-60, 60))][round_index % 4]
		player.velocity = Vector3(random.randf_range(-12, 12), random.randf_range(-15, 8), random.randf_range(-12, 12))
		player.global_position = spot
		for action: int in 8:
			player.intent.move = Vector2(random.randf_range(-1, 1), random.randf_range(-1, 1))
			player.intent.climb = float(random.randi_range(-1, 1))
			player.intent.thrust = random.randf() < 0.3
			player.camera_yaw = random.randf_range(-PI, PI)
			match random.randi_range(0, 4):
				0:
					player.intent.request_jump()
				1:
					player.intent.request_takeoff()
				2:
					player.intent.request_toggle_wing()
				3:
					player.intent.request_flap()
			await _steps(random.randi_range(1, 20))
			seen[player.state] = true
			if not player.global_position.is_finite() or not player.velocity.is_finite() or player.velocity.length() > 60.0 or player.global_position.y < -120.0:
				broken = "%s %s state %d" % [player.global_position, player.velocity, player.state]
			if player.in_water() and player.water == null:
				broken = "water state without water"
		if round_index % 5 == 0:
			player.intent.release_all()
			await _steps(120)
			seen[player.state] = true
	player.intent.release_all()
	_check(broken == "", "random input keeps the traveler sane " + broken)
	_check(seen.size() == 7, "random input visited every state %s" % [seen.keys()])


func _steps(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("OK ", label)
	else:
		_failed = true
		print("FAIL ", label)
