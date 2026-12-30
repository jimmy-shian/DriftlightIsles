extends SceneTree

const SAVE: String = "user://test_explore.json"
const BLOCKER: String = "user://test_explore_blocker"

var _failures: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _quits: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_wipe()
	var old := FileAccess.open(SAVE, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 1, "build": [], "fish": {"fish_0": 2}, "hints": ["move"]}))
	old.close()
	await _open()
	_check("old save loads", int(_game.fishing.bag.get("fish_0", 0)) == 2 and _game.inventory.size() == 3 and _game.inventory.count("sky_lyre") == 1)
	_check("home discovered", _game.discovery.known("home"), _game.discovery.entries.keys())
	_check("only home travel at first", _game.travel_points.open_ids() == ["home"], _game.travel_points.open_ids())
	_check("locked travel refused", not _game.travel("coldland"))
	for row: Dictionary in _game.discovery.places:
		var at: Vector3 = _game.travel_points.point_of(row["id"])
		_put(at + Vector3.UP * 0.2)
		await _steps(60)
		_check(row["id"] + " travel point stands", _player.state == Player.State.GROUND and _player.global_position.distance_to(at) < 1.0, [_player.global_position, at])
		_check(row["id"] + " discovered", _game.discovery.known(row["id"]))
	_check("travel home", _game.travel("home"))
	await _steps(30)
	_check("travel to coldland", _game.travel("coldland"))
	await _steps(45)
	_check("arrived", _player.is_on_floor() and _player.global_position.distance_to(_game.travel_points.point_of("coldland")) < 1.0, _player.global_position)
	await _gathering()
	await _inside()
	await _menus()
	var found: int = _game.discovery.entries.size()
	var held: int = _game.inventory.size()
	_game.inventory.hold("stone_chime")
	_check("save", _game.save())
	await _close()
	await _open()
	_check("exploration restored", _game.discovery.entries.size() == found and _game.inventory.size() == held, [found, held, _game.discovery.entries.size(), _game.inventory.size()])
	_check("held instrument restored", _game.inventory.held().get("id", "") == "stone_chime")
	await _close()
	_wipe()
	print("TEST_EXPLORE ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _gathering() -> void:
	var gather: GatherSystem = _game.gather
	_check("gather nodes on every isle", gather.nodes.size() >= _game.discovery.places.size() * 6, gather.nodes.size())
	var node: Dictionary = gather.nodes[0]
	var view: MeshInstance3D = node["view"]
	var before: int = _game.inventory.size()
	_put(view.position + Vector3.UP * 0.2)
	await _steps(30)
	_check("walk over picks up", _game.inventory.size() > before and not view.visible, _game.inventory.size())
	var taken: int = _game.inventory.size()
	await _steps(30)
	_check("no double pickup", _game.inventory.size() == taken)
	var state: Dictionary = gather.export_state()
	state[node["id"]]["until"] = 0.0
	_put(_scene.world.point("spawn"))
	await _steps(10)
	gather.import_state(state)
	await _steps(5)
	_check("regrows", view.visible)
	gather.collect(node)
	_check("second pickup has its own id", _game.inventory.size() == taken + 1, _game.inventory.size())
	var total: int = _game.inventory.count(node["kind"])
	_check("take removes one", not _game.inventory.take(node["kind"]).is_empty() and _game.inventory.count(node["kind"]) == total - 1)
	_check("instruments are unique", _game.inventory.add("sky_lyre") == "" and _game.inventory.take("sky_lyre").is_empty())


func _inside() -> void:
	_put(_scene.world.core_room.spot("core") + Vector3(0.0, 0.3, 3.8))
	await _steps(60)
	_check("core room discovered", _game.discovery.known("cave:core"))
	var animal: Wildlife.Animal = _scene.scenery.wildlife.animals[0]
	_put(animal.at + Vector3(1.0, 0.5, 1.0))
	await _steps(30)
	_check("animal discovered", not _game.discovery.of_category("動物").is_empty())
	_game.fishing.caught.emit(FishingSystem.SPECIES[0])
	_check("fish discovered", _game.discovery.of_category("魚").size() == 1)


func _menus() -> void:
	var panels: Array[MenuPanel] = [MapPanel.new(), CodexPanel.new(), BagPanel.new(), MainMenu.new()]
	for panel: MenuPanel in panels:
		panel.setup(_game)
		root.add_child(panel)
		panel.open()
		await process_frame
		await process_frame
		_check("panel opens and slows the world", panel.visible and is_equal_approx(Engine.time_scale, MenuPanel.WORLD_SCALE))
		_check("panel fits 1280x720", panel.size.x <= 1280.0 and panel.size.y <= 720.0, panel.size)
		panel.close()
		_check("panel closes and restores time", not panel.visible and Engine.time_scale == 1.0)
	var bag: BagPanel = panels[2]
	bag.open()
	bag.show_category("instrument")
	(bag.hold_buttons["wind_flute"] as Button).pressed.emit()
	_check("bag takes out an instrument", _game.inventory.held().get("id", "") == "wind_flute")
	(bag.hold_buttons["wind_flute"] as Button).pressed.emit()
	_check("bag puts it back", _game.inventory.held().is_empty())
	bag.close()
	var map: MapPanel = panels[0]
	map.open()
	map.zoom_by(100.0)
	_check("map zoom clamps", map.zoom == MapPanel.ZOOM_MAX)
	_check("map lists discovered isles", (map.travel_buttons["windland"] as Button).visible)
	(map.travel_buttons["home"] as Button).pressed.emit()
	await _steps(30)
	_check("map travel", not map.visible and _player.global_position.distance_to(_scene.world.point("spawn")) < 2.0, _player.global_position)
	var menu: MainMenu = panels[3]
	menu.quit_call = func() -> void: _quits += 1
	menu.open()
	var block := FileAccess.open(BLOCKER, FileAccess.WRITE)
	block.store_string("x")
	block.close()
	_game.save_path = BLOCKER + "/save.json"
	menu.save_and_quit()
	_check("failed save does not quit", _quits == 0 and menu.notice.visible and menu.leave_button.visible)
	_game.save_path = SAVE
	menu.save_and_quit()
	_check("saved then quits", _quits == 1)
	for panel: MenuPanel in panels:
		panel.queue_free()
	await _steps(3)


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	await process_frame
	_player = _scene.player
	_game = _scene.gameplay
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	await _steps(60)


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
