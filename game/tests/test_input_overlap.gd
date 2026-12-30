extends Persona

const PATH: String = "user://persona/overlap.json"


func _initialize() -> void:
	title = "TEST_INPUT_OVERLAP"
	_run()


func _run() -> void:
	wipe(PATH)
	await open(PATH)
	await _ride_from_panel()
	await _return_in_air()
	await _helm_fingers()
	await _notice_by_touch()
	await _resize_in_flight()
	await _slow_frame_tap()
	await _short_key()
	await _under_platform()
	await _camera_after_travel()
	finish()


func _ready_on_ground() -> void:
	scene.touch.release_all()
	for i: int in 6:
		if hud.overlay_open():
			hud.go_back()
	if build.active:
		hud.toggle_build()
	await put(scene.world.point("spawn") + Vector3.UP * 0.1)
	await steps(20)


func _ride_from_panel() -> void:
	var life: LifeSystem = game.life
	for i: int in 200:
		if life.companions.ready_to_live():
			break
		await steps(2)
	var crane: Wildlife.Animal = null
	for animal: Wildlife.Animal in life.companions.wildlife.animals:
		if animal.kind == "crane":
			crane = animal
			break
	if not check("找得到鶴", crane != null):
		return
	await put(crane.at + Vector3(1.0, 0.5, 0.0))
	var id: String = life.name_wild(crane, "晚風")
	await _ready_on_ground()
	check("鶴來到身邊", life.command(id, "follow") == "")
	await steps(10)
	hud._open_page(hud._life)
	hud._life.pick(id)
	hud._life._mount()
	await steps(90)
	check("從面板騎乘後留在鶴背上", life.companions.riding == id and player.is_flying(), [life.companions.riding, player.state])
	if life.companions.riding != id:
		life.companions.mount(id)
		await steps(60)
	player.intent.request_toggle_wing()
	await steps(20)
	hud._open_page(hud._life)
	hud._life.pick(id)
	hud._life._dismount()
	await steps(20)
	check("從面板離乘後收合斗篷", player.state in [Player.State.CLOSED_MOVE, Player.State.CLOSED_HOVER], player.state)
	life.command(id, "stored")


func _slab(at: Vector3, size: Vector3) -> StaticBody3D:
	var slab := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	slab.add_child(shape)
	slab.position = at
	scene.add_child(slab)
	return slab


func _return_in_air() -> void:
	await _ready_on_ground()
	var spawn: Vector3 = scene.world.point("spawn")
	var slab := _slab(spawn, Vector3(40.0, 12.0, 40.0))
	await steps(4)
	hud._open_page(hud._map)
	hud._map._to_safety()
	var high: float = player.global_position.y
	await steps(60)
	check("落點被擋時從地圖返回會懸停", player.is_flying() and player.global_position.y > high - 0.5, [player.state, player.global_position.y - high])
	slab.free()
	await steps(4)


func _helm_fingers() -> void:
	await _ready_on_ground()
	await put(game.shape.landing_point() + Vector3.UP * 0.3)
	hud._open_page(hud._shape)
	await steps(4)
	var helm: LabHelm = game.shape.land_world.helm
	var ahead: Vector2 = hud._shape.actions["forward"].get_global_rect().get_center()
	var right: Vector2 = hud._shape.actions["right"].get_global_rect().get_center()
	finger(0, ahead, true)
	await steps(3)
	check("按住前進時島嶼前進", helm.throttle == 1.0, helm.throttle)
	finger(1, right, true)
	await steps(3)
	check("第二指改為右轉", helm.turn == 1.0, helm.turn)
	finger(1, right, false)
	await steps(3)
	check("第二指放開後第一指仍有效", helm.throttle == 1.0 and helm.turn == 0.0, [helm.throttle, helm.turn])
	finger(1, right, true)
	await steps(3)
	finger(0, ahead, false)
	await steps(3)
	check("第一指先放開時第二指仍有效", helm.turn == 1.0 and helm.throttle == 0.0, [helm.throttle, helm.turn])
	finger(1, right, false)
	await steps(3)
	check("全部放開後停駐", helm.turn == 0.0 and helm.throttle == 0.0, [helm.throttle, helm.turn])
	finger(0, ahead, true)
	await steps(3)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await steps(3)
	check("失去焦點時停止駕駛", helm.throttle == 0.0, helm.throttle)
	finger(0, ahead, false)
	hud.go_back()
	helm.cancel()
	await steps(3)


func _notice_by_touch() -> void:
	await _ready_on_ground()
	game._announce(Gameplay.SAVE_BACKUP)
	await steps(6)
	var dialog: AcceptDialog = game.get_node("SaveNotice")
	var at: Vector2 = Vector2(dialog.position) + dialog.get_ok_button().get_global_rect().get_center()
	await tap(at)
	await steps(4)
	check("存檔提示可以用手指關閉", not is_instance_valid(dialog) or dialog.is_queued_for_deletion())
	var start: Vector3 = player.global_position
	finger(0, Vector2(220.0, 500.0), true)
	swipe(0, Vector2(220.0, 370.0), Vector2(0.0, -130.0))
	await steps(30)
	finger(0, Vector2(220.0, 370.0), false)
	check("關閉後可以走動", player.global_position.distance_to(start) > 0.5, player.global_position.distance_to(start))
	if is_instance_valid(dialog):
		dialog.queue_free()
		await steps(2)


func _resize_in_flight() -> void:
	root.size = Vector2i(1600, 900)
	await _ready_on_ground()
	player.intent.request_takeoff()
	await steps(40)
	finger(0, scene.touch.get_primary_center(), true)
	await steps(5)
	check("按住主鈕上升", player.intent.climb == 1.0, player.intent.climb)
	var from: Vector2 = scene.touch.get_primary_center()
	root.size = Vector2i(900, 900)
	await steps(4)
	swipe(0, from + Vector2(0.0, 220.0), Vector2(0.0, 1.0))
	await steps(3)
	check("畫面尺寸改變不會變成下降", player.intent.climb >= 0.0, player.intent.climb)
	finger(0, from, false)
	root.size = VIEW
	await steps(4)
	check("恢復尺寸後沒有殘留輸入", player.intent.climb == 0.0 and scene.touch._owners.is_empty(), player.intent.climb)


func _slow_frame_tap() -> void:
	await _ready_on_ground()
	hud.toggle_build()
	build.begin(BuildCatalog.ORDER[0])
	await steps(4)
	var ahead: Vector3 = -player.get_viewport().get_camera_3d().global_basis.z
	var at: Vector2 = player.get_viewport().get_camera_3d().unproject_position(player.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 3.0)
	finger(0, at, true)
	OS.delay_msec(450)
	await process_frame
	finger(0, at, false)
	await steps(3)
	check("畫面卡頓時點地面仍有效", build._fixed)
	build.cancel()
	hud.toggle_build()


func _short_key() -> void:
	await _ready_on_ground()
	var jumps: Array[int] = [0]
	var count := func(state: Player.State) -> void: jumps[0] += int(state == Player.State.JUMP)
	player.state_changed.connect(count)
	key_down(KEY_SPACE, true)
	key_down(KEY_SPACE, false)
	await steps(6)
	check("同一格內按放空白鍵仍會跳", jumps[0] == 1, jumps[0])
	player.state_changed.disconnect(count)
	await _ready_on_ground()
	player.intent.request_takeoff()
	await steps(40)
	key_down(KEY_F, true)
	key_down(KEY_F, false)
	await steps(6)
	check("同一格內按放 F 仍會展翼", player.state == Player.State.OPEN_WING, player.state)


func _under_platform() -> void:
	await _ready_on_ground()
	var pool: PondWater = scene.world.pond
	var at: Vector3 = Vector3.INF
	var most: float = 0.0
	for cell: Vector2i in pool._cells:
		var spot := Vector3(cell.x * PondWater.CELL, pool.surface_y(), cell.y * PondWater.CELL)
		if pool.depth_at(spot) > most and pool.depth_at(spot) < PondWater.PROBE_DEPTH:
			most = pool.depth_at(spot)
			at = spot
	await put(at + Vector3.DOWN * 0.85)
	await steps(10)
	check("在池中游泳", player.state == Player.State.SWIM, player.state)
	player.intent.request_jump()
	player.intent.climb = -1.0
	await steps(40)
	check("已經下潛", player.state == Player.State.DIVE and player.immersion() > 2.0, [player.state, player.immersion()])
	var deck := _slab(at + Vector3.DOWN * 0.4, Vector3(4.0, 0.3, 4.0))
	var seen: Dictionary = {}
	for i: int in 60:
		await physics_frame
		seen[player.state] = true
	check("水中平台下方仍在潛水", seen.keys() == [Player.State.DIVE], seen.keys())
	player.intent.climb = 0.0
	deck.free()


func _camera_after_travel() -> void:
	await _ready_on_ground()
	var far: float = 0.0
	for at: Vector3 in [scene.world.isles.center("wetland") + Vector3.UP * 6.0, scene.world.point("spawn") + Vector3.UP * 0.1]:
		game._place_player(at, 0.0, false)
		for i: int in 20:
			await process_frame
			far = maxf(far, scene.follow._camera.global_position.distance_to(player.global_position))
	check("傳送後鏡頭留在旅人身邊", far < 12.0, far)
