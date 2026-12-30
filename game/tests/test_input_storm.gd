extends Persona

const PATH: String = "user://persona/storm.json"
const SEEDS: Array[int] = [11, 12, 13, 14]
const ROUNDS: int = 420
const KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_C, KEY_F, KEY_E, KEY_B, KEY_I, KEY_M, KEY_J, KEY_K, KEY_O, KEY_G, KEY_H, KEY_R, KEY_X, KEY_TAB, KEY_ESCAPE]
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1000, 750), Vector2i(2340, 1080)]

var _random := RandomNumberGenerator.new()
var _fingers: Dictionary = {}
var _keys: Dictionary = {}
var _slides: int = 0
var _log: Array = []


func _initialize() -> void:
	title = "TEST_INPUT_STORM"
	limit_ms = 560000
	_run()


func _run() -> void:
	wipe(PATH)
	await open(PATH)
	game.discovery.add(ShapeIsle.RECORD, ShapeIsle.TITLE, "島嶼")
	for kind: String in ["wood", "stone", "soil"]:
		for i: int in 12:
			game.inventory.add(kind, {"origin": "home"})
	var chosen: Array = SEEDS
	var given: String = OS.get_environment("STORM_SEEDS")
	if given != "":
		chosen = Array(given.split(",")).map(func(part: String) -> int: return int(part))
	for number: int in chosen:
		await _storm(number)
	finish()


func _places() -> Array[Vector3]:
	var pond: Vector3 = game.fishing.quiet_spot()
	return [scene.world.point("spawn"), game.shape.landing_point(), game.pool.global_position + Vector3(0.0, 1.0, 0.0), scene.world.core_room.way()[-1], pond + Vector3.UP if pond.is_finite() else scene.world.point("spawn")]


func _point() -> Vector2:
	var view: Vector2 = root.get_visible_rect().size
	match _random.randi() % 6:
		0:
			return scene.touch.get_primary_center()
		1:
			return scene.touch.get_wing_center()
		2:
			return scene.touch.get_context_center()
		3:
			var shown: Array = hud._buttons.filter(func(button: Button) -> bool: return button.is_visible_in_tree() and button != hud._menu.entries["quit"] and button != hud._menu.leave_button)
			shown = shown.filter(func(button: Button) -> bool: return not hud._settings_panel.is_ancestor_of(button) or button == hud._settings_panel.close_button)
			if not shown.is_empty():
				return (shown[_random.randi() % shown.size()] as Button).get_global_rect().get_center()
		4:
			return Vector2(_random.randf_range(0.0, view.x * 0.45), _random.randf_range(view.y * 0.4, view.y))
	return Vector2(_random.randf_range(0.0, view.x), _random.randf_range(0.0, view.y))


func _allowed(at: Vector2) -> bool:
	var button: Button = hud._button_at(at)
	if button == null:
		return true
	if button in [hud._menu.entries["quit"], hud._menu.leave_button]:
		return false
	return not hud._settings_panel.is_ancestor_of(button) or button == hud._settings_panel.close_button


func _act() -> void:
	var what: int = _random.randi() % 20
	var index: int = _random.randi() % 4
	if what < 7:
		var at: Vector2 = _point()
		if _fingers.has(index):
			finger(index, _fingers[index], false)
			_fingers.erase(index)
			_log.append("up %d" % index)
		elif _allowed(at):
			finger(index, at, true)
			_fingers[index] = at
			_log.append("down %d %s" % [index, at.round()])
	elif what < 11 and _fingers.has(index):
		var by := Vector2(_random.randf_range(-160.0, 160.0), _random.randf_range(-160.0, 160.0))
		_fingers[index] += by
		swipe(index, _fingers[index], by)
		_log.append("move %d %s" % [index, by.round()])
	elif what < 16:
		var code: Key = KEYS[_random.randi() % KEYS.size()]
		var on: bool = not _keys.has(code)
		key_down(code, on)
		if on:
			_keys[code] = true
		else:
			_keys.erase(code)
		_log.append("key %s %s" % [OS.get_keycode_string(code), on])
	elif what == 16:
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_fingers.clear()
		for code: Key in _keys:
			key_down(code, false)
		_keys.clear()
		_log.append("focus out")
	elif what == 17 and _random.randf() < 0.4:
		root.size = SIZES[_random.randi() % SIZES.size()]
		_log.append("size %s" % root.size)
	elif what == 18 and _random.randf() < 0.3:
		var places: Array[Vector3] = _places()
		var spot: int = _random.randi() % places.size()
		game.land_safely(places[spot])
		_log.append("travel %d" % spot)
	elif what == 19 and _random.randf() < 0.5:
		hud._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		_log.append("back")


func _solid(at: Vector3, radius: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at
	query.collision_mask = 1
	var skipped: Array[RID] = [player.get_rid()]
	skipped.append_array(scene.follow._veil.passed)
	query.exclude = skipped
	return not scene.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _wrong() -> String:
	var why: String = sound()
	if why != "":
		return why
	var open_page: bool = hud.overlay_open()
	if open_page == scene.touch.visible:
		return "面板與觸控層同時生效"
	if scene.desktop.blocked != open_page:
		return "鍵盤鎖定與面板不一致"
	if hud._current != null and (not hud._current.visible or hud._settings_panel.visible or hud._instrument.visible):
		return "面板互相覆蓋"
	var shown: Array = [hud._menu, hud._map, hud._bag_panel, hud._codex, hud._story, hud._life, hud._shape].filter(func(panel: Control) -> bool: return panel.visible)
	if shown.size() > 1 or (shown.size() == 1 and shown[0] != hud._current):
		return "頁面顯示不一致"
	if not is_equal_approx(Engine.time_scale, MenuPanel.WORLD_SCALE if shown.size() == 1 else 1.0):
		return "時間倍率 %f" % Engine.time_scale
	if open_page and (player.intent.move != Vector2.ZERO or player.intent.thrust or player.intent.climb != 0.0):
		return "面板開啟時旅人仍有輸入"
	if game.shape.land_world.helm.throttle != 0.0 and not game.shape.land_world.helm.is_sailing() and not hud._shape.visible:
		return "關閉面板後仍在駕駛"
	if game.fishing.reeling and hud._held.values().all(func(button: Button) -> bool: return button != hud._context) and not _keys.has(KEY_E):
		return "沒有按住仍在收線"
	if build.active and game.fishing.is_busy():
		return "建造與釣魚同時進行"
	if scene.touch._flying != player.is_flying() or scene.touch._swimming != (player.state == Player.State.SWIM) or scene.touch._diving != (player.state == Player.State.DIVE) or scene.touch._open_wing != (player.state == Player.State.OPEN_WING):
		return "觸控層與旅人狀態不一致"
	if scene.desktop._flying != player.is_flying() or scene.desktop._swimming != scene.touch._swimming or scene.desktop._diving != scene.touch._diving:
		return "鍵盤層與旅人狀態不一致"
	if player.intent.climb != 0.0 and not player.is_flying() and player.state != Player.State.DIVE:
		return "地面仍有升降輸入"
	if player.global_position.y < player.soft_floor - 25.0:
		return "掉出世界 %s" % player.global_position
	if _solid(player.global_position + Vector3.UP * 0.85, 0.2) and not player.is_climbing():
		return "旅人陷入地形 %s" % player.global_position
	var lens: Camera3D = scene.follow._camera
	var target: Vector3 = player.global_position + Vector3.UP * scene.follow.target_height
	if lens.global_position.distance_to(target) > 14.0:
		return "鏡頭離太遠 %.1f" % lens.global_position.distance_to(target)
	if lens.global_position.distance_to(target) > 0.5 and _solid(lens.global_position, 0.05):
		return "鏡頭在地形內 %s" % lens.global_position
	return ""


func _storm(number: int) -> void:
	_random.seed = number
	_log.clear()
	var bad: Array = []
	for i: int in ROUNDS:
		for turn: int in _random.randi_range(1, 3):
			_act()
		for frame: int in _random.randi_range(1, 14):
			await physics_frame
			await process_frame
		await physics_frame
		var why: String = _wrong()
		if why != "":
			bad.append([i, why, _log.slice(-12)])
			break
	check("亂數輸入 %d 每步狀態一致" % number, bad.is_empty(), bad)
	for index: int in _fingers:
		finger(index, _fingers[index], false)
	_fingers.clear()
	for code: Key in _keys:
		key_down(code, false)
	_keys.clear()
	await steps(3)
	for i: int in 14:
		if game.fishing.phase == FishingSystem.Phase.CAUGHT:
			game.fishing.keep()
		if not hud.overlay_open() and not build.active:
			break
		hud.go_back()
		await steps(2)
	await steps(20)
	check("亂數輸入 %d 放開後回到遊戲" % number, not hud.overlay_open() and not build.active and scene.touch._owners.is_empty() and hud._held.is_empty() and player.intent.move == Vector2.ZERO and not player.intent.thrust and player.intent.climb == 0.0, [hud.overlay_open(), build.active, scene.touch._owners, hud._held, player.intent.move, player.intent.climb])
	var lit: Array = hud._buttons.filter(func(button: Button) -> bool: return button.get_meta(&"held", false)).map(func(button: Button) -> String: return button.accessibility_name + button.text)
	check("亂數輸入 %d 沒有按鈕停在按下" % number, lit.is_empty(), lit)
	game._place_player(scene.world.point("spawn") + Vector3.UP * 0.1, 0.0, false)
	await steps(20)
	var start: Vector3 = player.global_position
	key_down(KEY_W, true)
	await steps(30)
	key_down(KEY_W, false)
	await steps(4)
	check("亂數輸入 %d 之後仍可走動" % number, player.global_position.distance_to(start) > 1.0, [player.state, player.global_position.distance_to(start)])
	root.size = VIEW
	await steps(3)
