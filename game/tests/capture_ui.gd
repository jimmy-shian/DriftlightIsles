extends SceneTree

const TIME_LIMIT: float = 110.0

var _out: String = ""
var _only: PackedStringArray = []
var _rows: Array[Dictionary] = []
var _scene: MilestoneOne
var _player: Player
var _hud: GameHud
var _touch: TouchControls


func _initialize() -> void:
	create_timer(TIME_LIMIT).timeout.connect(_give_up)
	_run()


func _give_up() -> void:
	print("CAPTURE_UI TIMEOUT")
	quit(1)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	var size := Vector2i(1280, 720)
	var margins: Array = []
	var scale: float = 1.0
	for arg: String in args.slice(1):
		if arg.begins_with("size="):
			var pair: PackedStringArray = arg.trim_prefix("size=").split("x")
			size = Vector2i(int(pair[0]), int(pair[1]))
		elif arg.begins_with("safe="):
			for part: String in arg.trim_prefix("safe=").split(","):
				margins.append(float(part))
		elif arg.begins_with("scale="):
			scale = float(arg.trim_prefix("scale="))
		elif arg.begins_with("only="):
			_only = arg.trim_prefix("only=").split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	await _wait(3)
	root.size = size
	await _wait(3)
	if root.size != size:
		print("SIZE_FAILED ", root.size)
		quit(1)
		return
	print("CANVAS ", root.get_visible_rect().size)
	await _boot_view()
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _wait(2)
	_scene.get_node("Meter").visible = false
	_player = _scene.player
	_hud = _scene.gameplay.hud
	_touch = _scene.touch
	if margins.size() == 4 and "safe_margins" in _touch:
		_touch.set("safe_margins", Vector4(margins[0], margins[1], margins[2], margins[3]))
	_scene.gameplay.settings.put("time", "day")
	_scene.gameplay.settings.put("weather", "clear")
	_scene.gameplay.settings.put("button_scale", scale)
	await _wait(60)
	await _shot("02_ground_hint")
	_scene.gameplay.hints.dismiss("move")
	await _wait(40)
	await _shot("03_ground")
	if "journal" in args:
		await _journal()
		await _finish()
		return
	var thumb: Vector2 = _touch.get_joystick_zone().position + Vector2(180.0, _touch.get_joystick_zone().size.y - 170.0)
	_press(thumb, true)
	for i: int in range(1, 10):
		_drag(thumb + Vector2(12.0 * i, -76.0 * sin(i * 0.17)))
		await process_frame
	await _shot("04_ground_joystick")
	_press(thumb + Vector2(108.0, -76.0), false)
	await _wait(30)
	await _instrument()
	await _air()
	await _water()
	await _fishing()
	await _build()
	await _panels()
	await _finish()


func _finish() -> void:
	var file: FileAccess = FileAccess.open(_out.path_join("layout.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_rows, "\t"))
	file.close()
	_scene.queue_free()
	await _wait(3)
	print("CAPTURE_UI DONE ", _rows.size())
	quit()


func _boot_view() -> void:
	if not _wanted("01_boot"):
		return
	var boot: Control = (load("res://scenes/boot/boot_screen.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	boot.set_process(false)
	await _wait(6)
	await _save("01_boot")
	boot.queue_free()
	while ResourceLoader.load_threaded_get_status(BootScreen.NEXT_SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	await _wait(2)


func _instrument() -> void:
	var stand: Vector3 = _hud.instrument_point
	if not stand.is_finite():
		print("NO_INSTRUMENT")
		return
	_scene.gameplay.inventory.hold("sky_lyre")
	await _put(stand + Vector3(0.0, 0.3, 2.2), 40)
	await _shot("05_near_instrument")
	_hud.open_instrument()
	await _wait(64)
	await _shot("06_instrument_panel")
	_hud._close_instrument()
	_scene.gameplay.inventory.hold("")
	await _wait(4)


func _air() -> void:
	await _put(_scene.world.point("spawn") + Vector3.UP * 0.3, 30)
	_player.intent.request_takeoff()
	await _wait(70)
	_scene.gameplay.hints.visible = false
	await _shot("07_closed_wing")
	var primary := _touch.get_primary_center()
	_press(primary, true)
	await _wait(15)
	_drag(primary + Vector2.DOWN * 59.0 * _touch.get_ui_scale())
	await _shot("07_descend")
	_press(primary + Vector2.DOWN * 59.0 * _touch.get_ui_scale(), false)
	await _wait(12)
	_player.intent.request_toggle_wing()
	await _wait(40)
	await _shot("08_open_wing")
	_scene.gameplay.settings.put("mirrored", true)
	await _shot("08_mirrored")
	_scene.gameplay.settings.put("mirrored", false)
	_player.intent.thrust = true
	await _wait(20)
	await _shot("09_thrust")
	_player.intent.thrust = false


func _water() -> void:
	var pool: Vector3 = Gameplay.POOL_AT
	await _put(pool - Vector3.UP * 1.1, 100)
	print("POOL_STATE ", _player.state)
	await _shot("10_swim")
	_player.intent.request_jump()
	await _wait(70)
	print("DIVE_STATE ", _player.state)
	await _shot("11_dive")
	var pond: Vector3 = _deep_pond()
	await _put(pond, 80)
	print("POND_STATE ", _player.state, " depth ", pond.y - _player.global_position.y)
	await _shot("12_home_pond")


func _deep_pond() -> Vector3:
	var best := Vector3.ZERO
	var deepest: float = -INF
	for bucket: Array in _scene.gameplay.fishing._water.values():
		for row: Array in bucket:
			var at: Vector3 = row[0]
			if Vector2(at.x, at.z).length() > 100.0 or absf(at.y) > 2.0:
				continue
			var hit: Dictionary = _ray(at)
			if hit.is_empty():
				continue
			var deep: float = at.y - (hit["position"] as Vector3).y
			if deep > deepest and deep < 6.0:
				deepest = deep
				best = at
	print("POND_POINT ", best, " bed_depth ", deepest)
	return best


func _ray(at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 20.0, 1)
	return _player.get_world_3d().direct_space_state.intersect_ray(query)


func _bank() -> Vector3:
	var fishing: FishingSystem = _scene.gameplay.fishing
	var spot: Dictionary = fishing.spots[0]
	var center: Vector3 = spot["center"]
	for extra: float in [0.6, 1.2, 1.8, 2.5]:
		for step: int in 24:
			var at: Vector3 = center + Vector3(cos(step * TAU / 24.0), 0.0, sin(step * TAU / 24.0)) * (float(spot["radius"]) + extra)
			var hit: Dictionary = _ray(at)
			if hit.is_empty():
				continue
			var height: float = (hit["position"] as Vector3).y
			if height > center.y + 0.05 and height < center.y + 1.5:
				return Vector3(at.x, height, at.z)
	return center


func _fishing() -> void:
	var fishing: FishingSystem = _scene.gameplay.fishing
	var bank: Vector3 = _bank()
	await _put(bank + Vector3.UP * 0.2, 50)
	var ahead: Vector3 = (fishing.spots[0]["center"] as Vector3) - _player.global_position
	_scene.follow.yaw = atan2(-ahead.x, -ahead.z)
	await _wait(30)
	await _shot("13_near_water")
	fishing.cast()
	await _wait(8)
	await _shot("14_fishing_cast")
	for i: int in 400:
		if fishing.phase == FishingSystem.Phase.WAITING:
			break
		await physics_frame
	await _shot("15_fishing_wait")
	for i: int in 900:
		if fishing.phase == FishingSystem.Phase.BITE:
			break
		await physics_frame
	await _shot("16_fishing_bite")
	if fishing.phase == FishingSystem.Phase.BITE:
		fishing.press()
	await _wait(40)
	await _shot("17_fishing_reel")
	fishing.species = FishingSystem.SPECIES[1]
	fishing._enter(FishingSystem.Phase.CAUGHT)
	await _shot("18_fishing_caught")
	fishing.keep()
	_hud.toast("收好了，小魚住進水族袋")
	await _wait(6)
	await _shot("19_toast")


func _build() -> void:
	await _put(_scene.world.point("spawn") + Vector3.UP * 0.3, 40)
	_hud.toggle_build()
	await _shot("20_build_parts")
	_hud._pick_tab(_hud._raw_grid)
	await _shot("20_raw_empty")
	_hud._show_tab(false)
	var count := ceili(_hud._parts_grid.get_child_count() / float(GameHud.CHIPS_PER_PAGE))
	for i: int in range(1, count):
		_hud._turn_page(1)
		await _shot("20_build_parts_%d" % (i + 1))
	_hud._turn_page(1)
	_hud._show_tab(true)
	await _shot("21_build_homes")
	_hud.build.begin("hut")
	await _wait(20)
	await _shot("22_build_placing")
	for i: int in 6:
		_scene.gameplay.inventory.add("wood")
		_scene.gameplay.inventory.add("flower")
	_hud.build.confirm()
	_hud.build.cancel()
	_hud.build.select_group(1)
	await _wait(4)
	await _shot("23_build_selected")
	_player.intent.request_takeoff()
	await _wait(60)
	await _shot("24_build_flying")
	_hud._toggle_panel(true)
	await _shot("25_build_bag")
	_hud._toggle_panel(true)
	_hud.toggle_build()


func _panels() -> void:
	await _put(_scene.world.point("spawn") + Vector3.UP * 0.3, 40)
	_hud._toggle_panel(true)
	await _shot("26_bag")
	_hud._bag_panel.show_category("instrument")
	await _shot("26_instruments")
	_hud._bag_panel.show_category("plant")
	_hud._toggle_panel(true)
	for pane: MenuPanel in [_hud._menu, _hud._map, _hud._codex, _hud._story]:
		_hud._open_page(pane)
		await _shot("26_" + pane.get_script().resource_path.get_file().get_basename())
		_hud.go_back()
	_scene.gameplay.save_failed = true
	_hud._open_page(_hud._menu)
	await _shot("26_save_warning")
	_hud.go_back()
	_scene.gameplay.save_failed = false
	_hud.toggle_settings()
	for page: int in SettingsPanel.PAGES.size() + 1:
		_hud._settings_panel.show_page(page)
		_hud._layout.call_deferred()
		await _shot("27_settings_%d" % page)
	_hud.toggle_settings()
	_scene.gameplay.settings.put("mirrored", true)
	await _shot("28_mirrored")
	_scene.gameplay.settings.put("mirrored", false)
	_scene.gameplay.settings.put("show_hud", false)
	await _shot("29_hud_hidden")


# 最後才放入展示用物資與夥伴，避免干擾新手狀態。場景不寫入存檔。
func _journal() -> void:
	var game := _scene.gameplay
	# 等開場的發現通知退場，確認材料需求有顯示空間。
	await _wait(120)
	for kind: String in ItemCatalog.CONVERT:
		game.inventory.add(kind)
	for i: int in 23:
		game.inventory.add("soil")
	_hud.toggle_build()
	_hud._pick_tab(_hud._raw_grid)
	await _shot("30_raw")
	_hud.build.begin("hut")
	await _shot("30_cost")
	_hud.build.cancel()
	_hud._pick_tab(_hud._raw_grid)
	_hud._turn_page(1)
	await _shot("30_raw_ores")
	_hud._set_ring(true)
	await _shot("34_ring_place")
	_hud._ring.show_face("stock")
	await _shot("34_ring_stock")
	_hud.build.begin("raw_stone")
	_hud._ring.show_face("place")
	await _shot("34_ring_preview")
	_hud.confirm_build()
	_hud.build.cancel()
	if not _hud.build._entries.is_empty():
		_hud.build.select_group(_hud.build._entries[-1]["group"])
		_hud._ring.show_face("cut")
		_hud.build.start_cut()
		_hud.build.cutter.lean()
		for i: int in 40:
			await process_frame
		await _shot("35_cutting")
		_hud.build.confirm_cut()
		_hud.build.select_group(0)
		await _shot("35_cut")
	_hud._set_ring(false)
	_hud.toggle_build()
	_hud.toggle_settings()
	_hud._settings_panel.show_page(SettingsPanel.PAGES.size())
	await _shot("36_storage")
	_hud._settings_panel.ask_import({"world_id": "0123456789abcdef", "name": "世界 2", "world_schema_version": 1, "saved_at": 1798000000.0, "twin": {"name": "世界 1", "saved_at": 1798000000.0}})
	await _shot("36_import")
	var worlds: Array[Dictionary] = [{"path": "a", "active": true, "readable": true, "name": "世界 1", "world_id": "0123456789abcdef", "saved_at": 1798000000.0}, {"path": "b", "active": false, "readable": true, "name": "世界 2", "world_id": "9876543210abcdef", "saved_at": 1797000000.0}]
	_hud._settings_panel.show_worlds(worlds)
	await _shot("36_worlds")
	_hud._settings_panel.show_cleanup({SaveCleanup.DRAFT: [], SaveCleanup.BACKUP: [{"path": "a", "bytes": 204800, "sha": "b"}]})
	await _shot("36_cleanup")
	_hud._settings_panel.ask_clear(SaveCleanup.BACKUP)
	await _shot("36_clear")
	_hud.toggle_settings()
	_hud._open_page(_hud._bag_panel)
	_hud._bag_panel.show_category("mineral")
	await _shot("30_convert")
	_hud.go_back()
	_hud._open_page(_hud._life)
	await _shot("31_empty")
	_hud._life.show_page("garden")
	await _shot("31_garden")
	for fish: String in SpeciesBook.FISH:
		game.fishing.bag[fish] = 1
	_hud._life.show_page("fish")
	await _shot("31_fish")
	var fox := game.life.roster.add("fox", "住在雲朵另一邊的小小雪狐")
	game.life.roster.add("penguin", "雪球")
	game.life.roster.add("crane", "日光")
	game.life.roster.add("deer", "松果")
	_hud._life.show_page("friends")
	await _shot("31_roster")
	_hud._life.pick(fox)
	await _shot("31_name")
	_hud.go_back()
	_hud._open_page(_hud._map)
	await _wait(5)
	_hud._map.side_button.pressed.emit()
	_hud._map.add_here()
	await _shot("32_added")
	_hud._map.begin_rename()
	await _shot("32_name")
	_hud._map.name_field.text = "山丘上的小樹"
	_hud._map.finish_rename()
	_hud._map._toggle_favorite()
	await _shot("32_mark")
	_hud.go_back()
	_hud._open_page(_hud._story, game.stories.order[0])
	await _shot("33_reader")
	_hud._story.close()


func _put(at: Vector3, frames: int) -> void:
	_player.intent.release_all()
	_player.velocity = Vector3.ZERO
	_player.global_position = at
	_player._set_state(Player.State.JUMP)
	_player.reset_physics_interpolation()
	_scene.follow.snap()
	for i: int in frames:
		await physics_frame
	_scene.follow.snap()


func _press(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	root.push_input(event)


func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = root.get_final_transform() * at
	root.push_input(event)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _wanted(view: String) -> bool:
	if _only.is_empty():
		return true
	for piece: String in _only:
		if view.begins_with(piece):
			return true
	return false


func _shot(view: String) -> void:
	await _wait(5)
	_measure(view)
	if _wanted(view):
		await _save(view)


func _save(view: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
	print("VIEW ", view)


func _measure(view: String) -> void:
	var items: Array[Dictionary] = []
	for button: Button in _hud._buttons:
		if button.is_visible_in_tree():
			items.append({"name": _button_name(button), "rect": _rect(button.get_global_rect())})
	if _touch.visible:
		var reach: float = _touch.primary_radius()
		items.append({"name": "primary:" + _touch.primary_icon(), "rect": _rect(Rect2(_touch.get_primary_center() - Vector2.ONE * reach, Vector2.ONE * reach * 2.0))})
		if _touch.has_side_button():
			items.append({"name": "side:" + _touch.side_icon(), "rect": _rect(_touch.get_wing_rect())})
	var panels: Array[Dictionary] = []
	for panel: Control in _hud._panels:
		if panel.is_visible_in_tree():
			panels.append({"name": str(panel.name), "rect": _rect(panel.get_global_rect())})
	_rows.append({"view": view, "state": _player.state, "canvas": [root.get_visible_rect().size.x, root.get_visible_rect().size.y], "traveler": _rect(_traveler()), "buttons": items, "panels": panels})


func _button_name(button: Button) -> String:
	for property: Dictionary in _hud.get_property_list():
		if int(property["type"]) == TYPE_OBJECT and _hud.get(str(property["name"])) == button:
			return str(property["name"])
	return button.text if button.text != "" else button.accessibility_name


func _rect(rect: Rect2) -> Array[int]:
	return [roundi(rect.position.x), roundi(rect.position.y), roundi(rect.size.x), roundi(rect.size.y)]


func _traveler() -> Rect2:
	var camera: Camera3D = root.get_camera_3d()
	var area := Rect2()
	var first: bool = true
	for corner: Vector3 in [Vector3(0.45, 0.0, 0.45), Vector3(-0.45, 0.0, -0.45), Vector3(0.45, 1.8, -0.45), Vector3(-0.45, 1.8, 0.45)]:
		var at: Vector3 = _player.global_position + corner
		if camera == null or camera.is_position_behind(at):
			continue
		var spot: Vector2 = camera.unproject_position(at)
		if first:
			area = Rect2(spot, Vector2.ZERO)
			first = false
		else:
			area = area.expand(spot)
	return area
