extends SceneTree

var _failures: int = 0
var _checks: int = 0
var _scene: MilestoneOne
var _player: Player


func _initialize() -> void:
	_run()


func _check(good: bool, label: String, detail: Variant = "") -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("FAIL ", label, " ", detail)


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _frames(20)
	_player = _scene.player
	await _landing()
	await _camera()
	await _batches()
	print("FEEL checks=", _checks, " failures=", _failures)
	quit(mini(_failures, 1))


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _rig() -> TravelerRig:
	return _scene.find_children("rig", "TravelerRig", true, false)[0]


func _drop_from(height: float) -> Dictionary:
	var rig: TravelerRig = _rig()
	var speeds: Array[float] = []
	var note := func(speed: float) -> void: speeds.append(speed)
	_player.landed.connect(note)
	_player.velocity = Vector3.ZERO
	_player.global_position += Vector3.UP * height
	_player.reset_physics_interpolation()
	var paused: bool = false
	var low: float = 0.0
	var ticks: int = 0
	for i: int in 200:
		await _frames(1)
		paused = paused or rig._pause > 0.0
		low = minf(low, rig._squash)
		if not speeds.is_empty():
			ticks += 1
		if ticks > 70:
			break
	_player.landed.disconnect(note)
	return {"count": speeds.size(), "speed": speeds[0] if not speeds.is_empty() else 0.0, "paused": paused, "low": low, "rest": rig._squash}


func _landing() -> void:
	var soft: Dictionary = await _drop_from(1.2)
	_check(soft["count"] == 1, "one landing per fall", soft)
	_check(not soft["paused"], "ordinary jump height never pauses", soft)
	_check(soft["low"] < -0.01, "squash springs past rest", soft)
	_check(soft["rest"] == 0.0, "squash settles", soft)
	var hard: Dictionary = await _drop_from(5.0)
	_check(hard["speed"] > 7.5 and hard["paused"], "hard landing pauses the pose", hard)
	_check(Engine.time_scale == 1.0, "game time never stops")


func _camera() -> void:
	var follow: FollowCamera = _scene.follow
	follow.comfort = false
	follow.snap()
	await _frames(10)
	_check(follow._shake(0.016) == Vector3.ZERO, "still camera does not shake")
	_player.wall_impact.emit(12.0)
	_check(follow._trauma > 0.0 and _rig()._pause > 0.0, "撞牆帶動震動與動作頓幀")
	var fx: WaterFx = _scene.gameplay.splash_fx
	var count := fx.get_child_count()
	for i in 4:
		fx.splash(Vector3(i, 0, 0), 5.0)
	_check(fx.get_child_count() == count and fx._sprays[0].global_position.x == 3.0 and fx._sprays[1].global_position.x == 1.0, "水花輪替重用")
	follow.add_trauma(5.0)
	_check(follow._trauma == 1.0, "trauma is capped")
	var worst: float = 0.0
	for i: int in 20:
		worst = maxf(worst, follow._shake(0.016).length())
	_check(worst > 0.0 and worst < deg_to_rad(2.0), "shake stays small", rad_to_deg(worst))
	for i: int in 60:
		follow._shake(0.016)
	_check(follow._trauma == 0.0, "trauma fades")
	_player.velocity = Vector3(0, 0, -16)
	for i: int in 200:
		follow._update_lead(0.016)
	_check(follow._lead.z < -1.0 and follow._lead.length() <= follow.lead_limit + 0.001, "camera leads travel", follow._lead)
	follow.comfort = true
	follow.add_trauma(1.0)
	_check(follow._trauma == 0.0, "comfort blocks shake")
	for i: int in 300:
		follow._update_lead(0.016)
	_check(follow._lead.length() < 0.01, "comfort removes lead", follow._lead)
	follow.comfort = false
	_player.velocity = Vector3.ZERO


func _shown(build: BuildSystem) -> int:
	var total: int = 0
	for batch: String in build._batches:
		total += (build._batches[batch][0] as MultiMeshInstance3D).multimesh.instance_count
	return total


func _batches() -> void:
	var build: BuildSystem = _scene.gameplay.build
	var state: Array = []
	for house: int in 6:
		for part: Dictionary in BuildCatalog.parts("hut"):
			var at: Vector3 = Vector3(house * 8.0, 60.0, 0.0) + (part["offset"] as Vector3)
			state.append({"id": part["id"], "x": at.x, "y": at.y, "z": at.z, "turn": part["turn"], "group": house + 1})
	build.import_state(state)
	await _frames(2)
	_check(_shown(build) == state.size(), "every piece is drawn once", _shown(build))
	_check(build._batches.size() * 3 < state.size(), "pieces share batches", build._batches.size())
	print("BATCHES ", build._batches.size(), " for ", state.size(), " pieces")
	build.select_group(1)
	build.rotate_step()
	await _frames(2)
	_check(_shown(build) == state.size(), "turning keeps every piece", _shown(build))
	var drawn: Array[Dictionary] = build._group(1) if DisplayServer.get_name() != "headless" else ([] as Array[Dictionary])
	for entry: Dictionary in drawn:
		var held: bool = false
		for view: MultiMeshInstance3D in build._batches[entry["batch"]]:
			for i: int in view.multimesh.instance_count:
				held = held or view.multimesh.get_instance_transform(i).is_equal_approx((entry["node"] as Node3D).transform)
		_check(held, "drawn place matches collider", entry["id"])
	build.remove_selected()
	await _frames(2)
	_check(_shown(build) == build.count() and build.count() < state.size(), "removal updates drawing", _shown(build))
	build.undo()
	await _frames(2)
	_check(_shown(build) == state.size(), "undo restores drawing", _shown(build))
	build.import_state([])
	await _frames(2)
	_check(build._batches.is_empty(), "empty world draws nothing", build._batches.size())
