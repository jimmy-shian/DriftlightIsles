extends SceneTree

var _scene: LabScene
var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, title: String) -> void:
	if value:
		_passed += 1
	else:
		print("FAIL ", title)
		_failed += 1


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_scene = (load("res://scenes/lab/island_lab.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await physics_frame
	await process_frame
	_scene.world.running = false
	_check(await _navigation() == true, "航行驗證執行到最後")
	_check(_restore() == true, "還原驗證執行到最後")
	_scene.queue_free()
	await process_frame
	await process_frame
	print("RESULT passed ", _passed, " failed ", _failed)
	quit(1 if _failed > 0 else 0)


func _navigation() -> bool:
	var helm: LabHelm = _scene.world.helm
	_key(KEY_G)
	_check(helm.is_sailing() and helm.target_island == "far", "預設可航向遠島")
	_key(KEY_BACKSPACE)
	_check(not helm.is_sailing() and helm.throttle == 0.0, "停止自動航行")
	_key(KEY_M)
	await process_frame
	await process_frame
	_check(_scene.chart.visible and _scene.chart.points.has("tow"), "航圖顯示目的島")
	if not _scene.chart.points.has("tow"):
		return false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = _scene.chart.global_position + _scene.chart.points["tow"]
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	_check(helm.target_island == "tow" and not _scene.chart.visible, "點選南島出航")
	_key(KEY_H)
	_check(_scene.driving and not helm.is_sailing(), "手動接管中止自動航行")
	_key(KEY_TAB)
	var selected: String = _scene.chart.selected
	_key(KEY_G)
	_check(selected != "tow" and selected != "home" and helm.target_island == selected and not _scene.driving, "鍵盤切換目的地並出航")
	var links: LabLinks = _scene.world.links
	var bridge: String = links.tie(LabLinks.BRIDGE, "home", Vector3(0, 0, -10), selected, Vector3.ZERO)
	helm.step(1.0 / 60.0)
	_check(not helm.is_sailing() and not helm.sail_to_island(selected), "途中接橋後不再追逐同組目的島")
	var rope: String = links.tie(LabLinks.ROPE, selected, Vector3.ZERO, "tow", Vector3.ZERO)
	_check(not helm.sail_to_island("tow"), "不會航向間接牽引的島")
	links.untie(rope)
	links.untie(bridge)
	_check(helm.sail_to_island("tow"), "解開後可再次選擇")
	_key(KEY_BACKSPACE)
	return true


func _restore() -> bool:
	var world: LabWorld = _scene.world
	var history: LabHistory = world.history
	_key(KEY_8)
	_check(history.undo_list.is_empty() and _scene.note.contains("先按 7"), "不能跳過預覽")
	_key(KEY_6)
	_key(KEY_7)
	_check(_scene.note.contains("橋繩") and _scene.note.contains("水") and _scene.note.contains("我的快照"), "先顯示快照影響")
	_key(KEY_ESCAPE)
	_key(KEY_8)
	_check(history.undo_list.is_empty(), "取消會撤銷確認資格")
	_key(KEY_7)
	history.snapshots.erase("我的快照")
	_key(KEY_8)
	_check(history.undo_list.is_empty() and _scene.note == "找不到這份快照", "原快照已移除時不會改用起點或誤報成功")
	var home: LabIsland = world.island("home")
	_key(KEY_7)
	world.put_prop(home, "lamp", {"kind": "wood", "size": Vector3.ONE, "at": Vector3(4, 2, 0)}, false)
	_key(KEY_8)
	_check(history.undo_list.is_empty() and _scene.note.contains("重新預覽"), "預覽後新增的物件不得被未確認的還原移動")
	_key(KEY_7)
	_key(KEY_8)
	_check(history.undo_list.size() == 1 and _scene.note.contains("已還原"), "有效預覽可以確認")
	_key(KEY_8)
	_check(history.undo_list.size() == 1, "相同的預覽只能送出一次")
	_key(KEY_Z)
	_check(history.undo_list.is_empty() and world.where_is("lamp") == "home", "還原後可以安全復原")
	return true
