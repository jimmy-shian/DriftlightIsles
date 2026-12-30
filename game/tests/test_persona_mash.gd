extends Persona

const KEYS: Array[Key] = [KEY_B, KEY_B, KEY_I, KEY_M, KEY_J, KEY_K, KEY_O, KEY_E, KEY_R, KEY_ENTER, KEY_ENTER, KEY_X, KEY_G, KEY_H, KEY_Z, KEY_TAB, KEY_ESCAPE, KEY_SPACE, KEY_F]
const HOLDS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_C]
const ROUNDS: int = 260

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	title = "TEST_PERSONA_MASH"
	_run()


func _run() -> void:
	for user: int in 3:
		wipe("user://persona/mash%d.json" % user)
		await open("user://persona/mash%d.json" % user)
		for kind: String in ["wood", "stone", "soil", "flower", "quartz"]:
			for i: int in 12:
				game.inventory.add(kind, {"origin": "home"})
		_random.seed = 100 + user
		await _user(user)
		scene.queue_free()
		await steps(4)
	finish()


func _user(user: int) -> void:
	var bad: Array = []
	var visits: Array[Vector3] = [scene.world.point("spawn"), game.shape.landing_point(), game.world.isles.center("wetland") + Vector3(0, 6, 0)]
	await put(visits[user] + Vector3.UP * 0.5)
	for i: int in ROUNDS:
		var what: int = _random.randi() % 10
		if what < 5:
			await key(KEYS[_random.randi() % KEYS.size()], _random.randi_range(1, 3))
		elif what < 7:
			await tap(Vector2(_random.randf_range(0, 1280), _random.randf_range(0, 720)), _random.randi_range(1, 3))
		elif what < 8:
			await _chip()
		else:
			await _hold()
		var why: String = sound()
		if why != "":
			bad.append([i, why])
			break
		if hud.overlay_open() and hud.touch.visible:
			bad.append([i, "面板開著時觸控仍可用"])
		if hud._settings_panel.visible and hud._current != null:
			bad.append([i, "兩個面板同時開啟"])
		if bad.size() > 3:
			break
	check("玩家 %d 亂按 %d 輪狀態正常" % [user + 1, ROUNDS], bad.is_empty(), bad)
	for code: Key in HOLDS:
		key_down(code, false)
	for i: int in 12:
		if not hud.overlay_open() and not build.active:
			break
		hud.go_back()
		await steps(2)
	if game.fishing.phase == FishingSystem.Phase.CAUGHT:
		game.fishing.keep()
	check("玩家 %d 能從任何畫面退回遊戲" % (user + 1), not hud.overlay_open() and not build.active, [hud.overlay_open(), build.active])
	await steps(60)
	check("玩家 %d 沒有卡住的輸入" % (user + 1), player.intent.move == Vector2.ZERO and not player.intent.thrust and player.intent.climb == 0.0 and hud._held.is_empty(), [player.intent.move, player.intent.thrust, player.intent.climb])
	check("玩家 %d 可以存檔" % (user + 1), game.save())
	var first: Dictionary = world_state()
	await reopen()
	var next: Dictionary = world_state()
	var moved: Array = []
	for name: String in first:
		if next.get(name) != first[name]:
			moved.append(name)
	check("玩家 %d 重開後內容一致" % (user + 1), moved.is_empty(), moved)


func _chip() -> void:
	if not build.active:
		return
	var shown: Array = hud._chips.values().filter(func(button: Button) -> bool: return button.is_visible_in_tree())
	if not shown.is_empty():
		await press(shown[_random.randi() % shown.size()], _random.randi_range(1, 2))


func _hold() -> void:
	var code: Key = HOLDS[_random.randi() % HOLDS.size()]
	scene.follow.yaw = _random.randf() * TAU
	key_down(code, true)
	await steps(_random.randi_range(5, 45))
	key_down(code, false)
