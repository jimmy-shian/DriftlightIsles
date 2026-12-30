extends SceneTree

const ROUND: int = 40

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 150000:
		print("TEST_REGROW FAILED timeout")
		quit(1)
	return false


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_check("採集物會檢查正式場景的建物和窪地", _game.gather.build == _game.build and _game.gather.dig == _game.dig)
	_check("礦脈使用同一套長回檢查", _game.dig.ores.gather == _game.gather)
	await _steps(60)
	var waited: int = 0
	while not _game.dig.ores.grown and waited < 3000:
		await physics_frame
		waited += 1
	_check("ores grown", _game.dig.ores.grown and not _game.dig.ores.nodes.is_empty(), _game.dig.ores.nodes.size())
	_check("gather grown", not _game.gather.nodes.is_empty(), _game.gather.nodes.size())
	if _failures == 0:
		await _covered()
		await _regrow()
		await _pit()
		await _ore()
		await _grown_under_building()
		_cost()
	_scene.queue_free()
	await _steps(5)
	print("TEST_REGROW ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _covered() -> void:
	var gather: GatherSystem = _game.gather
	var node: Dictionary = _pick("flower")
	var view: MeshInstance3D = node["view"]
	var before: String = JSON.stringify(gather.export_state())
	_check("flower starts visible", view.visible)
	_cover(view.position)
	_check("covered flower cannot be collected at once", not gather.collect(node))
	await _steps(ROUND)
	_check("covered flower hides", not view.visible)
	var held: int = _game.inventory.size()
	_put(view.position + Vector3.UP * 0.4)
	await _steps(ROUND)
	_check("player stands in reach", _player.state == Player.State.GROUND and _player.global_position.distance_to(view.position) < GatherSystem.PICK_REACH, _player.global_position.distance_to(view.position))
	_check("walking over picks nothing", _game.inventory.size() == held and not view.visible, _game.inventory.size())
	_check("hiding leaves the state alone", JSON.stringify(gather.export_state()) == before)
	await _leave()
	_game.build.import_state([])
	await _steps(ROUND)
	_check("uncovered flower returns", view.visible)


func _regrow() -> void:
	var gather: GatherSystem = _game.gather
	var node: Dictionary = _pick("flower")
	var view: MeshInstance3D = node["view"]
	_check("flower collected", gather.collect(node) and not view.visible)
	_cover(view.position)
	gather._state[node["id"]]["until"] = Time.get_unix_time_from_system() - 1.0
	var seen: bool = false
	for i: int in ROUND * 2:
		await physics_frame
		seen = seen or view.visible
	_check("due flower never shows under a building", not seen)
	_check("turn is kept while waiting", int(gather.export_state()[node["id"]]["turn"]) == 1, gather.export_state()[node["id"]])
	var state: Dictionary = gather.export_state()
	gather.import_state(state)
	_check("loading does not show it either", not view.visible)
	_game.build.import_state([])
	await _steps(ROUND)
	_check("flower regrows after removal", view.visible)
	var held: int = _game.inventory.size()
	_put(view.position + Vector3.UP * 0.2)
	await _steps(ROUND + 100)
	_check("regrown flower is picked by walking", _game.inventory.size() > held and not view.visible, _game.inventory.size())
	await _leave()


func _pit() -> void:
	var node: Dictionary = _pick("stone")
	var view: MeshInstance3D = node["view"]
	_check("stone starts visible", view.visible)
	var pits: DigPits = _game.dig.pits
	pits.set_level(pits.open(view.position, "soil"), 2)
	_check("stone over a pit cannot be collected", not _game.gather.collect(node))
	await _steps(ROUND)
	_check("stone over a pit hides", not view.visible, pits.drop_at(view.position))
	pits.set_level(pits.find(view.position), 0)
	await _steps(ROUND)
	_check("stone returns when filled", view.visible, pits.drop_at(view.position))


func _ore() -> void:
	var ores: OreNodes = _game.dig.ores
	var node: Dictionary = ores.nodes[0]
	var view: MeshInstance3D = node["view"]
	var at: Vector3 = node["at"]
	_check("vein starts in reach", view.visible and ores.nearest(at).get("id", "") == node["id"])
	_cover(at)
	await _steps(ROUND)
	_check("covered vein hides", not view.visible)
	_check("covered vein is not nearest", ores.nearest(at).is_empty())
	var held: int = _game.inventory.size()
	_check("covered vein gives nothing", not ores.collect(node, _game.inventory) and _game.inventory.size() == held)
	_check("covered vein keeps its state", not ores.export_state().has(node["id"]))
	_game.build.import_state([])
	await _steps(ROUND)
	_check("vein returns", view.visible and ores.nearest(at).get("id", "") == node["id"])
	_check("vein can be mined again", ores.collect(node, _game.inventory) and _game.inventory.size() == held + 1)
	var old: Dictionary = ores.export_state()
	var damaged: Dictionary = old.duplicate(true)
	damaged[node["id"]] = {"turn": {}, "until": [], "future": 5}
	ores.import_state(damaged)
	var bag := Inventory.new()
	for i: int in 64:
		bag.add(node["kind"], {"object_id": "%s#%d" % [node["id"], i]})
	var seen: Array[int] = []
	bag.changed.connect(func() -> void: seen.append(int(ores.export_state()[node["id"]]["turn"])))
	_check("舊採集編號撞到 64 份庫存仍能開採", ores.collect(node, bag) and bag.count(node["kind"]) == 65)
	_check("新增礦石和採集次數一起更新，不遺失額外欄位", seen == [65] and ores.export_state()[node["id"]].get("future") == 5)
	_check("成功開採才開始重生倒數", not ores.collect(node, bag) and bag.count(node["kind"]) == 65)
	ores.import_state(old)


func _grown_under_building() -> void:
	var node: Dictionary = _pick("wood")
	var view: MeshInstance3D = node["view"]
	_cover(view.position)
	await _steps(3)
	var other := GatherSystem.new()
	other.player = _player
	other.inventory = _game.inventory
	other.places = _game.gather.places
	other.dig = _game.dig
	other.build = _game.build
	_game.add_child(other)
	await _steps(3)
	other.set_physics_process(false)
	var same: bool = other.nodes.size() == _game.gather.nodes.size()
	for i: int in mini(other.nodes.size(), _game.gather.nodes.size()):
		var apart: float = (other.nodes[i]["view"] as Node3D).position.distance_to((_game.gather.nodes[i]["view"] as Node3D).position)
		if apart > 0.001:
			print("MOVED ", other.nodes[i]["id"], " ", apart, " ", (other.nodes[i]["view"] as Node3D).position, " ", (_game.gather.nodes[i]["view"] as Node3D).position)
		same = same and apart <= 0.001
	_check("saved buildings do not lift the nodes", same, other.nodes.size())
	other.queue_free()
	_game.build.import_state([])
	await _steps(3)


func _cost() -> void:
	for i: int in 40:
		_game.build._add_entry("floor_wood", _scene.world.point("spawn") + Vector3(i % 8, 30.0, i / 8) * 2.0, 0, 1)
	var from: int = Time.get_ticks_usec()
	for node: Dictionary in _game.gather.nodes:
		_game.gather.blocked((node["view"] as Node3D).position)
	print("ROUND us ", Time.get_ticks_usec() - from, " nodes ", _game.gather.nodes.size())


func _pick(kind: String) -> Dictionary:
	for node: Dictionary in _game.gather.nodes:
		if node["kind"] == kind:
			return node
	return {}


func _cover(at: Vector3) -> void:
	_game.build._add_entry("floor_wood", at, 0, 1)


func _leave() -> void:
	_put(_scene.world.point("spawn"))
	await _steps(5)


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
