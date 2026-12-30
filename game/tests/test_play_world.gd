extends SceneTree

const SAVE: String = "user://test_play_world.json"
const BLOCKER: String = "user://test_play_blocker"
const CRUISE: float = 70.0

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	await _open(false, SaveStore.DEFAULT_PATH)
	await _pond()
	await _instrument()
	await _journeys()
	await _sky_pool()
	await _safety()
	await _close()
	await _saving()
	_wipe()
	print("TEST_PLAY_WORLD ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _open(persist: bool, path: String) -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = persist
	_scene.save_path = path
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	await _steps(45)


func _close() -> void:
	_scene.queue_free()
	await _steps(5)


func _wipe() -> void:
	for path: String in [SAVE, SAVE + ".bak", SAVE + ".tmp", BLOCKER]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _put(at: Vector3) -> void:
	_player.intent.release_all()
	_player.velocity = Vector3.ZERO
	_player._set_state(Player.State.GROUND)
	_player.global_position = at


func _ground(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120.0, at.z), Vector3(at.x, -90.0, at.z), 1)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func _toward(goal: Vector3, frames: int, near: float = 0.8) -> bool:
	for i: int in frames:
		var way: Vector3 = goal - _player.global_position
		way.y = 0.0
		if way.length() < near:
			_player.intent.release_all()
			return true
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		await physics_frame
	_player.intent.release_all()
	return false


func _pond() -> void:
	var pond: PondWater = _scene.world.pond
	var deep: Array[Vector3] = []
	for x: int in range(-28, 36, 2):
		for z: int in range(-46, 2, 2):
			var at := Vector3(x, 0.0, z)
			if pond.over_water(at) and pond.depth_at(at) > 1.6:
				deep.append(at)
	_check("home pond has swimmable water", deep.size() > 20, deep.size())
	if deep.is_empty():
		return
	var middle: Vector3 = deep[deep.size() / 2]
	_put(middle + Vector3.UP * 0.2)
	await _steps(120)
	_check("home pond swim", _player.state == Player.State.SWIM, [_player.state, _player.global_position])
	_player.intent.request_jump()
	await _steps(30)
	_check("home pond dive", _player.state == Player.State.DIVE and _player.global_position.y < -0.9, [_player.state, _player.global_position])
	_player.intent.climb = 1.0
	await _steps(90)
	_player.intent.release_all()
	_check("home pond surfaces", _player.state == Player.State.SWIM, [_player.state, _player.global_position])
	var exits: int = 0
	var stuck: Array = []
	for i: int in 8:
		var way := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
		var bank: Vector3 = Vector3.INF
		for step: int in range(1, 90):
			var probe: Vector3 = middle + way * step * 0.5
			if not pond.over_water(probe):
				var high: float = _ground(probe + way * 1.5)
				if high > -0.3 and high < 3.0:
					bank = probe + way * 1.5
				break
		if not bank.is_finite():
			continue
		exits += 1
		_put(middle + Vector3.DOWN * 0.8)
		await _steps(60)
		if not await _climb_out(bank):
			stuck.append([i, _player.state, _player.global_position, bank])
	_check("swim out onto the banks", exits >= 4 and stuck.is_empty(), [exits, stuck])
	var shore: Array[Vector3] = []
	for x: int in range(-28, 36, 3):
		for z: int in range(-46, 2, 3):
			var high: float = _ground(Vector3(x, 0.0, z))
			if high > -0.9 and high < 0.3:
				shore.append(Vector3(x, high, z))
	var offered: int = 0
	var silent: Array = []
	for i: int in mini(shore.size(), 12):
		var at: Vector3 = shore[i * shore.size() / mini(shore.size(), 12)]
		_put(at + Vector3.UP * 0.1)
		await _steps(30)
		await process_frame
		if _player.state != Player.State.GROUND:
			continue
		if _game.hud.context_kind == "fishing":
			offered += 1
		else:
			silent.append([_player.global_position, _game.fishing.is_near()])
	_check("fishing button on low banks", offered >= 3 and silent.is_empty(), [shore.size(), offered, silent])


func _climb_out(bank: Vector3) -> bool:
	for i: int in 2400:
		var way: Vector3 = bank - _player.global_position
		way.y = 0.0
		if _player.state == Player.State.GROUND and not _scene.world.pond.over_water(_player.global_position):
			_player.intent.release_all()
			return true
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		if i % 40 == 39 and _player.state == Player.State.GROUND:
			_player.intent.request_jump()
		await physics_frame
	_player.intent.release_all()
	return false


func _instrument() -> void:
	var at: Vector3 = _game.hud.instrument_point
	_check("instrument placed", at.is_finite(), at)
	_put(_scene.world.point("spawn") + Vector3.UP * 0.2)
	await _steps(20)
	var arrived: bool = await _toward(at, 600, 1.6)
	await _steps(20)
	await process_frame
	_check("走到琴台不自動拿出樂器", arrived and _game.hud.context_kind != "instrument", _player.global_position)
	_game.inventory.hold("sky_lyre")
	await _steps(5)
	_check("拿出豎琴後可演奏", _game.hud.context_kind == "instrument", _game.hud.context_kind)
	_game.hud.open_instrument()
	await _steps(5)
	_check("instrument opens", _game.hud.instrument().visible and not _scene.touch.visible)
	_game.hud.go_back()
	await _steps(5)
	_check("instrument closes", not _game.hud.instrument().visible and _scene.touch.visible)
	_game.inventory.hold("")


func _fly(label: String, goal: Vector3, land: bool = true) -> void:
	_player.intent.release_all()
	_player.intent.request_takeoff()
	await _steps(30)
	var height: float = maxf(maxf(goal.y, _player.global_position.y) + 25.0, CRUISE)
	_player.intent.climb = 1.0
	for i: int in 3600:
		if _player.global_position.y >= height:
			break
		await physics_frame
	_player.intent.climb = 0.0
	var way: Vector3 = goal - _player.global_position
	_player.camera_yaw = atan2(-way.x, -way.z)
	_player.intent.move = Vector2(0, 1)
	await _steps(30)
	_player.intent.request_toggle_wing()
	_player.intent.thrust = true
	var frames: int = 0
	while frames < 6000:
		way = goal - _player.global_position
		var flat: float = Vector2(way.x, way.z).length()
		if flat < 14.0:
			break
		var turn: float = wrapf(atan2(-way.x, -way.z) - atan2(-_player.velocity.x, -_player.velocity.z), -PI, PI)
		var aim: float = CRUISE if flat > 130.0 else goal.y + 16.0
		var wanted: float = (aim - _player.global_position.y) / maxf(minf(flat, 60.0), 1.0)
		_player.intent.move = Vector2(clampf(-turn * 2.0, -1.0, 1.0), clampf(wanted * 3.0, -1.0, 1.0))
		await physics_frame
		frames += 1
	_player.intent.release_all()
	_player.intent.request_toggle_wing()
	await _steps(90)
	for i: int in 1800:
		way = goal - _player.global_position
		if Vector2(way.x, way.z).length() < 1.0:
			break
		_player.camera_yaw = atan2(-way.x, -way.z)
		_player.intent.move = Vector2(0, 1)
		_player.intent.climb = 1.0 if _player.global_position.y < goal.y + 10.0 else 0.0
		await physics_frame
	_player.intent.release_all()
	await _steps(60)
	if not land:
		return
	_player.intent.climb = -1.0
	for i: int in 1500:
		if not _player.is_flying():
			break
		await physics_frame
	_player.intent.release_all()
	await _steps(45)
	_check(label + " arrive and land", _player.state == Player.State.GROUND and _player.is_on_floor() and Vector2(_player.global_position.x - goal.x, _player.global_position.z - goal.z).length() < 6.0, [_player.state, _player.global_position, goal])


func _journeys() -> void:
	var spawn: Vector3 = _scene.world.point("spawn")
	var isles: OuterIsles = _scene.world.isles
	var places: Dictionary = {"forest": _scene.world.point("isle_landing")}
	for row: Dictionary in isles.rows:
		places[row["id"]] = isles.spot(row["id"], "landing")
	for id: String in places:
		_put(spawn + Vector3.UP * 0.2)
		await _steps(30)
		await _fly(id, places[id])
		var from: Vector3 = _player.global_position
		var moved: float = 0.0
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			_put(from + Vector3.UP * 0.05)
			await _steps(5)
			await _toward(from + side * 6.0, 180)
			moved = maxf(moved, Vector2(_player.global_position.x - from.x, _player.global_position.z - from.z).length())
		_check(id + " walk around", moved > 4.0 and _player.global_position.y > from.y - 6.0, moved)
		_put(from + Vector3.UP * 0.05)
		await _steps(30)
		await _fly(id + " back home", spawn)


func _sky_pool() -> void:
	var pool: Vector3 = Gameplay.POOL_AT
	_put(_scene.world.point("spawn") + Vector3.UP * 0.2)
	await _steps(30)
	await _fly("sky pool", pool, false)
	_player.intent.climb = -1.0
	for i: int in 900:
		if _player.in_water():
			break
		await physics_frame
	_player.intent.release_all()
	await _steps(90)
	_check("sky pool swim", _player.state == Player.State.SWIM, [_player.state, _player.global_position])
	_player.intent.request_jump()
	await _steps(60)
	_check("sky pool dive", _player.state == Player.State.DIVE, [_player.state, _player.global_position])
	_player.intent.climb = 1.0
	await _steps(150)
	_player.intent.release_all()
	_player.intent.request_takeoff()
	await _steps(60)
	_check("leap out of sky pool", _player.is_flying() and _player.global_position.y > pool.y, [_player.state, _player.global_position])


func _safety() -> void:
	_put(_scene.world.point("spawn") + Vector3.UP * 0.1)
	await _steps(60)
	_put(Vector3(200.0, _player.safe_point.y, 0.0))
	_player._set_state(Player.State.JUMP)
	_player.intent.move = Vector2(0.0, 1.0)
	var fastest: float = 0.0
	var frames: int = 0
	while frames < 300 and _player.stranded == Player.Stranded.NONE:
		await physics_frame
		frames += 1
		fastest = minf(fastest, _player.velocity.y)
	_check("terminal fall speed", fastest >= -_player.max_fall_speed - 0.01, fastest)
	_check("caught within 2 s", frames <= 120, frames / 60.0)
	await _steps(60)
	var hung: Vector3 = _player.global_position
	_check("held stick does not fly off at once", _player.state == Player.State.CLOSED_HOVER and _player.stranded == Player.Stranded.CAUGHT, [_player.state, _player.stranded])
	_player.intent.move = Vector2.ZERO
	await _steps(120)
	_check("stays hovering, never carried away", _player.global_position.distance_to(hung) < 0.1 and _player.stranded == Player.Stranded.CAUGHT, [_player.global_position, hung])
	var button: Button = _game.hud._return
	var big: Vector2 = button.size
	_check("return button offered", button.is_visible_in_tree() and button.text == "回到平台", button.size)
	_player.intent.climb = 1.0
	await _steps(20)
	_player.intent.climb = 0.0
	await _steps(5)
	_check("button shrinks once the player flies", _player.stranded == Player.Stranded.FLYING and button.is_visible_in_tree() and button.size.x < big.x * 0.5 and button.size.y >= 96.0, button.size)
	_game.hud.toggle_settings()
	await _steps(3)
	_check("button waits behind panels", not button.is_visible_in_tree())
	_game.hud.toggle_settings()
	await _steps(3)
	button.pressed.emit()
	await _steps(45)
	_check("button returns to the platform", _player.is_on_floor() and _player.global_position.distance_to(_scene.world.point("spawn")) < 2.0 and not button.is_visible_in_tree(), _player.global_position)
	_put(Vector3(185.0, 20.0, 0.0))
	_player._set_state(Player.State.JUMP)
	await _steps(150)
	_check("caught again", _player.stranded == Player.Stranded.CAUGHT)
	_player.global_position = _scene.world.point("spawn") + Vector3.UP * 3.0
	_player._hover_anchor = _player.global_position
	_player.intent.climb = -1.0
	await _steps(120)
	_player.intent.release_all()
	await _steps(5)
	_check("landing removes the button", _player.is_on_floor() and _player.stranded == Player.Stranded.NONE and not button.is_visible_in_tree(), [_player.state, _player.stranded])
	_game.return_to_safety()
	await _steps(45)
	_check("return to safety", _player.is_on_floor() and _player.global_position.distance_to(_scene.world.point("spawn")) < 2.0, _player.global_position)


func _saving() -> void:
	await _open(true, SAVE)
	var isles: OuterIsles = _scene.world.isles
	var landing: Vector3 = isles.spot("coldland", "landing")
	_put(landing + Vector3.UP * 0.5)
	await _steps(60)
	var stood: Vector3 = _player.global_position
	_check("save succeeds", _game.save() and not _game.save_failed)
	await _close()
	await _open(true, SAVE)
	_check("position restored", _player.global_position.distance_to(stood) < 0.5 and _player.is_on_floor(), [_player.global_position, stood])
	_put(stood + Vector3.UP * 20.0)
	_player.intent.request_takeoff()
	await _steps(120)
	var hung: Vector3 = _player.global_position
	_game.save()
	await _close()
	await _open(true, SAVE)
	_check("flight restored", _player.is_flying() and _player.global_position.distance_to(hung) < 3.0, [_player.state, _player.global_position, hung])
	var block := FileAccess.open(BLOCKER, FileAccess.WRITE)
	block.store_string("x")
	block.close()
	_game.save_path = BLOCKER + "/save.json"
	_check("failed save reported", not _game.save() and _game.save_failed and (_game.get_node("SaveWarning") as CanvasLayer).visible)
	_game.save_path = SAVE
	_check("save recovers", _game.save() and not (_game.get_node("SaveWarning") as CanvasLayer).visible)
	await _close()
