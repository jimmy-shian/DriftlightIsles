extends SceneTree

var _build: BuildSystem
var _player: Player
var _ground: StaticBody3D
var _failed := 0
var _passed := 0
var _blocked := ""


func _initialize() -> void:
	await process_frame
	var stage := Node3D.new()
	root.add_child(stage)
	_player = Player.new()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.position = Vector3(0, 0, 9)
	stage.add_child(_player)
	_build = BuildSystem.new()
	_build.player = _player
	stage.add_child(_build)
	_build.set_active(true)
	_build.rotation_blocked.connect(func(message: String) -> void: _blocked = message)
	var block := BoxShape3D.new()
	block.size = Vector3(30, 1, 30)
	_ground = _surface(stage, block, Vector3.DOWN * 0.5)
	_surface(stage, _pit(), Vector3(20, 0, 0))
	await physics_frame
	for test: String in ["_preview", "_inside", "_rotation", "_move", "_terrain", "_joints", "_house"]:
		_build.import_state([])
		await physics_frame
		if await call(test) != true:
			_check(false, test + " 中途停止")
	stage.queue_free()
	for i: int in 4:
		await process_frame
	print("TEST_BUILD_PLACEMENT ", _passed, " passed, ", _failed, " failed")
	quit(1 if _failed else 0)


func _surface(stage: Node3D, shape: Shape3D, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	stage.add_child(body)
	return body


func _pit() -> ConcavePolygonShape3D:
	var bowl := DigShape.new([{"at": Vector3.ZERO, "level": 3, "seed": 8}])
	var faces := PackedVector3Array()
	for x: int in range(-12, 12):
		for z: int in range(-12, 12):
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var p := (Vector2(x, z) + corner) * 0.25
				faces.append(Vector3(p.x, -bowl.fall(p.x, 0.0, p.y), p.y))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape


func _aim(at: Vector3) -> void:
	_build._fixed = true
	_build._fixed_point = at
	_build._update_ghost()


func _preview() -> bool:
	_build.begin("hut")
	_aim(Vector3(1, 0, 1))
	var valid_mark := _build._guide.mesh
	_check(_build.valid and _build._guide.visible and valid_mark != null, "屋型預覽有落點")
	_build.rotate_step()
	_check(_build._guide.transform.is_equal_approx(_build._ghost.transform), "筆觸隨屋向旋轉")
	_aim(Vector3(49, 0, 49))
	_check(not _build.confirm() and "支點" in _build.placement_hint(), "沒有支點不落位")
	_check(_build._guide.mesh != valid_mark, "受阻有不同形狀的筆觸")
	_build.cancel()
	_check(not _build._guide.visible and _build.count() == 0, "取消收回落點")
	_build._add_entry("planter", Vector3(3, 0, 3), 0, 7)
	_build.begin("hut")
	_aim(Vector3(1, 0, 1))
	_check(not _build.confirm() and "盆栽" in _build.placement_hint(), "屋角也會擋到盆栽")
	return true


func _inside() -> bool:
	_build.begin("hut")
	_aim(Vector3(1, 0, 1))
	_check(_build.confirm(), "放置整屋")
	await physics_frame
	_build.begin("bench")
	_aim(Vector3(0, 0.12, 0))
	_check(_build.valid and absf(_build.focus_point().y - 0.12) < 0.025, "點屋內地板不會跳上屋頂")
	_check(_build.confirm(), "室內仍能布置")
	_check(not _build.confirm(), "同幀連按不重複提交")
	_build.begin("table")
	_aim(Vector3(1, 0.12, 0))
	_check(not _build.valid and "長椅" in _build.placement_hint(), "不同家具的邊緣不互穿")
	return true


func _rotation() -> bool:
	_build._add_entry("bench", Vector3.ZERO, 0, 10)
	_build._add_entry("table", Vector3(0, 0, 1), 0, 11)
	_build.select_group(10)
	_build.rotate_step()
	_check("圓桌" in _blocked and _build.export_state()[0]["turn"] == 0, "旋轉碰桌時保留原方向")
	_check(not _build.can_undo(), "受阻不寫入復原紀錄")
	_player.position = Vector3(0, 0, 0.72)
	_build.rotate_step()
	_check("旅人" in _blocked and _build.export_state()[0]["turn"] == 0, "單件旋轉不穿過旅人")
	_player.position = Vector3(0, 0, 9)
	return true


func _move() -> bool:
	_build._add_entry("bench", Vector3.ZERO, 1, 73)
	_build.select_group(73)
	for i: int in BuildSystem.HISTORY_LIMIT:
		_build.rotate_step()
	var before := _build.export_state()
	_build.move_selected()
	_aim(Vector3(2, 0, 2))
	_check(_build.count() == 0 and _build.export_state() == before, "搬移中存檔保留原址")
	_build.cancel()
	_check(_build._history.size() == BuildSystem.HISTORY_LIMIT and _build.export_state() == before, "取消搬移不擠掉舊紀錄")
	_build.select_group(73)
	_build.move_selected()
	_aim(Vector3(2, 0, 2))
	_check(_build.confirm() and _build.count() == 1 and _build.selected_group == 73, "搬家保留房屋編號")
	var moved := _build.export_state()
	_check(moved[0]["group"] == 73 and moved[0]["x"] == 2.0, "新址存檔只記同一編號")
	_build.undo()
	_check(_build.export_state() == before, "復原搬家只留下原件")
	_build.select_group(73)
	_build.move_selected()
	_build.import_state(moved)
	_build.cancel()
	_check(_build.export_state() == moved and not _build.can_undo(), "讀檔後不會套回舊搬移草稿")
	return true


func _terrain() -> bool:
	_build._add_entry("table", Vector3(22, -0.66, 0), 0, 90)
	_build.begin("planter")
	_aim(Vector3(20, 0, 0))
	_check(_build.valid and absf(_build.focus_point().y + DigShape.DEPTHS[3]) < 0.01, "家具落在窪底，不吸向旁邊的家具")
	_aim(Vector3.ZERO)
	_ground.position.y -= 0.45
	await physics_frame
	# 模擬剛完成地形重建，尚未顯示新落點的那一幀。
	_build._anchor.y = 0.0
	_check(not _build.confirm() and "再確認" in _build.placement_hint(), "地形變動後不提交舊落點")
	_check(_build.confirm() and absf(_build.export_state()[-1]["y"] + 0.45) < 0.01, "再次確認放在新高度")
	_ground.position.y += 0.45
	return true


func _joints() -> bool:
	_build._add_entry("wall_wood", Vector3(0, 0, 1), 0, 101)
	_build.begin("wall_window")
	_build.rotate_step()
	_aim(Vector3(1, 0, 0))
	_check(_build.confirm(), "牆角可以相接")
	_build.begin("pillar_stone")
	_aim(Vector3(1, 0, 1))
	_check(_build.confirm(), "柱頭可接兩面牆")
	await physics_frame
	_build.begin("floor_wood")
	_aim(Vector3(2, 2.2, 2))
	_check(_build.valid and _build.focus_point().y > 2.0, "單柱可托起平台")
	return true


func _house() -> bool:
	var home := BuildCatalog.parts("hut")
	for part: Dictionary in home:
		_build.begin(part["id"])
		for i: int in part["turn"]:
			_build.rotate_step()
		var point: Vector3 = part["offset"] + Vector3(1, -0.08, 1)
		_aim(point)
		_check(_build.confirm(), "逐件搭建 " + BuildCatalog.label(part["id"]))
		await physics_frame
	_check(_build.count() == home.size(), "從地板到屋頂完整接合")
	_check(not _build.confirm(), "屋頂不重複疊放")
	return true


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", label, " ", _build.focus_point(), " ", _build.placement_hint())
