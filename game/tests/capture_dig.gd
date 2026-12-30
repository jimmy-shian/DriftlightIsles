extends SceneTree

const SIZE := Vector2i(1600, 900)

var _scene: MilestoneOne
var _out: String
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	_scene.get_node("Meter").visible = false
	await _wait(60)
	var dig: DigSystem = _scene.gameplay.dig
	var player: Player = _scene.player
	while not dig.ores.grown:
		await physics_frame
	await _settle(dig)
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.touch.visible = false
	_scene.gameplay.hud.visible = false
	_scene.gameplay.hints.visible = false
	_camera = _scene.follow.get_node("Camera3D")
	_camera.fov = 50.0
	var spot: Vector3 = _find(dig, _scene.world.point("spawn"))
	await _view("grass", dig, spot)
	print("FPS_BASE")
	for i: int in 3:
		var side: Vector3 = spot + Vector3(2.4 * (i + 1), 0.0, 0.5 * i)
		var hit: Dictionary = _ground(side)
		if not hit.is_empty() and dig.refusal(hit["position"], 3) == "":
			dig.pits.set_level(dig.pits.open(hit["position"], "soil"), 3 - i % 2)
			await _settle(dig)
	_camera.look_at_from_position(spot + Vector3(-3.0, 5.5, 6.5), spot + Vector3(2.0, -0.6, 0.0))
	await _shot("trench")
	_camera.look_at_from_position(spot + Vector3(-16.0, 9.0, 18.0), spot)
	await _shot("far")
	var beach: Vector3 = _find(dig, _scene.world.point("altar"), "sand")
	if beach.is_finite():
		await _view("sand", dig, beach)
	for id: String in ["coldland", "wetland", "caveland"]:
		var place: Dictionary = _scene.gameplay.discovery.place(id)
		player.global_position = (place["landing"] as Vector3) + Vector3.UP * 0.5
		player.velocity = Vector3.ZERO
		await _wait(60)
		await _settle(dig)
		var there: Vector3 = _find(dig, place["landing"], "sand" if id == "wetland" else "")
		if there.is_finite():
			await _view(id, dig, there)
	var seen: Dictionary = {}
	for node: Dictionary in dig.ores.nodes:
		print("ORE ", node["id"], " ", node["kind"], " ", node["at"])
		var key: String = str(node["kind"])
		if node["isle"] == "caveland" and key == "amethyst":
			key = "cave_amethyst"
		if seen.has(key):
			continue
		seen[key] = true
		var up: Vector3 = (node["view"] as Node3D).basis.y.normalized()
		var out := Vector3(up.x, 0.0, up.z).normalized()
		player.velocity = Vector3.ZERO
		player.global_position = (node["at"] as Vector3) + out * 1.0 + out.cross(Vector3.UP) * 0.3 + Vector3.UP * 0.1
		player.visual.global_rotation.y = atan2(out.x, out.z)
		_camera.look_at_from_position((node["at"] as Vector3) + out * 3.0 + out.cross(Vector3.UP) * -2.2 + Vector3.UP * 1.7, (node["at"] as Vector3) + Vector3.UP * 0.2)
		await _wait(40)
		if key == "copper_ore":
			dig.mine()
			await create_timer(0.45).timeout
		await _shot("ore_" + key)
	quit()


func _view(title: String, dig: DigSystem, spot: Vector3) -> void:
	var player: Player = _scene.player
	player.velocity = Vector3.ZERO
	player.global_position = spot + Vector3(0.0, 0.3, 1.35)
	player.visual.global_rotation.y = 0.0
	_camera.look_at_from_position(spot + Vector3(3.4, 3.0, 3.2), spot + Vector3(0.0, 0.1, 0.4))
	await _wait(40)
	if title == "grass":
		await _shot(title + "_0")
	for i: int in 4:
		if not dig.dig():
			print("REFUSED ", title, " ", i, " ", dig.refusal(spot, i + 1))
			break
		if title == "grass" and i == 1:
			await create_timer(0.55).timeout
			await _shot("grass_action")
		while dig.busy():
			await process_frame
		await _settle(dig)
		print("WORK ", title, " ", dig.pits.last_work_ms, " apply ", dig.pits.last_apply_ms)
		if i == 0 or i == 3:
			await create_timer(1.0).timeout
			await _shot("%s_%d" % [title, i + 1])
	player.global_position = spot + Vector3(0.0, -1.2, 0.0)
	_camera.look_at_from_position(spot + Vector3(2.6, 3.4, 3.6), spot + Vector3(0.0, -0.5, 0.0))
	await _wait(40)
	await _shot(title + "_inside")


func _find(dig: DigSystem, near: Vector3, want: String = "") -> Vector3:
	for i: int in 2500:
		var turn: float = i * 2.399
		var hit: Dictionary = _ground(near + Vector3(cos(turn), 0.0, sin(turn)) * (4.0 + sqrt(i) * 1.4))
		if hit.is_empty() or (want != "" and dig.kind_at(hit["position"]) != want):
			continue
		if dig.refusal(hit["position"], 4) == "":
			return hit["position"]
	print("NO SPOT ", near, " ", want)
	return Vector3.INF


func _ground(at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 25.0, at + Vector3.DOWN * 30.0, 1)
	return _scene.get_world_3d().direct_space_state.intersect_ray(query)


func _settle(dig: DigSystem) -> void:
	await _wait(30)
	while not dig.pits.is_idle():
		await process_frame
	await _wait(3)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _shot(view: String) -> void:
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
