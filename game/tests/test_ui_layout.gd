extends SceneTree

const SCREENS: Array[Dictionary] = [
	{"name": "16:9", "size": Vector2i(1280, 720), "canvas": Vector2(1280.0, 720.0), "safe": Vector4.ZERO},
	{"name": "20:9 notch", "size": Vector2i(1600, 720), "canvas": Vector2(1600.0, 720.0), "safe": Vector4(72.0, 0.0, 40.0, 20.0)},
	{"name": "4:3", "size": Vector2i(960, 720), "canvas": Vector2(1280.0, 960.0), "safe": Vector4.ZERO},
]
const SLACK: float = 0.6
const PROBE: float = 5.0

var _failures: int = 0
var _passes: int = 0
var _scene: MilestoneOne
var _player: Player
var _game: Gameplay
var _hud: GameHud
var _touch: TouchControls
var _screen: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _frames(4)
	_player = _scene.player
	_game = _scene.gameplay
	_hud = _game.hud
	_touch = _scene.touch
	_check_catalog_art()
	_game.hints.dismiss("move")
	await _stand(_bank())
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_game.fishing.set_physics_process(false)
	for screen: Dictionary in SCREENS:
		root.size = screen["size"]
		_touch.safe_margins = screen["safe"]
		for mirrored: bool in [false, true]:
			for scale: float in [0.8, 1.0, 1.3]:
				_game.settings.put("mirrored", mirrored)
				_game.settings.put("button_scale", scale)
				_screen = "%s mirrored=%s scale=%.1f" % [screen["name"], mirrored, scale]
				await _frames(3)
				_rings()
				await _every_view()
	_game.settings.put("button_scale", 1.0)
	_game.settings.put("mirrored", false)
	for screen: Dictionary in SCREENS:
		root.size = screen["size"]
		_touch.safe_margins = screen["safe"]
		_screen = "tap " + str(screen["name"])
		await _frames(3)
		_check(_hud._root.size.is_equal_approx(screen["canvas"]), "canvas really is %s, got %s" % [screen["canvas"], _hud._root.size])
		await _taps()
		await _desktop()
	await _pond()
	print("TEST_UI_LAYOUT ", "PASSED %d" % _passes if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


# 圖集測試可單獨執行。實際物品、物種與設定的對照在載入遊戲後檢查。
func _check_catalog_art() -> void:
	var art := SoftTheme.INDEX.REGIONS
	for key: String in BuildCatalog.RAW_ORDER:
		_check(art.has(key) and _hud._chips[key].icon == SoftTheme.glyph(key), "原料盤缺少 " + key)
	for key: String in ItemCatalog.CONVERT:
		var icon := ItemCatalog.icon(key)
		_check(icon != null and icon == _hud._bag_panel.convert_buttons[key].icon and icon != SoftTheme.glyph("bag"), "背包原料缺少 " + key)
		var target: String = ItemCatalog.CONVERT[key][0]
		_check(ItemCatalog.icon(target) == SoftTheme.glyph(target), "背包成品缺少 " + target)
	for book: Dictionary in [SpeciesBook.LAND, SpeciesBook.FISH, Garden.PLANTS, SpeciesBook.FORMS]:
		for key: String in book:
			_check(art.has("life_" + key), "夥伴或種植缺少 " + key)
	for key: String in SettingsPanel.ROW_ICONS.values():
		_check(art.has(key), "設定缺少 " + key)


func _every_view() -> void:
	_check(_hud._root.size.is_equal_approx(root.get_visible_rect().size), "hud fills the screen")
	_touch.set_water(false, false)
	_touch.set_flight(false, false)
	await _inspect("near water")
	_check(_hud.context_kind == "fishing", "fishing offered at the bank")
	_touch.set_flight(true, false)
	await _inspect("closed")
	_touch.set_flight(true, true)
	await _inspect("open")
	_player.stranded = Player.Stranded.CAUGHT
	_hud.show_return(_player.stranded)
	await _inspect("caught")
	_player.stranded = Player.Stranded.FLYING
	_hud.show_return(_player.stranded)
	await _inspect("flying home")
	_player.stranded = Player.Stranded.NONE
	_hud.show_return(_player.stranded)
	_touch.set_water(true, false)
	await _inspect("swim")
	_touch.set_water(false, true)
	await _inspect("dive")
	_touch.set_water(false, false)
	_touch.set_flight(false, false)
	for phase: FishingSystem.Phase in FishingSystem.Phase.values():
		_game.fishing.species = FishingSystem.SPECIES[0]
		_game.fishing._enter(phase)
		await _inspect("fishing %d" % phase)
	_game.fishing._enter(FishingSystem.Phase.IDLE)
	_hud.toast("收好了，小魚住進水族袋")
	await _inspect("toast")
	_touch.set_flight(true, false)
	_hud.toggle_build()
	await _inspect("build")
	_hud._pick_tab(_hud._raw_grid)
	await _inspect("原料盤")
	_hud._show_tab(false)
	_hud._set_ring(true)
	for face: Dictionary in BuildRing.FACES:
		_hud._ring.show_face(face["id"])
		await _inspect("工具環 " + face["title"])
	_hud.build.begin("raw_soil")
	_hud._ring.show_face("place")
	await _inspect("工具環放置")
	_hud._set_ring(false)
	await _inspect("原料預覽")
	_check(_hud._cost_icon.texture == SoftTheme.glyph("raw_soil"), "用料欄顯示土塊圖示")
	_hud.build.cancel()
	_hud.build.begin("hut")
	await _inspect("placing")
	_hud.build.cancel()
	_hud.build.selected_group = 1
	_hud.build._history.append([])
	_hud.build.preview_changed.emit()
	_hud._show_tab(true)
	await _inspect("selected")
	_hud._show_tab(false)
	_hud._toggle_panel(true)
	await _inspect("build bag", true)
	_hud._toggle_panel(true)
	_hud.build.selected_group = 0
	_hud.build._history.clear()
	_hud.toggle_build()
	_touch.set_flight(false, false)
	_hud._toggle_panel(true)
	await _inspect("bag", true)
	_hud._bag_panel.show_category("instrument")
	await _inspect("樂器袋", true)
	_hud._bag_panel.show_category("plant")
	_hud._toggle_panel(true)
	for page: MenuPanel in [_hud._menu, _hud._codex, _hud._story, _hud._map, _hud._life, _hud._shape]:
		_hud._open_page(page)
		await _inspect(page.get_script().resource_path, true)
		if page == _hud._life:
			_hud._life.show_page("garden")
			await _inspect("種植", true)
		elif page == _hud._menu:
			_game.save_failed = true
			page.refresh()
			await _inspect("存檔警告", true)
			_game.save_failed = false
			page.refresh()
		_hud.go_back()
	_hud.open_instrument()
	await _inspect("instrument", true)
	_hud._close_instrument()
	_hud.toggle_settings()
	var fixed := Vector2.INF
	for page: int in SettingsPanel.PAGES.size() + 1:
		_hud._settings_panel.show_page(page)
		await _inspect("settings %d" % page, true)
		var at: Vector2 = _hud._settings_panel._tabs[0].global_position
		_check(fixed == Vector2.INF or at.is_equal_approx(fixed), "settings tabs stay in place")
		fixed = at
	_hud._settings_panel.ask_import({"world_id": "0123456789abcdef", "name": "世界 2", "saved_at": 1798000000.0, "missing": 2, "twin": {"name": "世界 1", "saved_at": 1798000000.0}})
	await _inspect("匯入確認", true)
	var rows: Array[Dictionary] = []
	for i: int in 5:
		rows.append({"path": str(i), "active": i == 0, "readable": true, "name": "十二個字的世界名稱測試用", "world_id": "0123456789abcdef", "saved_at": 1798000000.0})
	_hud._settings_panel.show_worlds(rows)
	await _inspect("世界清單", true)
	_hud._settings_panel.show_cleanup({SaveCleanup.DRAFT: [], SaveCleanup.BACKUP: [{"path": "a", "bytes": 2048, "sha": "b"}]})
	await _inspect("清理備份", true)
	_hud._settings_panel.ask_clear(SaveCleanup.BACKUP)
	await _inspect("清除確認", true)
	_hud.toggle_settings()


func _inspect(view: String, modal: bool = false) -> void:
	await _frames(3)
	var safe: Rect2 = _touch.get_safe_rect().grow(SLACK)
	var zone: Rect2 = _touch.traveler_zone()
	if not modal:
		var last_y := -INF
		for system_button: Button in _hud._system:
			var tile := system_button.get_global_rect()
			var edge := tile.position.x - safe.position.x if _touch.mirrored else safe.end.x - tile.end.x
			_check(absf(edge - TouchControls.EDGE) <= SLACK * 2.0, "%s 系統鈕貼齊安全邊緣 %s" % [view, tile])
			_check(tile.position.y >= last_y - SLACK, "%s 系統鈕固定直排" % view)
			last_y = tile.end.y
		var stamp := _touch._body_rect(TouchControls.PRIMARY_BODY)
		var center := stamp.position + Vector2.ONE * stamp.size.x * 0.5
		_check(center.is_equal_approx(_touch.get_primary_center()) and _touch.on_primary(center), "%s 飛行圓鈕對齊拇指按壓中心" % view)
	var shapes: Array[Dictionary] = []
	for button: Button in _hud._buttons:
		if button.is_visible_in_tree():
			var rect: Rect2 = _hud.touch_rect(button)
			var ancestor: Node = button.get_parent()
			while ancestor != null:
				if ancestor is ScrollContainer:
					rect = rect.intersection(ancestor.get_global_rect())
				ancestor = ancestor.get_parent()
			if not rect.has_area():
				continue
			var label := button.text if not button.text.is_empty() else button.accessibility_name
			if button.has_meta(&"glyph") and button.get_meta(&"kind", "") != "switch":
				var glyph_id: String = button.get_meta(&"glyph")
				_check(SoftTheme.INDEX.REGIONS.has(glyph_id) and button.icon != null, "%s 圖集含 %s" % [view, glyph_id])
				_check(not label.is_empty(), "%s 圖示 %s 具備名稱" % [view, glyph_id])
			shapes.append({"name": "%s#%d" % [label, button.get_index()], "rect": rect, "has": func(point: Vector2) -> bool: return _hud._covers(button, point), "button": button})
	if _touch.visible:
		shapes.append({"name": "primary", "rect": _around(_touch.get_primary_center(), TouchControls.PRIMARY_REACH), "has": _touch.on_primary})
		if _touch.has_side_button():
			shapes.append({"name": "wing", "rect": _touch.get_wing_rect(), "has": func(point: Vector2) -> bool: return _touch.on_wing(point)})
	for i: int in shapes.size():
		var shape: Dictionary = shapes[i]
		var rect: Rect2 = shape["rect"]
		_check(safe.encloses(rect), "%s: %s inside safe area %s in %s" % [view, shape["name"], rect, safe])
		var hit_size: Vector2 = _hud.touch_rect(shape["button"]).size if shape.has("button") else rect.size
		_check(minf(hit_size.x, hit_size.y) >= TouchControls.MIN_TOUCH - SLACK or shape["name"] == "wing" or shape.get("button") == _hud._context, "%s: %s touch size %s" % [view, shape["name"], rect.size])
		if not modal:
			_check(not _touches(shape, _area(zone)), "%s: %s clear of traveler %s" % [view, shape["name"], rect])
		for j: int in range(i + 1, shapes.size()):
			_check(not _touches(shape, shapes[j]), "%s: %s apart from %s %s %s" % [view, shape["name"], shapes[j]["name"], rect, shapes[j]["rect"]])
	if _hud._context.is_visible_in_tree():
		_check(safe.encloses(_hud._context.get_global_rect()), "%s 情境圖示完整留在安全範圍" % view)
		_check(_hud._context.icon != null and _hud._context.accessibility_name != "", "%s 情境鈕有圖示及輔助名稱" % view)
	for panel: Control in _hud._panels + _hud._displays:
		if not panel.is_visible_in_tree():
			continue
		var area: Rect2 = panel.get_global_rect()
		_check(safe.encloses(area), "%s: panel inside safe area %s in %s" % [view, area, safe])
		if not modal:
			_check(not area.grow(-1.0).intersects(zone), "%s: panel clear of traveler %s %s" % [view, area, zone])
		for shape: Dictionary in shapes:
			if shape.has("button") and panel.is_ancestor_of(shape["button"]):
				_check(area.grow(SLACK).encloses(shape["rect"]), "%s: %s stays on its panel" % [view, shape["name"]])
			else:
				_check(not _touches(shape, _area(area.grow(-1.0))), "%s: %s apart from panel %s %s" % [view, shape["name"], shape["rect"], area])


func _around(center: Vector2, reach: float) -> Rect2:
	return Rect2(center, Vector2.ZERO).grow(reach * _touch.get_ui_scale())


func _area(rect: Rect2) -> Dictionary:
	return {"rect": rect, "has": func(point: Vector2) -> bool: return rect.has_point(point)}


func _touches(a: Dictionary, b: Dictionary) -> bool:
	var common: Rect2 = (a["rect"] as Rect2).intersection(b["rect"]).grow(-SLACK)
	if common.size.x <= 0.0 or common.size.y <= 0.0:
		return false
	var steps: Vector2 = (common.size / PROBE).ceil()
	for y: int in int(steps.y) + 1:
		for x: int in int(steps.x) + 1:
			var point: Vector2 = common.position + common.size * Vector2(x, y) / steps
			if (a["has"] as Callable).call(point) and (b["has"] as Callable).call(point):
				return true
	return false


func _rings() -> void:
	_touch.set_flight(true, false)
	if is_equal_approx(_touch.button_scale, 1.0):
		var safe := _touch.get_safe_rect()
		var primary := _touch.get_primary_center()
		var side := primary.x - safe.position.x if _touch.mirrored else safe.end.x - primary.x
		_check(absf(side - 288.0) < SLACK and absf(safe.end.y - primary.y - 136.0) < SLACK, "飛行組位於紅圈")
	_overlap()
	_check(_touch.get_wing_rect().size.x >= TouchControls.MIN_TOUCH * _touch.get_ui_scale() - SLACK, "vertical switch is wide enough")
	_touch.set_water(true, false)
	_overlap()
	var center: Vector2 = _touch.get_primary_center()
	var scale: float = _touch.get_ui_scale()
	_check((_touch.arc_outer() - TouchControls.PRIMARY_REACH) * scale >= TouchControls.MIN_TOUCH - SLACK, "arc band is wide enough")
	for angle: float in [60.0, 93.0, 126.0]:
		_check(_touch.on_wing(_touch._arc_point(angle)) and not _touch.on_context(_touch._arc_point(angle)), "upper arc answers at %d" % angle)
	for angle: float in [137.0, 164.0, 192.0]:
		_check(_touch.on_context(_touch._arc_point(angle)) and not _touch.on_wing(_touch._arc_point(angle)), "side arc answers at %d" % angle)
	var corner: Vector2 = _touch.get_context_rect().position + Vector2(4.0, 4.0)
	if _touch.mirrored:
		corner.x = _touch.get_context_rect().end.x - 4.0
	_check(not _touch.on_context(corner) and not _touch.on_wing(corner), "empty corner of the arc is not a key")
	_touch.set_water(false, false)
	_touch.set_flight(false, false)


func _overlap() -> void:
	var center: Vector2 = _touch.get_primary_center()
	var scale: float = _touch.get_ui_scale()
	var side: float = -1.0 if _touch.mirrored else 1.0
	var both: int = 0
	for step: int in 720:
		var way := Vector2(cos(step * TAU / 720.0) * side, -sin(step * TAU / 720.0))
		for reach: int in range(0, 260, 2):
			var point: Vector2 = center + way * reach * scale
			if int(_touch.on_primary(point)) + int(_touch.on_wing(point)) + int(_touch.on_context(point)) > 1:
				both += 1
	_check(both == 0, "main key and arcs never share a point %d" % both)


func _taps() -> void:
	var intent: PlayerIntent = _player.intent
	var fishing: FishingSystem = _game.fishing
	var build: BuildSystem = _game.build
	intent.release_all()
	_touch.set_water(false, false)
	_touch.set_flight(false, false)
	await _frames(3)
	await _tap(_touch.get_primary_center())
	_check(intent.take_jump(), "primary jumps")
	var reach: Rect2 = _touch.get_joystick_zone()
	for at: Vector2 in [reach.position + Vector2(130.0, 60.0), reach.get_center(), Vector2(reach.end.x - 20.0, reach.get_center().y)]:
		_finger(at, true)
		await _frames(1)
		_slide(at + Vector2(0.0, -60.0))
		await _frames(1)
		_check(intent.move.y > 0.2, "movement starts anywhere on its side %s" % at)
		_finger(at + Vector2(0.0, -60.0), false)
		await _frames(1)
		_check(intent.move == Vector2.ZERO, "movement stops on release")
	_touch.set_flight(true, false)
	await _tap(_touch.get_wing_center())
	_check(intent.take_toggle_wing(), "side button toggles the cloak")
	_touch.set_water(true, false)
	await _tap(_touch.get_primary_center())
	_check(intent.take_jump(), "primary dives")
	await _tap(_touch.get_wing_center())
	_check(intent.take_takeoff(), "side button leaps out of water")
	_touch.set_water(false, false)
	_touch.set_flight(false, false)
	await _frames(3)
	var context: Vector2 = _touch.get_context_center()
	await _tap(context)
	_check(fishing.phase == FishingSystem.Phase.CASTING, "context casts")
	await _tap(context)
	_check(fishing.phase == FishingSystem.Phase.IDLE, "context cancels while casting")
	fishing.spot = fishing.near_spot()
	fishing._enter(FishingSystem.Phase.WAITING)
	await _frames(3)
	await _tap(context)
	_check(fishing.phase == FishingSystem.Phase.IDLE, "context cancels while waiting")
	fishing.species = FishingSystem.SPECIES[0]
	fishing._enter(FishingSystem.Phase.BITE)
	await _frames(3)
	_finger(context, true)
	await _frames(2)
	_check(fishing.phase == FishingSystem.Phase.REELING and fishing.reeling, "context hooks and reels")
	_finger(Vector2(700.0, 200.0), false)
	await _frames(2)
	_check(not fishing.reeling, "lifting anywhere stops reeling")
	fishing._enter(FishingSystem.Phase.CAUGHT)
	await _tap_button(_hud._release)
	_check(fishing.phase == FishingSystem.Phase.IDLE, "release fish")
	var kept: int = int(fishing.bag.get("fish_0", 0))
	fishing._enter(FishingSystem.Phase.CAUGHT)
	await _tap_button(_hud._keep)
	_check(int(fishing.bag.get("fish_0", 0)) == kept + 1, "keep fish")
	await _tap_button(_hud._bag_toggle)
	_check(_hud._bag_panel.visible, "bag opens")
	await _tap_button(_hud._bag_close)
	_check(not _hud._bag_panel.visible, "bag closes")
	await _tap_build(build)
	await _tap_overlays()


func _tap_build(build: BuildSystem) -> void:
	build.import_state([])
	await _tap_button(_hud._build_toggle)
	_check(build.active, "build opens")
	await _tap_button(_hud._tab_homes)
	_check(_hud._homes_grid.visible, "homes tab")
	for id: String in BuildCatalog.TEMPLATE_ORDER:
		await _tap_button(_hud._chips[id])
		_check(build.current == id, "pick " + id)
	await _tap_button(_hud._tab_parts)
	_check(_hud._parts_grid.visible, "parts tab")
	var seen: Dictionary = {}
	for page: int in ceili(float(BuildCatalog.ORDER.size()) / GameHud.CHIPS_PER_PAGE):
		for id: String in BuildCatalog.ORDER:
			if (_hud._chips[id] as Button).is_visible_in_tree():
				await _tap_button(_hud._chips[id])
				_check(build.current == id, "pick " + id)
				seen[id] = true
		await _tap_button(_hud._page_next)
	_check(seen.size() == BuildCatalog.ORDER.size(), "every part reachable")
	await _tap_button(_hud._page_back)
	await _tap_button(_hud._page_next)
	_check((_hud._chips["floor_wood"] as Button).visible, "pages turn both ways")
	await _tap_button(_hud._chips["floor_wood"])
	var turn: int = build.turn
	await _tap_button(_hud._rotate)
	_check(build.turn == (turn + 1) % 4, "rotate")
	await _tap_button(_hud._remove)
	_check(build.current == "", "cancel placing")
	build._add_entry("bench", _player.global_position + Vector3(0.0, 0.0, 6.0), 0, 77)
	build.select_group(77)
	await _tap_button(_hud._move)
	_check(build.current == "moving", "move lifts the piece")
	build.valid = true
	build._fixed = true
	build._fixed_point = _player.global_position + Vector3(0.0, 0.0, 6.0)
	_hud.go_back()
	_check(build.current == "" and build.active, "back cancels the piece first")
	build.select_group(77)
	await _tap_button(_hud._remove)
	_check(build.count() == 0, "remove")
	await _tap_button(_hud._undo)
	_check(build.count() == 1, "undo")
	var placed: Array[bool] = [false]
	var mark: Callable = func() -> void: placed[0] = true
	_hud._place.pressed.connect(mark)
	build.begin("bench")
	await _tap_button(_hud._place)
	_hud._place.pressed.disconnect(mark)
	_check(placed[0], "place pressed")
	build.cancel()
	await _tap_button(_hud._build_toggle)
	_check(not build.active, "done leaves build")
	build.import_state([])


func _tap_overlays() -> void:
	var played: Array[int] = []
	var note: Callable = func(index: int) -> void: played.append(index)
	_hud.instrument().note_played.connect(note)
	_hud.open_instrument()
	_check(_hud.instrument().find_children("*", "Button", true, false).size() == InstrumentPanel.NOTE_COUNT + 1, "樂器頁沒有切換分頁")
	for key: Button in _hud.instrument().keys:
		await _tap_button(key)
	_check(played.size() == InstrumentPanel.NOTE_COUNT, "every key plays %d" % played.size())
	_hud.instrument().note_played.disconnect(note)
	await _tap_button(_hud.instrument().close_button)
	_check(not _hud.overlay_open() and _touch.visible, "instrument closes")
	var help := _hud._help_toggle
	var point := help.get_global_rect().get_center()
	_finger(point, true)
	await _frames(1)
	_check(SoftTheme.is_dark(help) and help.icon == SoftTheme.glyph("menu", true), "觸控按下換底座與淺色圖示")
	_finger(point, false)
	await _frames(2)
	_check(not SoftTheme.is_dark(help) and _hud._menu.visible, "觸控放開後開啟選單")
	await _tap_button(_hud._menu.entries["settings"])
	var panel: SettingsPanel = _hud._settings_panel
	_check(panel.visible, "settings open")
	_check(_scene.desktop.blocked, "keyboard waits behind settings")
	for page: int in SettingsPanel.PAGES.size():
		await _tap_button(panel._tabs[page])
		_check(panel._pages[page].visible, "settings page %d" % page)
		for button: Node in panel._pages[page].find_children("*", "Button", true, false):
			var row: int = button.get_parent().get_index()
			var key: String = SettingsPanel.PAGES[page]["rows"][row][0]
			if key in ["mirrored", "button_scale"]:
				continue
			var changes: Array[String] = []
			var listen: Callable = func(changed: String) -> void: changes.append(changed)
			_game.settings.changed.connect(listen)
			if button is SoftSlider:
				var slider: SoftSlider = button
				var goal: float = 0.1 if slider.ratio > 0.5 else 0.9
				await _tap(slider.point_at(goal))
				_check(absf(slider.ratio - goal) < 0.11, "slider %s follows the finger %.2f" % [key, slider.ratio])
			else:
				await _tap_button(button as Button)
			_game.settings.changed.disconnect(listen)
			_check(changes == [key], "setting %s responds" % key)
			if GameSettings.DEFAULTS[key] is bool:
				_game.settings.put(key, GameSettings.DEFAULTS[key])
	await _tap_button(panel.close_button)
	_check(not _hud.overlay_open() and not _scene.desktop.blocked, "settings close")
	_hud.toggle_settings()
	_hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not _hud.overlay_open(), "phone back closes settings")
	_game.hints.show_hint("layout_%s" % _screen, "提示")
	await _frames(3)
	_check(_game.hints.panel().visible, "hint shows")
	_game.settings.put("show_hud", false)
	await _frames(40)
	_check(not _game.hints.panel().visible, "hidden hud clears the hint")
	_check(_hud._build_toggle.self_modulate.a == 0.0 and _hud._context.self_modulate.a == 0.0 and _hud._help_toggle.self_modulate.a > 0.0, "hidden hud keeps only a faint settings button")
	await _tap(_touch.get_primary_center())
	_check(_player.intent.take_jump(), "hidden primary still works")
	await _tap_button(_hud._help_toggle)
	_check(panel.visible, "hidden settings still opens")
	_hud.toggle_settings()
	_game.settings.put("show_hud", true)
	_player.intent.release_all()


func _desktop() -> void:
	var fishing: FishingSystem = _game.fishing
	var build: BuildSystem = _game.build
	await _click(_hud._build_toggle)
	_check(build.active, "mouse opens build")
	await _click(_hud._chips["bench"] if (_hud._chips["bench"] as Button).is_visible_in_tree() else _hud._chips["floor_wood"])
	_check(build.current != "", "mouse picks a part")
	await _key(KEY_X)
	_check(build.current == "" and build.active, "x cancels placing")
	_hud.toggle_settings()
	await _key(KEY_ESCAPE)
	_check(not _hud.overlay_open() and build.active, "escape closes settings before build")
	await _key(KEY_B)
	_check(not build.active, "b leaves build")
	await _click(_hud._bag_toggle)
	_check(_hud._bag_panel.visible, "mouse opens bag")
	await _key(KEY_ESCAPE)
	_check(not _hud._bag_panel.visible, "escape closes bag")
	await _key(KEY_E)
	_check(fishing.phase == FishingSystem.Phase.CASTING, "e casts")
	await _key(KEY_ESCAPE)
	_check(fishing.phase == FishingSystem.Phase.IDLE, "escape puts the rod away")
	fishing.species = FishingSystem.SPECIES[0]
	fishing._enter(FishingSystem.Phase.BITE)
	await _frames(3)
	_press_key(KEY_E, true)
	await _frames(2)
	_check(fishing.reeling, "holding e reels")
	_hud.toggle_settings()
	_press_key(KEY_E, false)
	await _frames(2)
	_check(not fishing.reeling, "releasing e stops reeling behind settings")
	_hud.toggle_settings()
	fishing._enter(FishingSystem.Phase.CAUGHT)
	var kept: int = int(fishing.bag.get("fish_0", 0))
	await _key(KEY_E)
	_check(int(fishing.bag.get("fish_0", 0)) == kept + 1, "e keeps the fish")


func _key(code: Key) -> void:
	_press_key(code, true)
	await _frames(1)
	_press_key(code, false)
	await _frames(2)


func _press_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	root.push_input(event)


func _click(button: Button) -> void:
	await _frames(3)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event)
		await _frames(2)


func _pond() -> void:
	var deep := Vector3.INF
	for bucket: Array in _game.fishing._water.values():
		for row: Array in bucket:
			var at: Vector3 = row[0]
			var hit: Dictionary = _floor(at)
			if not hit.is_empty() and Vector2(at.x, at.z).length() < 100.0 and absf(at.y) < 2.0 and at.y - (hit["position"] as Vector3).y > GameHud.FISHING_DEPTH:
				deep = hit["position"]
	if not deep.is_finite():
		print("SKIP no deep home pond")
		return
	_player.global_position = deep
	_game.fishing._near = true
	await _frames(3)
	_check(_hud.context_kind == "", "no fishing while standing under water")


func _bank() -> Vector3:
	var spot: Dictionary = _game.fishing.spots[0]
	var center: Vector3 = spot["center"]
	for extra: float in [0.6, 1.2, 1.8, 2.5]:
		for step: int in 24:
			var hit: Dictionary = _floor(center + Vector3(cos(step * TAU / 24.0), 0.0, sin(step * TAU / 24.0)) * (float(spot["radius"]) + extra))
			if not hit.is_empty() and (hit["position"] as Vector3).y > center.y + 0.05 and (hit["position"] as Vector3).y < center.y + 1.5:
				return hit["position"]
	return center


func _floor(at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 8.0, at + Vector3.DOWN * 8.0, 1)
	return _player.get_world_3d().direct_space_state.intersect_ray(query)


func _stand(at: Vector3) -> void:
	_player.global_position = at + Vector3.UP * 0.2
	_player.velocity = Vector3.ZERO
	for i: int in 60:
		await physics_frame
	_check(_player.state == Player.State.GROUND, "traveler stands on the bank")


func _tap_button(button: Button) -> void:
	await _frames(3)
	if not button.is_visible_in_tree():
		_check(false, "button hidden: %s %s" % [button.text, button.get_index()])
		return
	await _tap(button.get_global_rect().get_center())


func _tap(at: Vector2) -> void:
	_finger(at, true)
	await _frames(1)
	_finger(at, false)
	await _frames(2)


func _finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	root.push_input(event)


func _slide(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = root.get_final_transform() * at
	root.push_input(event)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
		print("FAIL [", _screen, "] ", label)
