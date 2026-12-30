extends SceneTree

const DIR: String = "user://test_safe_return"
const SAVE: String = DIR + "/world.json"
const BACKUP: String = DIR + "/backup.json"

var _failures: int = 0
var _finished: int = 0
var _scene: MilestoneOne
var _game: Gameplay
var _player: Player


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe()
	await _open()
	await _blocked()
	await _stuck()
	await _keepout()
	await _transfer()
	await _close()
	_wipe()
	_check("every section finished", _finished == 4, _finished)
	print("TEST_SAFE_RETURN ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _blocked() -> void:
	var spawn: Vector3 = _scene.world.point("spawn")
	_game.build.import_state([{"id": "wall_stone", "x": spawn.x, "y": spawn.y, "z": spawn.z, "turn": 0, "group": 1}])
	await _steps(4)
	_check("wall covers landing", not SafeSpot.is_clear(_player, spawn + Vector3.UP * 0.05))
	_player.global_position = spawn + Vector3(0.0, 25.0, 0.0)
	_game.return_to_safety()
	_check("return avoids wall", SafeSpot.is_clear(_player, _player.global_position), _player.global_position)
	await _steps(45)
	_check("stands near landing", _player.is_on_floor() and _player.global_position.distance_to(spawn) < 6.0, _player.global_position)
	_player.global_position = spawn + Vector3(0.0, 25.0, 0.0)
	_check("travel avoids wall", _game.travel("home") and SafeSpot.is_clear(_player, _player.global_position), _player.global_position)
	var slab := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 12.0, 40.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	slab.add_child(shape)
	slab.position = spawn
	_scene.add_child(slab)
	await _steps(4)
	_game.return_to_safety()
	_check("fully blocked goes above", _player.global_position.y > spawn.y + 6.0 and SafeSpot.is_clear(_player, _player.global_position), _player.global_position)
	await _steps(60)
	_check("hovers above", _player.is_flying() and _player.global_position.y > spawn.y + 6.0, [_player.state, _player.global_position])
	slab.free()
	_game.build.import_state([])
	await _steps(4)
	_game.return_to_safety()
	await _steps(30)
	_finished += 1


func _stuck() -> void:
	var button: Button = _game.hud._return
	_player._set_stuck(true)
	await process_frame
	await process_frame
	var before: Vector3 = _player.global_position
	_check("stuck offers return", button.is_visible_in_tree())
	_check("stuck never teleports", _player.global_position.distance_to(before) < 0.1)
	button.pressed.emit()
	await process_frame
	await process_frame
	_check("return clears stuck", not _player.is_stuck and not button.is_visible_in_tree())
	_finished += 1


func _keepout() -> void:
	var ruins: Ruins = _game.stories.ruins
	while not ruins.is_settled:
		await physics_frame
	await _steps(30)
	var open: Array = []
	for id: String in ruins.stones:
		var at: Vector3 = ruins.stones[id]["at"]
		for i: int in 8:
			var spot: Vector3 = at + Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * 2.0
			if _game.dig.refusal(spot, 1) == "":
				open.append(id)
	_check("story stones protected", ruins.stones.size() > 20 and open.is_empty(), [ruins.stones.size(), open.size()])
	_check("ruins registered", get_nodes_in_group(DigSystem.KEEPOUT).size() > ruins.stones.size(), get_nodes_in_group(DigSystem.KEEPOUT).size())
	_finished += 1


func _transfer() -> void:
	var panel: SettingsPanel = _game.hud._settings_panel
	_game.fishing.bag["fish_1"] = 5
	_check("cancelled export quiet", not _game.export_to(""))
	_check("不能匯出到目前的主檔或復原檔", not _game.export_to(ProjectSettings.globalize_path(SAVE)) and not _game.export_to(SAVE + ".bak"))
	var blocker: String = ProjectSettings.globalize_path(SAVE + ".tmp")
	DirAccess.make_dir_absolute(blocker)
	_check("未保存的世界不匯出", not _game.export_to(BACKUP) and not FileAccess.file_exists(BACKUP))
	DirAccess.remove_absolute(blocker)
	_check("export works", _game.export_to(BACKUP), panel._notice.text)
	var exported: Dictionary = SaveTransfer.read_world(BACKUP)
	_check("匯出使用已保存的完整版本", exported["world"] == SaveStore.load_from(SAVE) and not exported["info"].get("story_packs", {}).is_empty())
	_check("驗證成功同時有文字及圖示", panel._notice_icon.texture == SoftTheme.glyph("save_verify") and panel._notice.text.contains("已匯出"))
	_game.fishing.bag["fish_1"] = 9
	_game.save()
	_check("cancelled import quiet", not _game.import_from(""))
	_check("import asks first", _game.import_from(BACKUP) and panel.confirm_button.visible and int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 9)
	_check("匯入先顯示世界識別和版本", panel._storage.text.contains(str(exported["info"]["world_id"]).left(12)) and panel._storage.text.contains("版本"))
	var replaced: Array = []
	_game.world_replaced.connect(func() -> void: replaced.append(true))
	panel.cancel_button.pressed.emit()
	panel.import_confirmed.emit()
	_check("取消後無法再用舊確認取代世界", replaced.is_empty() and _game._incoming.is_empty())
	_check("重新選檔後可以再次確認", _game.import_from(BACKUP))
	panel.confirm_button.pressed.emit()
	_check("import replaces", replaced.size() == 1 and int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 5)
	var kept: Array = []
	for file: String in DirAccess.get_files_at(DIR):
		if ".before-import-" in file:
			kept.append(int(SaveStore.load_from(DIR + "/" + file)["fish"]["fish_1"]))
	_check("old world backed up", kept == [9], kept)
	_game.save()
	_check("old scene cannot overwrite import", int(SaveStore.load_from(SAVE)["fish"]["fish_1"]) == 5)
	_game.settings.path = ""
	_game.settings.put("camera_distance", 1.3)
	_game.settings.put("camera_follow", 0.0)
	_game.settings.put("track", "island_cold")
	_check("settings reach systems", is_equal_approx(_scene.follow.distance_scale, 1.3) and _scene.follow.follow_strength == 0.0 and _game.audio.track_choice == "island_cold")
	_finished += 1


func _open() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.save_path = SAVE
	root.add_child(_scene)
	_game = _scene.gameplay
	_player = _scene.player
	await _steps(20)


func _close() -> void:
	_scene.queue_free()
	await process_frame
	await process_frame


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "/" + file))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1
