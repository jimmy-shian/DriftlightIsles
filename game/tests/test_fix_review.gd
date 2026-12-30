extends Persona


func _initialize() -> void:
	title = "TEST_FIX_REVIEW"
	limit_ms = 240000
	_run()


func _run() -> void:
	wipe("user://persona/fix_review.json")
	await open("user://persona/fix_review.json")
	for i: int in 1200:
		if game.life._awake:
			break
		await physics_frame
	await _interlocked()
	await _refused_restore()
	await _crowded_fall()
	finish()


func _stone(at: Vector3, group: int) -> AABB:
	build._add_entry("raw_stone", at, 0, group)
	return build._entries[-1]["box"]


func _interlocked() -> void:
	var spot: Vector3 = flat_spot(game.world.point("spawn"), 3.0) + Vector3(0.0, 6.0, 0.0)
	await put(spot + Vector3(12.0, 3.0, 0.0))
	var box: AABB = _stone(spot, 1)
	build._check_support([box])
	check("懸空石塊開始下降", build._falls.size() == 1)
	var around: Array[AABB] = [_stone(spot + Vector3.UP * box.size.y, 2), _stone(spot + Vector3.DOWN * box.size.y, 2)]
	build._check_support(around)
	build.changed.emit()
	check("後放的上下兩塊另外下降", build._falls.size() == 2)
	await steps(900)
	check("上下夾住的兩組都能落地", build._falls.is_empty() and build._entries.all(func(entry: Dictionary) -> bool: return entry["position"].y < spot.y - 2.0), build._entries.map(func(entry: Dictionary) -> Vector3: return entry["position"] - spot))
	check("落地後仍彼此支撐", build._supported(build._members(build._cluster(1))) and build._cluster(1).size() == 2)


func _refused_restore() -> void:
	build.import_state([])
	var isle: ShapeIsle = game.shape
	var land: LabIsland = isle.root_land()
	var plan: Dictionary = isle.preview()
	var at := Vector3(8.0, 0.0, 10.0)
	at.y = land.volume.top_at(at)
	build._push_history()
	_stone(land.to_scene(at), 1)
	build._push_history()
	build.import_state(build.export_state())
	build._push_history()
	build._drop(build._entries[0])
	build.changed.emit()
	check("移除島上石塊後可復原", build.can_undo())
	isle.dig(land.to_scene(Vector3(-8.0, land.volume.top_at(Vector3(-8.0, 0.0, 10.0)), 10.0)))
	check("範圍有變化時拒絕還原", isle.restore(plan) != "")
	check("還原被拒後仍可復原建物", build.can_undo())
	check("重新預覽後可還原", isle.restore(isle.preview()) == "")
	check("地貌還原後不放回舊建物", not build.can_undo())


func _crowded_fall() -> void:
	build.import_state([])
	var spot: Vector3 = game.world.point("spawn") + Vector3(-20.0, 40.0, -20.0)
	for i: int in 324:
		_stone(spot + Vector3(i % 18 * 2.2, 0.0, i / 18 * 2.2), i + 1)
	build.changed.emit()
	build._check_support(build.boxes())
	check("三百件各自下降", build._falls.size() == 324, build._falls.size())
	for fall: Dictionary in build._falls:
		fall["wait"] = 0.0
	var tests: Array[int] = [0]
	var fall: Dictionary = build._falls[0]
	var from: int = Time.get_ticks_usec()
	for i: int in 40:
		build._sink(fall, 0.0166)
	tests[0] = Time.get_ticks_usec() - from
	var base: int = Time.get_ticks_usec()
	for i: int in 40 * 324:
		build._is_falling(1)
	base = Time.get_ticks_usec() - base
	check("下降判定不逐件查所有下降清單", tests[0] < base * 6, [tests[0], base])
	build.import_state([])
