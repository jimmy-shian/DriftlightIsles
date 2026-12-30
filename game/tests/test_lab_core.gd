extends SceneTree

var _failed: int = 0
var _passed: int = 0
var _world: LabWorld


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _finish() -> void:
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _ticks(count: int) -> void:
	for i: int in count:
		await physics_frame


func _open() -> void:
	_world = LabWorld.new()
	root.add_child(_world)


func _spread(values: Array[float]) -> String:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted:
		sum += value
	return "avg %.3f p95 %.3f max %.3f" % [sum / sorted.size(), sorted[int(sorted.size() * 0.95)], sorted.back()]


func _slice(land: LabIsland, x: float) -> Dictionary:
	var born: Array = []
	var worst: float = 0.0
	for z: int in range(-32, 33, 2):
		for y: int in range(-16, 9, 2):
			var made: Dictionary = _world.dig(land.to_scene(Vector3(x, y, z)), 2.0)
			worst = maxf(worst, _world.edit_ms)
			if not made.is_empty():
				born.append_array(made["children"])
	return {"born": born, "worst": worst}


func _run() -> void:
	_open()
	var home: LabIsland = _world.found("home", LabVolume.island(7, 22.0, 11.0, 3.0, Vector4(-8, 0, 7, 4)), LabSpace.far(0, 0, 0))
	_world.found("isle", LabVolume.island(9, 11.0, 7.0), LabSpace.far(60, 0, 0))
	_world.helm.take("home")
	_world.finish_meshes()
	await _ticks(3)
	_put("old", Vector3(8, 0, 3))
	_put("gone", Vector3(8, 0, -8))
	_put("moved", Vector3(4, 0, 2))
	var shape: PackedByteArray = home.volume.data.duplicate()
	_check(_world.history.take("出發前", "home"), "a named snapshot is taken")
	_world.island("isle").add_prop("moved", home.remove_prop("moved"))
	var bridge: String = _world.links.tie(LabLinks.BRIDGE, "home", Vector3(20, 0, 0), "isle", Vector3(-9, 0, 0))
	var pit := Vector3(2, home.volume.top_at(Vector3(2, 0, -4)), -4)
	_world.dig(home.to_scene(pit), 3.0)
	var floor_at: float = home.volume.top_at(pit)
	_world.put_prop(home, "new", {"kind": "wood", "at": Vector3(2, floor_at, -4), "size": Vector3.ONE})
	var cut: Dictionary = _slice(home, 12.0)
	_check(cut["born"].size() == 1, "the island was cut after the snapshot")
	await _ticks(120)
	_world.finish_meshes()
	var far: PackedFloat64Array = home.place.duplicate()
	var dug: PackedByteArray = home.volume.data.duplicate()
	var islands: int = _world.islands.size()
	var plan: Dictionary = _world.history.preview("出發前")
	print("PREVIEW ms ", _world.history.last_ms, " ", plan)
	_check(plan["absorb"] == cut["born"] and plan["islands"]["home"]["gain"] > 0.0 and (plan["props_new"] as Array).has("new"), "preview lists the child, the ground and the new work")
	_check(home.volume.data == dug and _world.islands.size() == islands, "preview changes nothing")
	_check("moved" in plan["props_kept"] and "moved" not in plan["props_back"], "預覽保留已搬到其他島嶼的物件")
	var done: Dictionary = _world.history.restore("出發前")
	print("RESTORE ms ", _world.history.last_ms, " moved ", done["moved"], " vault ", done["vault"])
	_check(home.volume.data == shape and _world.islands.size() == 2, "restore brings back the exact ground")
	_check(_world.where_is("new") != "" and _world.where_is("old") == "home" and _world.where_is("gone") == "home", "nothing the player made disappears")
	_check(home.prop_supported(home.props["new"]) if home.props.has("new") else _world.vault.has("new"), "new work is moved to open ground or the safe store")
	_check(LabSpace.distance(home.place, far) < 0.001, "a plain restore leaves the island where it is")
	_check(_world.where_is("moved") == "isle" and not home.props.has("moved"), "還原不會強制搬回已移出的物件")
	_check(is_instance_valid(_world.links._views.get(bridge)) and _world.links._views[bridge].get_parent() == home, "子島併回後橋體跟隨新的起點")
	var why: String = _world.history.undo()
	_check(why == "" and _world.islands.size() == islands and _world.island("home").volume.data == dug and _world.islands.has(cut["born"][0]), "a restore can itself be undone " + why)
	_check(_world.where_is("moved") == "isle" and not _world.island("home").props.has("moved"), "復原還原不會讓移出的物件遺失或重複")
	_check(is_instance_valid(_world.links._views.get(bridge)) and _world.links._views[bridge].get_parent() == _world.island(_world.links.links[bridge]["a"]), "復原還原時會重新建立橋體")
	why = _world.history.redo()
	home = _world.island("home")
	_check(why == "" and home.volume.data == shape, "and redone " + why)
	_world.history.undo()
	_world.running = false
	_world.island("home").place = LabSpace.far(500, 20, 0)
	done = _world.history.restore("出發前", true)
	home = _world.island("home")
	_check(done["moves"] > 400.0 and LabSpace.distance(home.place, LabSpace.far(0, 0, 0)) < 1.0 and _world.links.links.is_empty(), "full restore also returns position and links")
	_world.running = true
	_relic(home)
	var state: String = JSON.stringify(_world.export_state())
	_check(_world.import_state(JSON.parse_string(state)) and _world.history.snapshots.has("出發前"), "snapshots survive saving")
	print("SAVE bytes with one snapshot ", state.length())
	_check(_world.history.restore("出發前")["refuse"] == "" and _world.island("home").volume.data == shape, "a loaded snapshot still restores")
	_world.finish_meshes()
	_finish()


func _put(id: String, at: Vector3) -> void:
	var home: LabIsland = _world.island("home")
	at.y = home.volume.top_at(at)
	_world.put_prop(home, id, {"kind": "wood", "at": at, "size": Vector3(1.5, 1.5, 1.5)})


func _relic(home: LabIsland) -> void:
	var at := Vector3(4, home.volume.top_at(Vector3(4, 0, 10)), 10)
	_world.relics.register("owl", home, {"at": at, "size": Vector3(1, 2, 1)})
	_check(_world.relics.preview("owl")["action"] == "none", "the original in place needs no copy")
	_world.take_prop("owl#s0")
	_check(_world.relics.preview("owl")["action"] == "create" and _world.relics.copies("owl") == 1, "preview warns before a copy appears")
	_world.relics.restore("owl")
	_check(_world.relics.copies("owl") == 2 and _world.bag.has("owl#s0") and home.props.has("owl#s1"), "first restore makes one copy and leaves the original")
	_world.take_prop("owl#s1")
	for i: int in 5:
		var plan: Dictionary = _world.relics.restore("owl")
		if i == 0:
			_check(plan["action"] == "recall" and str(plan["text"]).contains("背包"), "second restore says it recalls the copy")
		_world.take_prop("owl#s1")
	_check(_world.relics.copies("owl") == 2 and not _all("owl#s2"), "restoring again and again never makes a third")
	var pieces: Array[String] = _world.relics.break_up("owl#s1", 4)
	_world.bag[pieces[0]]["group"] = "hut"
	_check(_world.relics.restore("owl")["action"] == "refuse" and _world.bag.has(pieces[1]), "pieces used in a building block the recall")
	_world.bag[pieces[0]].erase("group")
	_world.relics.restore("owl")
	_check(home.props.has("owl#s1") and _world.where_is(pieces[1]) == "" and _world.relics.copies("owl") == 2, "loose pieces are gathered back into one copy")


func _all(id: String) -> bool:
	return _world.where_is(id) != ""
