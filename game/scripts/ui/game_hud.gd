class_name GameHud
extends CanvasLayer

signal save_requested
signal overlay_changed

const EASE_MS: int = 350
const CHIPS_PER_PAGE: int = 3
const TOOL_SIZE: Vector2 = Vector2(96.0, 96.0)
const SIDE_PAD := 48.0
const EDGE_PAD := 32.0
const TOOL_GAP: float = 10.0
const TOOL_SLOTS: int = 4
const TAB_SIZE: Vector2 = Vector2(96.0, 96.0)
const PAGE_ARROW: Vector2 = Vector2(96.0, 96.0)
const CARD_SIZE: Vector2 = Vector2(96.0, 96.0)
const CARD_GAP: int = 7
const TRAY_GAP: int = 8
const TRAY_SPREAD: int = 12
const PAGE_FOOT: float = 34.0
const TEXT_SIZE: int = 24
const TILE_TEXT: float = 25.0
const CLOSE_SIZE: float = 96.0
const ACTION_SIZE: Vector2 = Vector2(96.0, 96.0)
const FISHING_DEPTH: float = 1.15
const RETURN_SIZE: Vector2 = Vector2(280.0, 108.0)
const RETURN_SMALL: Vector2 = Vector2(96.0, 96.0)
const HIDDEN_SETTINGS_ALPHA: float = 0.45

const TAP_SLOP: float = 16.0
const TAP_TIME: float = 0.35

var player: Player
var build: BuildSystem
var fishing: FishingSystem
var touch: TouchControls
var settings: GameSettings
var instrument_point: Vector3 = Vector3.INF
var context_kind: String = ""

var _pages: Dictionary = {}
var _removing_preview: bool = false
var _page_back: Button
var _page_next: Button
var _instrument: InstrumentPanel
var _settings_panel: SettingsPanel

var _root: Control
var _build_toggle: Button
var _bag_toggle: Button
var _help_toggle: Button
var _context: Button
var _build_panel: PanelContainer
var _rotate: Button
var _place: Button
var _move: Button
var _remove: Button
var _undo: Button
var _tab_parts: Button
var _tab_homes: Button
var _parts_grid: GridContainer
var _homes_grid: GridContainer
var _tab_raw: Button
var _raw_grid: GridContainer
var _deeds: GridContainer
var _glue: Button
var _split: Button
var _keep_plan: Button
var _tab_grid: GridContainer
var _erasing: String = ""
var _lacking: bool = false
var _cost: PanelContainer
var _cost_label: Label
var _cost_icon: TextureRect
var _ring: BuildRing
var _ring_toggle: Button
var _ring_open: bool = false
var _chips: Dictionary = {}
var _counts: Dictionary[String, Label] = {}
var _meter: PanelContainer
var _meter_label: Label
var _progress: ProgressBar
var _eased_at: int = -1000
var _tension: ProgressBar
var _card: PanelContainer
var _card_label: Label
var _keep: Button
var _release: Button
var _house: Button
var _game: Gameplay
var _bag_panel: BagPanel
var _menu: MainMenu
var _map: MapPanel
var _codex: CodexPanel
var _life: LifePanel
var _shape: ShapePanel
var _story: StoryPanel
var _current: MenuPanel
var _return_menu: bool = false
var _dig: Button
var _fill: Button
var _return: Button
var _bag_close: Button
var _toast: PanelContainer
var _toast_label: Label
var _toast_icon: TextureRect
var _toast_time: float = 0.0
var _buttons: Array[Button] = []
var _panels: Array[Control] = []
var _displays: Array[Control] = []
var _tiles: Array[Button] = []
var _system: Array[Button] = []
var _held: Dictionary = {}
var _taps: Dictionary = {}
var _clock: float = 0.0
var _swap_button: Button
var _swap_until: float = 0.0
var _slides: Dictionary[int, SoftSlider] = {}
var _drags: Dictionary[int, Dictionary] = {}


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.theme = readable_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.draw.connect(_draw_system_guides)
	touch.hud_visibility_changed.connect(_root.queue_redraw)
	_build_toggle = add_system_button("build", "建造")
	_bag_toggle = add_system_button("bag", "背包")
	_help_toggle = add_system_button("menu", "選單")
	_context = SideKey.new()
	(_context as SideKey).touch = touch
	_context.focus_mode = Control.FOCUS_NONE
	_context.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.add_child(_context)
	_buttons.append(_context)
	SoftTheme.wear(_context, "fish")
	_context.draw.connect(func() -> void: TouchControls.gold_arc(_context, _context.size * 0.5, _context.size.y * 0.42))
	SoftTheme.dress(_context, "orb")
	_make_build_panel()
	_make_fishing_panels()
	_dig = _tile(_root, "shovel", "挖地", TOOL_SIZE)
	_fill = _tile(_root, "fill", "填回", TOOL_SIZE)
	_dig.hide()
	_fill.hide()
	_fill.visibility_changed.connect(_queue_layout)
	_dig.pressed.connect(_work.bind(false))
	_fill.pressed.connect(_work.bind(true))
	_return = _button(_root, "回到平台", RETURN_SIZE)
	_return.hide()
	_return.pressed.connect(func() -> void: _game.return_to_safety())
	_toast = _panel(_root, false)
	_toast.add_theme_stylebox_override("panel", SoftTheme.inscription())
	# 輸入名字時的提示也要看得見，仍由下方的面板接收觸控。
	_toast.z_index = 1
	var toast_row := _row(_toast)
	toast_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_icon = SoftTheme.stamp("save_verify", 36)
	_toast_icon.hide()
	toast_row.add_child(_toast_icon)
	_toast_label = _label(toast_row, "")
	_toast.hide()
	_cost = _panel(_root, false)
	_cost.add_theme_stylebox_override("panel", SoftTheme.inscription())
	var cost_row := _row(_cost)
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_icon = SoftTheme.stamp("cost", 40)
	cost_row.add_child(_cost_icon)
	_cost_label = _label(cost_row, "")
	_cost.hide()
	_build_toggle.pressed.connect(toggle_build)
	_bag_toggle.pressed.connect(_toggle_panel.bind(true))
	_help_toggle.pressed.connect(_open_menu)
	_context.button_down.connect(_on_context_down)
	_context.button_up.connect(fishing.release_press)
	_context.visibility_changed.connect(_reset_context_press)
	_instrument = InstrumentPanel.new()
	_instrument.make_button = _button
	_instrument.make_close = _close_button
	_root.add_child(_instrument)
	_panels.append(_instrument)
	_instrument.close_button.pressed.connect(_close_instrument)
	_instrument.hide()
	_settings_panel = SettingsPanel.new()
	_settings_panel.settings = settings
	_settings_panel.make_button = _button
	_settings_panel.make_close = _close_button
	_settings_panel.make_arrow = _arrow
	_settings_panel.make_slider = _slider
	_root.add_child(_settings_panel)
	_panels.append(_settings_panel)
	_settings_panel.close_button.pressed.connect(toggle_settings)
	_settings_panel.hide()
	fishing.phase_changed.connect(_on_phase_changed)
	build.preview_changed.connect(_refresh_build)
	build.aim_missed.connect(func() -> void: toast("那裡沒有地面，建材留在原位"))
	fishing.blocked.connect(func() -> void: toast("水面被擋住了，換個位置再拋"))
	build.noticed.connect(func(message: String) -> void: toast(message))
	build.plans.changed.connect(_sync_plans)
	build.rotation_blocked.connect(func(message: String) -> void: toast(message))
	touch.layout_changed.connect(_queue_layout)
	_refresh_build()
	_on_phase_changed(fishing.phase)
	_queue_layout()


static func readable_theme() -> Theme:
	var result: Theme = SoftTheme.theme()
	result.default_font_size = TEXT_SIZE
	result.set_font_size(&"font_size", &"Label", TEXT_SIZE)
	return result


func _adopt(parent: Node, button: Button) -> Button:
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	_buttons.append(button)
	return button


func _round(parent: Node, icon: String, size: float) -> Button:
	return _adopt(parent, SoftTheme.round_button(icon, size))


func _tile(parent: Node, icon: String, caption: String, size: Vector2) -> Button:
	var button: Button = SoftTheme.tile_button(icon, caption, size)
	if parent == _root:
		SoftTheme.dress(button, "orb")
	_tiles.append(button)
	return _adopt(parent, button)


func add_system_button(icon: String, caption: String) -> Button:
	var button: Button = _tile(_root, icon, caption, TouchControls.SYSTEM_TILE)
	button.set_meta(&"system", true)
	SoftTheme.dress(button, "bare")
	button.button_down.connect(_root.queue_redraw)
	button.button_up.connect(_root.queue_redraw)
	_system.append(button)
	_queue_layout()
	return button


func _close_button(parent: Node) -> Button:
	return _round(parent, "close_seal", CLOSE_SIZE)


func _button(parent: Node, text: String, size: Vector2) -> Button:
	var button: Button = SoftTheme.button(text, size)
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	return _adopt(parent, button)


func _arrow(parent: Node, icon: String, size: Vector2) -> Button:
	var button: Button = SoftTheme.round_button(icon if icon != "" else "prev", size.y)
	button.custom_minimum_size = size
	return _adopt(parent, button)


func _slider(parent: Node, size: Vector2) -> SoftSlider:
	var slider := SoftSlider.new()
	slider.custom_minimum_size = size
	parent.add_child(slider)
	_buttons.append(slider)
	return slider


func _panel(parent: Node, solid: bool = true) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", SoftTheme.panel() if solid else SoftTheme.note())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP if solid else Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	if solid:
		_panels.append(panel)
	else:
		_displays.append(panel)
	return panel


func _label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", TRAY_GAP)
	parent.add_child(column)
	return column


func _make_build_panel() -> void:
	_build_panel = _panel(_root)
	var tray: PaintedBox = SoftTheme.panel()
	tray.content_margin_top = 9.0
	tray.content_margin_bottom = 9.0
	tray.tone.a = 0.78
	tray.content_margin_left = 12.0
	tray.content_margin_right = 12.0
	_build_panel.add_theme_stylebox_override("panel", tray)
	var actions: HBoxContainer = _row(_build_panel)
	actions.add_theme_constant_override("separation", TRAY_SPREAD)
	var tabs := _row(actions)
	tabs.add_theme_constant_override("separation", CARD_GAP)
	SoftTheme.divide_columns(tabs)
	tabs.draw.connect(func() -> void: SoftTheme.divider(tabs, tabs.size.x + TRAY_SPREAD * 0.5))
	_tab_parts = _button(tabs, "零件", TAB_SIZE)
	_tab_raw = _button(tabs, "原料", TAB_SIZE)
	_tab_homes = _button(tabs, "整屋", TAB_SIZE)
	SoftTheme.symbol(_tab_parts, "parts")
	SoftTheme.symbol(_tab_raw, "stack")
	SoftTheme.symbol(_tab_homes, "homes")
	_rotate = _tile(_root, "rotate", "旋轉", TOOL_SIZE)
	_place = _tile(_root, "place", "放下", TOOL_SIZE)
	_move = _tile(_root, "move", "移動", TOOL_SIZE)
	_remove = _tile(_root, "remove", "移除", TOOL_SIZE)
	_undo = _tile(_root, "undo", "復原", TOOL_SIZE)
	_page_back = _arrow(actions, "prev", PAGE_ARROW)
	_parts_grid = GridContainer.new()
	_raw_grid = GridContainer.new()
	_homes_grid = GridContainer.new()
	_deeds = GridContainer.new()
	for grid: GridContainer in [_parts_grid, _raw_grid, _homes_grid, _deeds]:
		grid.columns = CHIPS_PER_PAGE + 2
		grid.add_theme_constant_override("h_separation", CARD_GAP)
		grid.add_theme_constant_override("v_separation", CARD_GAP)
		actions.add_child(grid)
		SoftTheme.divide_columns(grid)
	_page_next = _arrow(actions, "next", PAGE_ARROW)
	for id: String in BuildCatalog.ORDER:
		if BuildCatalog.available(id):
			_chip(_parts_grid, id, CARD_SIZE)
	for id: String in BuildCatalog.TEMPLATE_ORDER:
		_chip(_homes_grid, id, CARD_SIZE)
	for id: String in BuildCatalog.RAW_ORDER:
		var chip: Button = _chip(_raw_grid, id, CARD_SIZE)
		_counts[id] = _count_badge(chip)
	_glue = _tile(_deeds, "glue", "黏合", CARD_SIZE)
	_split = _tile(_deeds, "split", "拆開", CARD_SIZE)
	_keep_plan = _tile(_deeds, "blueprint_save", "存藍圖", CARD_SIZE)
	_glue.pressed.connect(build.start_glue)
	_split.pressed.connect(build.split_selected)
	_keep_plan.pressed.connect(_store_plan)
	_tab_parts.pressed.connect(_pick_tab.bind(_parts_grid))
	_tab_raw.pressed.connect(_pick_tab.bind(_raw_grid))
	_tab_homes.pressed.connect(_pick_tab.bind(_homes_grid))
	_rotate.pressed.connect(build.rotate_step)
	_place.pressed.connect(_press_swapped.bind(_place, confirm_build))
	_move.pressed.connect(_press_swapped.bind(_move, func() -> void: build.move_selected()))
	_remove.pressed.connect(build.remove_selected)
	_undo.pressed.connect(build.undo)
	_page_back.pressed.connect(_turn_page.bind(-1))
	_page_next.pressed.connect(_turn_page.bind(1))
	_make_ring()
	_sync_plans()
	_show_tab(false)


func _make_ring() -> void:
	_ring_toggle = _tile(_root, "rotate", "展開工具環", TOOL_SIZE)
	SoftTheme.wear(_ring_toggle, "overview")
	_ring_toggle.pressed.connect(_set_ring.bind(true))
	_ring = BuildRing.new()
	_root.add_child(_ring)
	_panels.append(_ring)
	_ring.setup(_tile)
	_ring.closed.connect(_set_ring.bind(false))
	var placing := func() -> bool: return build.current != ""
	var chosen := func() -> bool: return build.selected_group != 0 and build.current == ""
	_ring_item("place", "place", "放下", confirm_build, placing)
	_ring_item("place", "close", "取消", build.cancel, placing)
	_ring_item("place", "move", "移動", build.move_selected, chosen)
	_ring_item("place", "remove", "移除", build.remove_selected, chosen)
	_ring_item("place", "rotate", "旋轉", build.rotate_step, func() -> bool: return build.current != "" or build.selected_group != 0)
	_ring_item("place", "undo", "復原", build.undo, build.can_undo)
	_ring_item("place", "parts", "零件", _leave_ring.bind(_parts_grid))
	_ring_item("place", "homes", "整屋", _leave_ring.bind(_homes_grid))
	for id: String in BuildCatalog.RAW_ORDER:
		_ring_item("stock", id, BuildCatalog.label(id), _take_raw.bind(id), func() -> bool: return _supply(id) > 0 or build.current == id)
	var cutting := func() -> bool: return build.cutter.active()
	_ring_item("cut", "lab_cut", "開始切削", build.start_cut, func() -> bool: return build.can_cut() and not build.cutter.active())
	_ring_item("cut", "place", "切下", build.confirm_cut, cutting)
	_ring_item("cut", "rotate", "轉向", build.cutter.turn, cutting)
	_ring_item("cut", "lab_separate", "傾斜", build.cutter.lean, cutting)
	_ring_item("cut", "zoom_in", "多切", build.cutter.step.bind(1), cutting)
	_ring_item("cut", "zoom_out", "少切", build.cutter.step.bind(-1), cutting)
	_ring_item("cut", "close", "取消切削", build.cutter.stop, cutting)
	_ring_item("group", "glue", "黏合", build.start_glue, chosen)
	_ring_item("group", "split", "拆開", build.split_selected, func() -> bool: return build.current == "" and build.selected_size() > 1)
	_ring_item("group", "blueprint_save", "存藍圖", _store_plan, chosen)
	build.cut_done.connect(func(kind: String, removed: int) -> void: toast("切下%s %d／%d" % [ItemCatalog.label(kind), removed, BuildCut.SHARES], 1.8, ItemCatalog.icon_key(kind)))
	_ring.hide()


func _ring_item(face: String, icon: String, title: String, action: Callable, wanted: Callable = Callable()) -> void:
	var made: Button = _tile(_ring.holder(), icon, title, BuildRing.CARD)
	made.pressed.connect(func() -> void:
		if _ring.accepts(made):
			action.call())
	_ring.add_item(face, made, wanted)


func _take_raw(id: String) -> void:
	build.begin(id)
	_ring.show_face("place")


func _supply(id: String) -> int:
	return _game.inventory.supply(BuildCatalog.PIECES[id]["raw"]) if _game != null else 0


func _set_ring(open: bool) -> void:
	_ring_open = open
	if open:
		_ring.show_face("cut" if build.can_cut() else "place")
	else:
		build.cutter.stop()
	_refresh_build()


func _leave_ring(grid: GridContainer) -> void:
	_set_ring(false)
	_pick_tab(grid)


func _turn_page(step: int) -> void:
	var chips: Array[Node] = _tab_grid.get_children().filter(func(chip: Node) -> bool: return not chip.is_queued_for_deletion())
	var shown: Array[Node] = []
	for chip: Button in chips:
		if chip.get_meta(&"stowed", false):
			chip.hide()
		else:
			shown.append(chip)
	var per: int = CHIPS_PER_PAGE if shown.size() > CHIPS_PER_PAGE + 2 else maxi(shown.size(), 1)
	var pages: int = maxi(ceili(float(shown.size()) / per), 1)
	# 最後一頁不足三項時也保留空位，翻頁鍵留在原處。
	_tab_grid.custom_minimum_size.x = CHIPS_PER_PAGE * (CARD_SIZE.x + CARD_GAP) - CARD_GAP if pages > 1 else 0.0
	var page: int = posmod(mini(int(_pages.get(_tab_grid, 0)), pages - 1) + step, pages)
	_pages[_tab_grid] = page
	for i: int in shown.size():
		(shown[i] as Button).visible = i / per == page
	_page_back.visible = pages > 1 and _tab_grid.visible
	_page_next.visible = _page_back.visible
	_queue_layout()


func _pick_tab(grid: GridContainer) -> void:
	if build.selected_group != 0:
		build.select_group(0)
	_open_tab(grid)


func _open_tab(grid: GridContainer) -> void:
	_tab_grid = grid
	SoftTheme.mark(_tab_parts, grid == _parts_grid)
	SoftTheme.mark(_tab_raw, grid == _raw_grid)
	SoftTheme.mark(_tab_homes, grid == _homes_grid)
	_refresh_tray()


func _refresh_tray() -> void:
	var chosen: bool = build.selected_group != 0 and build.current == ""
	for grid: GridContainer in [_parts_grid, _raw_grid, _homes_grid]:
		grid.visible = grid == _tab_grid and not chosen
	_deeds.visible = chosen
	_split.visible = build.selected_size() > 1
	SoftTheme.mark(_glue, build.gluing)
	SoftTheme.describe(_split, "拆這件" if not build.selected_piece.is_empty() else "拆開")
	_turn_page(0)


func _count_badge(chip: Button) -> Label:
	var badge := _label(chip, "0")
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_override("font", SoftTheme.bold())
	badge.add_theme_font_size_override("font_size", 20)
	badge.add_theme_color_override("font_color", SoftTheme.PINE)
	var paper := SoftTheme.groove(Color("f3e6c9", 0.92), 14)
	paper.shadow_color = Color(SoftTheme.INK, 0.16)
	paper.shadow_size = 2
	paper.content_margin_left = 8.0
	paper.content_margin_right = 8.0
	badge.add_theme_stylebox_override("normal", paper)
	badge.custom_minimum_size.x = 32.0
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return badge


func _refresh_stock() -> void:
	if _game == null:
		return
	for id: String in BuildCatalog.RAW_ORDER:
		var amount: int = _supply(id)
		var chip: Button = _chips[id]
		var badge: Label = _counts[id]
		if badge.text != str(amount):
			badge.text = str(amount)
			badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
		SoftTheme.describe(chip, "%s，有%d份" % [BuildCatalog.label(id), amount])
		chip.set_meta(&"stowed", BuildCatalog.snap_kind(id) == "gem" and amount == 0 and build.current != id)
	var words: PackedStringArray = []
	var need: Dictionary = build.needs()
	for kind: String in need:
		words.append("%s×%d" % [ItemCatalog.label(kind), need[kind]])
	var lack: String = build.shortage_text() if not need.is_empty() else ""
	_lacking = lack != ""
	var shown: String = "cost"
	if BuildCatalog.is_raw(build.current):
		shown = build.current
	elif need.size() == 1:
		shown = ItemCatalog.icon_key(need.keys()[0])
	_cost_icon.texture = SoftTheme.glyph(shown)
	_cost_label.add_theme_color_override("font_color", Color("893e2a") if _lacking else SoftTheme.PINE)
	var total: String = "用 " + "、".join(words)
	_message_text(_cost_label, total + "　" + lack if _lacking else total)
	_cost.set_meta(&"wanted", not need.is_empty())
	_refresh_tray()


func _store_plan() -> void:
	var id: String = build.save_plan()
	if id != "":
		toast("記下%s，在整屋那一頁可以再用" % build.plans.label(id))


func _sync_plans() -> void:
	var ids: Array[String] = build.plans.ids()
	for id: String in _chips.keys():
		if id.begins_with(BuildPlans.PREFIX) and not ids.has(id):
			var old: Button = _chips[id]
			_chips.erase(id)
			_expire_held(old)
			_buttons.erase(old)
			old.hide()
			old.queue_free()
	for id: String in ids:
		if not _chips.has(id):
			var chip: Button = _button(_homes_grid, build.plans.label(id), CARD_SIZE)
			SoftTheme.symbol(chip, "blueprint")
			_count_badge(chip).text = id.trim_prefix(BuildPlans.PREFIX)
			chip.pressed.connect(_on_plan.bind(id))
			_chips[id] = chip
	_name_plans()
	if _tab_grid != null:
		_turn_page(0)


func _name_plans() -> void:
	if build.current != _erasing:
		_erasing = ""
	for id: String in _chips:
		if not id.begins_with(BuildPlans.PREFIX):
			continue
		var title: String = build.plans.label(id)
		var chip: Button = _chips[id]
		SoftTheme.wear(chip, "remove" if build.current == id else "blueprint")
		SoftTheme.describe(chip, "刪除" + title if build.current == id else title)


func _on_plan(id: String) -> void:
	if build.current != id:
		build.begin(id)
	elif _erasing == id:
		_erasing = ""
		build.erase_plan(id)
		toast("藍圖刪掉了，蓋好的房子不受影響")
	else:
		_erasing = id
		toast("再按一次就刪掉這張藍圖")


func _chip(grid: GridContainer, id: String, size: Vector2) -> Button:
	var chip: Button = _button(grid, BuildCatalog.label(id), size)
	SoftTheme.symbol(chip, id if BuildCatalog.is_raw(id) else "part_" + id)
	chip.pressed.connect(build.begin.bind(id))
	_chips[id] = chip
	return chip


func _make_fishing_panels() -> void:
	_meter = _panel(_root, false)
	var column: VBoxContainer = _column(_meter)
	_meter_label = _label(column, "")
	_progress = _bar(column, "收線", SoftTheme.GOLD)
	_tension = _bar(column, "魚線", SoftTheme.MIST)
	_card = _panel(_root)
	var frame: PaintedBox = SoftTheme.panel()
	frame.content_margin_top = 10.0
	frame.content_margin_bottom = 18.0
	_card.add_theme_stylebox_override("panel", frame)
	var card: VBoxContainer = _column(_card)
	_card_label = _label(card, "")
	SoftTheme.heading(_card_label, 26)
	var row: HBoxContainer = _row(card)
	_release = _button(row, "放回水裡", ACTION_SIZE)
	_keep = _button(row, "收進水族袋", ACTION_SIZE)
	_house = _button(row, "養在家園", ACTION_SIZE)
	SoftTheme.symbol(_release, "release")
	SoftTheme.symbol(_keep, "keep")
	SoftTheme.symbol(_house, "stock")
	_house.pressed.connect(_on_house)
	_release.pressed.connect(_on_release)
	_keep.pressed.connect(_on_keep)


func _bar(parent: Node, title: String, color: Color) -> ProgressBar:
	var row: HBoxContainer = _row(parent)
	_label(row, title)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(190, 26)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rail := SoftTheme.groove(Color(SoftTheme.SIDE, 0.22), 13)
	rail.border_color = Color(SoftTheme.INK, 0.28)
	rail.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", rail)
	var fill := SoftTheme.groove(Color(color, 0.88), 13)
	fill.shadow_size = 2
	fill.shadow_color = Color(color, 0.24)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar


func setup_exploration(game: Gameplay) -> void:
	_game = game
	build.cut_started.connect(func(_at: Vector3) -> void: game.hints.dismiss("build"))
	var hint := game.hints.panel()
	hint.visibility_changed.connect(_place_messages)
	hint.item_rect_changed.connect(_place_messages)
	build.inventory = game.inventory
	game.gather.build = build
	game.dig.ores.gather = game.gather
	game.inventory.changed.connect(_refresh_stock)
	_refresh_stock()
	_menu = MainMenu.new()
	_menu.visibility_changed.connect(_root.queue_redraw)
	_map = MapPanel.new()
	_bag_panel = BagPanel.new()
	_codex = CodexPanel.new()
	_story = StoryPanel.new()
	_life = LifePanel.new()
	_shape = ShapePanel.new()
	for panel: MenuPanel in [_menu, _map, _bag_panel, _codex, _story, _life, _shape]:
		panel.make_button = _button
		panel.make_close = _close_button
		panel.setup(game)
		_root.add_child(panel)
		_panels.append(panel)
		panel.closed.connect(_menu_closed)
		panel.resized.connect(_center_page.bind(panel))
	_bag_close = _bag_panel.close_button
	_menu.map_requested.connect(_menu_choice.bind(_map))
	_menu.bag_requested.connect(_menu_choice.bind(_bag_panel))
	_menu.codex_requested.connect(_menu_choice.bind(_codex))
	_menu.story_requested.connect(_menu_choice.bind(_story))
	_menu.life_requested.connect(_menu_choice.bind(_life))
	_menu.settings_requested.connect(_menu_choice.bind(null))
	_queue_layout()


func _center_page(panel: MenuPanel) -> void:
	if panel.visible:
		panel.position = touch.get_safe_rect().get_center() - panel.size * 0.5


func _work(fill: bool) -> void:
	if _game == null or overlay_open() or _game.dig.busy() or _game.stories.performance != null:
		return
	if fill:
		_game.dig.fill()
	else:
		_game.dig.act()


func _queue_layout() -> void:
	_layout.call_deferred()


func _draw_system_guides() -> void:
	if _menu != null and _menu.visible:
		_root.draw_rect(Rect2(Vector2.ZERO, _root.size), Color(SoftTheme.PAPER, 0.35))
	if not touch.hud_visible or overlay_open():
		return
	if not _system.is_empty():
		var column := _system[0].get_rect().merge(_system.back().get_rect())
		var fog := column.grow_individual(55, 75, 55, 75)
		_root.draw_texture_rect(SoftTheme.slab("orb"), fog, false, Color(Color.WHITE, 0.86))
		var x := column.end.x if touch.mirrored else column.position.x
		PaintedBox.pencil(_root.get_canvas_item(), Vector2(x, column.position.y), column.size.y, Color(SoftTheme.INK, 0.54), true)
		for button: Button in _system:
			if SoftTheme.is_dark(button):
				_root.draw_circle(Vector2(x, button.get_rect().get_center().y), 5.0, SoftTheme.CLAY, true, -1, true)
	_draw_tool_pair(_dig, _fill)
	_draw_tool_pair(_undo, _remove)
	_draw_tool_pair(_rotate, _place if _place.visible else _move)


func _draw_tool_pair(first: Button, second: Button) -> void:
	if not first.visible or not second.visible:
		if first == _undo and first.visible != second.visible:
			var single := first if first.visible else second
			SoftTheme.knob(_root.get_canvas_item(), single.get_rect().get_center(), 98.0, Color(SoftTheme.PAPER, 0.93))
		return
	var a := first.get_rect().get_center()
	var b := second.get_rect().get_center()
	var row := first.get_rect().merge(second.get_rect())
	var paper := SoftTheme.panel()
	paper.tone.a = 0.74 if first == _dig else 0.82
	_root.draw_style_box(paper, row if first == _dig else row.grow(-12.0))
	var middle := a.lerp(b, 0.5)
	var vertical := absf(a.x - b.x) > absf(a.y - b.y)
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	PaintedBox.pencil(_root.get_canvas_item(), middle - axis * 25.0, 50.0, Color(SoftTheme.INK, 0.43), vertical)


func _layout() -> void:
	var safe: Rect2 = touch.get_safe_rect()
	var top := safe.position.y + EDGE_PAD
	# 系統鈕始終貼齊安全區外緣。放大飛行鍵時只收窄上下留白，橫向位置保持不動。
	var room := touch.get_primary_center().y - TouchControls.SWITCH_TOP * touch.get_ui_scale() - safe.position.y
	var count := _system.size()
	var scale := minf(touch.system_scale(), maxf(1.0, (room - 8.0) / (count * TouchControls.SYSTEM_TILE.y)))
	var span := TouchControls.SYSTEM_TILE * scale
	var free := room - span.y * count
	var pad := clampf(free * 0.4, 2.0, TouchControls.EDGE)
	var gap := clampf((free - pad - 2.0) / maxi(count - 1, 1), 0.0, TouchControls.SYSTEM_GAP)
	var x := _from_edge(TouchControls.EDGE + span.x * 0.5)
	for i: int in count:
		var y := safe.position.y + pad + span.y * 0.5 + (span.y + gap) * i
		_place_tile(_system[i], Vector2(x, y), span, scale)
	_root.queue_redraw()
	# 圓章置於原弧形觸控區中心，保留既有滑動與按壓範圍。
	_place_tile(_context, touch.get_context_center(), TOOL_SIZE, 1.0)
	for panel: Control in _panels + _displays:
		panel.reset_size()
	var floor_y: float = safe.end.y - EDGE_PAD
	_build_panel.position = Vector2(_tray_x(safe, _build_panel), floor_y - _build_panel.size.y)
	# 收線時讓出側鍵完整的扇形觸控區，放大按鈕也能按住收線。
	var reel_edge := _from_edge(TouchControls.PRIMARY_INSET.x + touch.arc_outer() * touch.get_ui_scale() + TOOL_GAP)
	var meter_x := _center_x(_meter, safe)
	meter_x = maxf(meter_x, reel_edge) if touch.mirrored else minf(meter_x, reel_edge - _meter.size.x)
	_meter.position = Vector2(meter_x, floor_y - _meter.size.y)
	var home_x := safe.end.x - SIDE_PAD - _return.size.x if touch.mirrored else safe.position.x + SIDE_PAD
	_return.position = Vector2(home_x, top)
	_ring.position = Vector2(_tray_x(safe, _ring), floor_y - _ring.size.y)
	var toggle_x := _from_edge(safe.size.x - SIDE_PAD - TOOL_SIZE.x * 0.5)
	_place_tile(_ring_toggle, Vector2(toggle_x, top + TOOL_SIZE.y * 0.5), TOOL_SIZE, 1.0)
	_card.position = Vector2(_center_x(_card, safe), safe.end.y - _card.size.y - 16.0)
	if _current != null:
		_current.position = safe.get_center() - _current.size * 0.5
	_settings_panel.position = Vector2(_center_x(_settings_panel, safe), safe.position.y + (safe.size.y - _settings_panel.size.y) * 0.5)
	var keys_x := maxf(safe.position.x, safe.end.x - InstrumentPanel.RIGHT_GAP - _instrument.size.x)
	_instrument.position = Vector2(keys_x, safe.end.y - InstrumentPanel.BOTTOM_GAP - _instrument.size.y)
	_place_tools(safe, floor_y)
	_place_messages()


func _place_messages() -> void:
	var safe := touch.get_safe_rect()
	var y := safe.position.y + TouchControls.EDGE
	if _game != null and _game.hints.panel().is_visible_in_tree():
		y = maxf(y, _game.hints.panel().get_global_rect().end.y + TRAY_GAP)
	var page: Control = _current if _current != null else (_settings_panel if _settings_panel.visible else null)
	if page != null and page.is_visible_in_tree():
		var edge: float = page.get_global_rect().end.y - PAGE_FOOT - _toast.size.y
		_toast.position = Vector2(safe.get_center().x - _toast.size.x * 0.5, edge)
	for panel: Control in [_toast, _cost]:
		if panel == _toast and page != null:
			continue
		panel.position = Vector2(safe.get_center().x - panel.size.x * 0.5, y)


func _from_edge(inset: float) -> float:
	var safe: Rect2 = touch.get_safe_rect()
	return safe.position.x + inset if touch.mirrored else safe.end.x - inset


func _center_x(panel: Control, safe: Rect2) -> float:
	return clampf((_root.size.x - panel.size.x) * 0.5, safe.position.x, maxf(safe.end.x - panel.size.x, safe.position.x))


func _tray_x(safe: Rect2, tray: Control) -> float:
	var wide: float = tray.size.x
	var clear: float = TouchControls.PRIMARY_REACH * touch.get_ui_scale() + CARD_GAP
	var middle: float = _center_x(tray, safe)
	if touch.mirrored:
		return clampf(middle, touch.get_primary_center().x + clear, maxf(safe.end.x - wide, 0.0))
	return maxf(minf(middle, touch.get_primary_center().x - clear - wide), safe.position.x)


func _place_tile(button: Button, center: Vector2, span: Vector2, scale: float) -> void:
	button.add_theme_font_size_override("font_size", roundi(TILE_TEXT * scale))
	button.custom_minimum_size = span
	button.size = span
	button.position = center - span * 0.5


func _place_tools(safe: Rect2, floor_y: float) -> void:
	var step := TOOL_SIZE.x + TOOL_GAP
	var zone := touch.traveler_zone()
	var mid := zone.get_center().x
	var y := _build_panel.position.y - TOOL_GAP - TOOL_SIZE.y * 0.5
	# 建材盤上方空間足夠時排成一列。寬螢幕讓出中央旅人，兩邊各放兩鍵。
	var split := zone.size.x * 0.5 + TOOL_GAP if y - TOOL_SIZE.y * 0.5 < zone.end.y else TOOL_GAP * 0.5
	var room := absf(touch.get_primary_center().x - mid) - TouchControls.PRIMARY_REACH * touch.get_ui_scale()
	var row: Array[Button] = [_undo, _remove, _rotate, _place]
	for i: int in TOOL_SLOTS:
		var offset := split + TOOL_SIZE.x * 0.5 + (step if i == 0 or i == 3 else 0.0)
		var direction := -1.0 if (i < 2) != touch.mirrored else 1.0
		var at := Vector2(mid + direction * offset, y)
		# 飛行鍵內移後，窄畫面將旋轉放在確認上方，兩鍵都保留完整熱區。
		if i >= 2 and room < split + step * 2.0:
			at.x = mid + direction * minf(split + TOOL_SIZE.x * 0.5, room - TOOL_SIZE.x * 0.5 - 2.0)
			if i == 2:
				at.y -= step
		_place_tile(row[i], at, TOOL_SIZE, 1.0)
	_place_tile(_move, _place.position + TOOL_SIZE * 0.5, TOOL_SIZE, 1.0)
	# 地形工具與建造盤互斥，兩者使用同一片拇指區。
	var center := Vector2(safe.get_center().x, floor_y - TOOL_SIZE.y * 0.5)
	if _meter.visible or _card.visible:
		var info := _meter if _meter.visible else _card
		center.x = info.position.x - step if not touch.mirrored else info.position.x + info.size.x + step
	var half := Vector2.RIGHT * step * (-0.5 if touch.mirrored else 0.5)
	_place_tile(_dig, center + half if _fill.visible else center, TOOL_SIZE, 1.0)
	_place_tile(_fill, center - half, TOOL_SIZE, 1.0)


func toggle_build() -> void:
	if _game != null and _game.dig.busy():
		return
	if fishing.phase == FishingSystem.Phase.CAUGHT:
		toast("先決定小魚要去哪裡")
		return
	fishing.cancel()
	_taps.clear()
	build.set_active(not build.active)
	if build.active and player.state == Player.State.OPEN_WING:
		player.intent.request_toggle_wing()
	_close_overlays()
	if not build.active:
		save_requested.emit()
	_refresh_build()


func _press_swapped(button: Button, action: Callable) -> void:
	if button != _swap_button and _clock < _swap_until:
		return
	_swap_button = button
	_swap_until = _clock + BuildRing.SETTLE_SEC
	action.call()


func confirm_build() -> void:
	if not build.confirm():
		toast(build.placement_hint())


func _message_text(label: Label, words: String) -> void:
	# 混合材料的藍圖可能列出十多種原料，留出兩側的操作空間。
	var wrap := words.length() > 30
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = 760.0 if wrap else 0.0
	label.text = words


func toast(text: String, seconds: float = 2.4, icon: String = "") -> void:
	_toast_icon.visible = not icon.is_empty()
	if _toast_icon.visible:
		_toast_icon.texture = SoftTheme.glyph(icon)
	_message_text(_toast_label, text)
	_toast_time = seconds
	_toast.modulate.a = 1.0
	_toast.show()
	_queue_layout()


func is_over_ui(point: Vector2) -> bool:
	for panel: Control in _panels:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return true
	return _button_at(point) != null


func _toggle_panel(bag: bool) -> void:
	if bag:
		_open_page(_bag_panel)
	else:
		toggle_settings()


func _open_menu() -> void:
	if not touch.hud_visible:
		toggle_settings()
	else:
		_open_page(_menu)


func show_menu() -> void:
	if _current == _menu:
		_menu.refresh()
	else:
		_open_page(_menu)


func _menu_choice(panel: MenuPanel) -> void:
	if panel == null:
		toggle_settings()
	else:
		_open_page(panel)
	_return_menu = true


func _open_page(panel: MenuPanel, story_id: String = "") -> void:
	var closing: bool = _current == panel
	_close_overlays()
	if closing:
		return
	_current = panel
	if story_id != "":
		if not _story.open_story(story_id):
			_current = null
			return
	else:
		panel.open()
	_overlay_moved()


func _menu_closed() -> void:
	_return_menu = false
	_current = null
	_overlay_moved()


func toggle_settings() -> void:
	var opening: bool = not _settings_panel.visible
	_close_overlays()
	_settings_panel.visible = opening
	_overlay_moved()


func open_instrument() -> void:
	if build.active or fishing.is_busy() or _game.dig.busy():
		return
	_close_overlays()
	_instrument.visible = true
	_instrument.preload_current()
	_overlay_moved()


func open_life() -> void:
	_close_overlays()
	_current = _life
	_life.open_near()
	_overlay_moved()


func _close_instrument() -> void:
	_instrument.hide()
	_overlay_moved()


func _overlay_moved() -> void:
	_cancel_pointers()
	overlay_changed.emit()
	get_tree().set_group(DesktopControls.GROUP, &"blocked", overlay_open())
	_refresh_build()
	_refresh_fishing()


func _close_overlays() -> void:
	_return_menu = false
	if _current != null:
		_current.close()
		return
	if not overlay_open():
		return
	_settings_panel.hide()
	_instrument.hide()
	_overlay_moved()


func overlay_open() -> bool:
	return _current != null or _instrument_open() or (_settings_panel != null and _settings_panel.visible)


func _instrument_open() -> bool:
	return _instrument != null and _instrument.visible


func instrument() -> InstrumentPanel:
	return _instrument


func _show_tab(homes: bool) -> void:
	_open_tab(_homes_grid if homes else _parts_grid)


func _refresh_build() -> void:
	var overlay: bool = overlay_open()
	if overlay:
		_toast.hide()
	var tools: bool = build.active and not overlay
	var placing: bool = build.current != ""
	var selected: bool = build.selected_group != 0
	for button: Button in _system:
		button.visible = not overlay
	if overlay or build.active:
		_dig.hide()
		_fill.hide()
	_build_panel.visible = tools and not _ring_open
	_ring.visible = tools and _ring_open
	_ring_toggle.visible = tools and not _ring_open
	_ring.refresh()
	var loose: bool = tools and not _ring_open
	_rotate.visible = loose and (placing or selected)
	_place.visible = loose and placing
	_move.visible = loose and selected
	_remove.visible = loose and (selected or placing)
	SoftTheme.wear(_remove, "close" if placing else "remove")
	SoftTheme.describe(_remove, "取消" if placing else "移除")
	if placing != _removing_preview:
		_removing_preview = placing
		_expire_held(_remove)
	if placing and _remove.pressed.is_connected(build.remove_selected):
		_remove.pressed.disconnect(build.remove_selected)
		_remove.pressed.connect(build.cancel)
	elif not placing and _remove.pressed.is_connected(build.cancel):
		_remove.pressed.disconnect(build.cancel)
		_remove.pressed.connect(build.remove_selected)
	_undo.visible = loose and build.can_undo()
	for id: String in _chips:
		SoftTheme.mark(_chips[id], build.current == id)
	_name_plans()
	_refresh_stock()
	SoftTheme.describe(_build_toggle, "完成" if build.active else "建造")
	SoftTheme.wear(_build_toggle, "done" if build.active else "build")
	SoftTheme.mark(_build_toggle, build.active)
	SoftTheme.mark(_bag_toggle, _current != null and _current == _bag_panel)
	SoftTheme.mark(_help_toggle, _settings_panel.visible)
	_queue_layout()


func _on_context_down() -> void:
	if build.active or context_kind == "":
		return
	if overlay_open() or _game.dig.busy():
		return
	match context_kind:
		"instrument":
			if _game.instruments.can_play():
				open_instrument()
			return
		"story":
			if _game.stories.can_listen():
				_open_page(_story, _game.stories.near_id)
			return
		"end_show":
			_game.stories.stop_show()
			return
		"helm":
			_open_page(_shape)
			return
		"creature":
			if _game.life.companions.riding != "":
				_game.life.companions.dismount()
				_eased_at = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - _eased_at > EASE_MS:
				open_life()
			return
	if fishing.phase == FishingSystem.Phase.CASTING:
		fishing.cancel()
	else:
		fishing.press()


func _reset_context_press() -> void:
	if _context.visible:
		return
	_expire_held(_context)
	_context.disabled = true
	_context.disabled = false
	fishing.release_press()


func _on_release() -> void:
	fishing.let_go()


func _on_house() -> void:
	if fishing.phase != FishingSystem.Phase.CAUGHT:
		return
	if not fishing.send_home():
		toast("家園池塘找不到合適的水深，先收進水族袋吧")
		return
	save_requested.emit()
	toast("送回家了，小魚住進主島池塘")


func _on_keep() -> void:
	if fishing.phase != FishingSystem.Phase.CAUGHT:
		return
	fishing.keep()
	save_requested.emit()
	toast("收好了，小魚住進水族袋")


func _expire_held(button: Button) -> void:
	for index: int in _held.keys():
		if _held[index] == button:
			_held.erase(index)
			SoftTheme.press(button, false)


func _on_phase_changed(phase: FishingSystem.Phase) -> void:
	match phase:
		FishingSystem.Phase.CASTING:
			_meter_label.text = "拋竿，走動就收竿"
		FishingSystem.Phase.WAITING:
			_meter_label.text = "靜靜等一下，走動就收竿"
		FishingSystem.Phase.BITE:
			_meter_label.text = "上鉤了！點小魚拉起"
		FishingSystem.Phase.CAUGHT:
			_card_label.text = "釣到了 " + str(fishing.species["name"])
	_refresh_fishing()


func _fishing_icon(phase: FishingSystem.Phase) -> String:
	match phase:
		FishingSystem.Phase.BITE:
			return "hook"
		FishingSystem.Phase.REELING:
			return "reel"
		FishingSystem.Phase.CASTING, FishingSystem.Phase.WAITING:
			return "recall"
	return "fish"


func show_return(stage: Player.Stranded) -> void:
	if stage == Player.Stranded.NONE:
		_expire_held(_return)
		_return.hide()
		return
	var small: bool = stage == Player.Stranded.FLYING
	var size: Vector2 = RETURN_SMALL if small else RETURN_SIZE
	_expire_held(_return)
	if small:
		# 先收回說明文字的寬度，再用方形尺寸計算圓章內距。
		_return.text = ""
		_return.custom_minimum_size = size
		_return.size = size
		_return.set_meta(&"paper_tint", Color("edf4f4"))
		SoftTheme.dress(_return, "orb")
		SoftTheme.symbol(_return, "platform", "回到平台")
	else:
		SoftTheme.captioned(_return, "unstuck" if player.is_stuck else "platform", 72)
		SoftTheme.describe(_return, "回到平台")
		_return.text = "回到平台"
	_return.custom_minimum_size = size
	_return.size = size
	_queue_layout()


func _refresh_fishing() -> void:
	var overlay: bool = overlay_open()
	var phase: FishingSystem.Phase = fishing.phase
	_meter.visible = not overlay and phase != FishingSystem.Phase.IDLE and phase != FishingSystem.Phase.CAUGHT
	_card.visible = not overlay and phase == FishingSystem.Phase.CAUGHT
	_progress.get_parent().visible = phase == FishingSystem.Phase.REELING
	_tension.get_parent().visible = phase == FishingSystem.Phase.REELING
	_queue_layout()


func _process(delta: float) -> void:
	_clock += delta
	if _game == null:
		return
	context_kind = ""
	var exploring: bool = not build.active and not overlay_open() and not _game.dig.busy()
	var performing: bool = _game.stories.performance != null
	var work: String = _game.dig.context() if exploring and not performing else ""
	_dig.visible = work != ""
	_fill.visible = _dig.visible and _game.dig.can_fill()
	if _dig.visible:
		var caption: String = "採礦" if work == "mine" else "挖地"
		if _dig.accessibility_name != caption:
			_expire_held(_dig)
			SoftTheme.describe(_dig, caption)
		SoftTheme.wear(_dig, "dig" if work == "mine" else "shovel")
	if exploring and fishing.phase != FishingSystem.Phase.CAUGHT:
		if fishing.is_busy():
			context_kind = "fishing"
		elif performing:
			context_kind = "end_show"
		elif _game.stories.can_listen():
			context_kind = "story"
		elif _game.instruments.can_play():
			context_kind = "instrument"
		elif _can_fish():
			context_kind = "fishing"
		elif _game.life.can_greet():
			context_kind = "creature"
		elif player.state == Player.State.GROUND and _game.shape.near_helm(player.global_position):
			context_kind = "helm"
	_context.visible = context_kind != ""
	touch.context_guide = _context.visible
	if _context.visible:
		var title: String = "演奏"
		match context_kind:
			"story":
				title = "聆聽"
				SoftTheme.wear(_context, "story")
			"creature":
				title = _game.life.context_title()
				SoftTheme.wear(_context, "life_dismount" if _game.life.companions.riding != "" else "life_greet")
			"helm":
				title = "駕駛"
				SoftTheme.wear(_context, "lab_helm")
			"end_show":
				title = "結束"
				SoftTheme.wear(_context, "stop")
			"instrument":
				SoftTheme.wear(_context, ItemCatalog.ITEMS[_game.instruments.kind]["icon"])
			_:
				SoftTheme.wear(_context, _fishing_icon(fishing.phase))
		if context_kind == "fishing":
			match fishing.phase:
				FishingSystem.Phase.IDLE:
					title = "釣魚"
				FishingSystem.Phase.BITE:
					title = "拉起"
				FishingSystem.Phase.REELING:
					title = "收線"
					_progress.value = fishing.progress
					_tension.value = fishing.tension
					_meter_label.text = "魚在掙扎，先鬆手" if fishing.surging() else ("穩穩收線" if fishing.reeling else "按住收線")
				_:
					title = "收竿"
		SoftTheme.describe(_context, title)
	_return.visible = (player.stranded != Player.Stranded.NONE or player.is_stuck) and exploring
	_fade_hidden()
	if build.active:
		_place.modulate = Color.WHITE if build.valid and not _lacking else Color(1.0, 0.78, 0.7, 0.72)
		SoftTheme.mark(_place, build.valid and build.aligned)
	_cost.visible = build.active and not overlay_open() and _cost.get_meta(&"wanted", false) and not _toast.visible
	if _toast.visible:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
		if _toast_time <= 0.0:
			_toast.hide()


func _can_fish() -> bool:
	if not fishing.is_near():
		return false
	var spot: Dictionary = fishing.near_spot()
	return not spot.is_empty() and (spot["center"] as Vector3).y - player.global_position.y < FISHING_DEPTH


func _fade_hidden() -> void:
	var shown: float = 1.0 if touch.hud_visible or build.active or overlay_open() else 0.0
	for item: CanvasItem in _system + [_context, _dig, _fill]:
		item.self_modulate.a = shown
	_help_toggle.self_modulate.a = maxf(shown, HIDDEN_SETTINGS_ALPHA)
	SoftTheme.wear(_help_toggle, "menu" if touch.hud_visible else "settings")
	SoftTheme.describe(_help_toggle, "選單" if touch.hud_visible else "設定")


func touch_rect(button: Button) -> Rect2:
	var rect: Rect2 = button.get_global_rect()
	var extra: Vector2 = (Vector2.ONE * TouchControls.MIN_TOUCH - rect.size).max(Vector2.ZERO) * 0.5
	return rect.grow_individual(extra.x, extra.y, extra.x, extra.y)


func _covers(button: Button, point: Vector2, slack: float = 0.0) -> bool:
	if _current != null:
		var parent: Node = button.get_parent()
		while parent != _root and parent != null:
			if parent is ScrollContainer and not parent.get_global_rect().has_point(point):
				return false
			parent = parent.get_parent()
	if button == _context:
		return touch.on_context(point, slack)
	return touch_rect(button).grow(slack).has_point(point)


func _button_at(point: Vector2) -> Button:
	var modal: Control = _current
	if modal == null:
		modal = _settings_panel if _settings_panel.visible else (_instrument if _instrument_open() else null)
	var found: Button = null
	var best: float = INF
	for button: Button in _buttons:
		if modal != null and not modal.is_ancestor_of(button):
			continue
		if not button.is_visible_in_tree() or not _covers(button, point):
			continue
		var rect: Rect2 = button.get_global_rect()
		var away: float = point.distance_to(point.clamp(rect.position, rect.end))
		if away < best:
			best = away
			found = button
	return found


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		if _slides.has(event.index):
			if _slides[event.index].is_visible_in_tree():
				_slides[event.index].slide(event.position)
		elif _drags.has(event.index):
			_drag_page(event)
		elif not _held.has(event.index) and not overlay_open():
			return
		get_viewport().set_input_as_handled()


func _begin_drag(event: InputEventScreenTouch) -> void:
	if _ring.is_visible_in_tree() and _ring.get_global_rect().has_point(event.position) and _button_at(event.position) == null:
		_drags[event.index] = {"target": _ring, "last": event.position, "moved": true}
		_ring.swipe_start()
		return
	if _current == null:
		return
	var target: Control = null
	if _current == _map and _map.view.get_global_rect().has_point(event.position):
		target = _map.view
	else:
		for scroll: ScrollContainer in _current.find_children("*", "ScrollContainer", true, false):
			if scroll.is_visible_in_tree() and scroll.get_global_rect().has_point(event.position):
				target = scroll
				break
	for drag: Dictionary in _drags.values():
		if drag["target"] == target:
			return
	if target != null:
		_drags[event.index] = {"target": target, "last": event.position, "moved": false}


func _drag_page(event: InputEventScreenDrag) -> void:
	var drag: Dictionary = _drags[event.index]
	var offset: Vector2 = event.position - (drag["last"] as Vector2)
	if not drag["moved"] and offset.length() < TAP_SLOP:
		return
	drag["moved"] = true
	drag["last"] = event.position
	if _held.has(event.index):
		_held[event.index].button_up.emit()
		_held.erase(event.index)
	var target: Control = drag["target"]
	if target == _ring:
		_ring.swipe(offset)
	elif target == _map.view:
		_map.pan(offset)
	elif target is ScrollContainer:
		target.scroll_vertical -= roundi(offset.y)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and not event.canceled:
		_begin_drag(event)
		var button: Button = _button_at(event.position)
		if button != null:
			if not button.disabled and not _held.values().has(button):
				_held[event.index] = button
				button.button_down.emit()
				if button is SoftSlider:
					_slides[event.index] = button
					(button as SoftSlider).slide(event.position)
			get_viewport().set_input_as_handled()
		elif is_over_ui(event.position) or overlay_open():
			get_viewport().set_input_as_handled()
		elif build.active and not touch.is_on_button(event.position):
			_start_tap(event.index, event.position)
		return
	_slides.erase(event.index)
	if _drags.erase(event.index) or overlay_open():
		get_viewport().set_input_as_handled()
	if _held.has(event.index):
		var button: Button = _held[event.index]
		_held.erase(event.index)
		button.button_up.emit()
		if not event.canceled and not button.disabled and button.is_visible_in_tree() and _covers(button, event.position, 12.0):
			button.pressed.emit()
		get_viewport().set_input_as_handled()
	else:
		_finish_tap(event.index, event.position, event.canceled)


func _start_tap(index: int, at: Vector2) -> void:
	_taps[index] = {"at": at, "time": _clock}


func _finish_tap(index: int, at: Vector2, canceled: bool) -> void:
	if not _taps.has(index):
		return
	var tap: Dictionary = _taps[index]
	_taps.erase(index)
	var quick: bool = _clock - float(tap["time"]) < TAP_TIME
	if build.active and not overlay_open() and quick and not canceled and at.distance_to(tap["at"]) < TAP_SLOP:
		build.aim_at(at)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT or click.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if not click.pressed:
			_finish_tap(TouchControls.MOUSE_POINTER, click.position, click.canceled)
		elif build.active and not overlay_open() and not is_over_ui(click.position) and not touch.is_on_button(click.position):
			_start_tap(TouchControls.MOUSE_POINTER, click.position)
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.echo:
		return
	if key.physical_keycode == KEY_E and not key.pressed:
		fishing.release_press()
		return
	if key.pressed and key.physical_keycode == KEY_O and not _instrument_open():
		toggle_settings()
		return
	if key.pressed and not _instrument_open() and not _settings_panel.visible and key.physical_keycode in [KEY_I, KEY_M, KEY_J, KEY_K]:
		_open_page({KEY_I: _bag_panel, KEY_M: _map, KEY_J: _codex, KEY_K: _story}[key.physical_keycode])
		return
	if overlay_open() and key.physical_keycode != KEY_ESCAPE:
		return
	if key.physical_keycode == KEY_E:
		if fishing.phase == FishingSystem.Phase.CAUGHT:
			_on_keep()
		else:
			_on_context_down()
		return
	if not key.pressed:
		return
	match key.physical_keycode:
		KEY_B:
			toggle_build()
		KEY_ESCAPE:
			go_back()
		KEY_R:
			build.rotate_step()
		KEY_ENTER:
			if build.cutter.active():
				build.confirm_cut()
			elif build.active:
				confirm_build()
		KEY_X, KEY_DELETE:
			if build.active and build.current != "":
				build.cancel()
			elif build.active:
				build.remove_selected()
		KEY_G:
			if build.active:
				build.move_selected()
			else:
				_work(false)
		KEY_H:
			_work(true)
		KEY_Z:
			if build.active:
				build.undo()
		KEY_TAB:
			if build.active and _ring_open:
				_ring.turn(1)
			elif build.active:
				_set_ring(true)


func go_back() -> void:
	if _story != null and _current == _story and _story.current != "":
		_story.open_overview()
	elif _return_menu and overlay_open():
		_open_page(_menu)
	elif overlay_open():
		_close_overlays()
	elif build.cutter.active():
		build.cutter.stop()
	elif build.current != "":
		build.cancel()
	elif _ring_open and build.active:
		_set_ring(false)
	elif build.active:
		toggle_build()
	elif fishing.phase == FishingSystem.Phase.CAUGHT:
		toast("先決定小魚要去哪裡")
	elif fishing.is_busy():
		fishing.cancel()
	elif _game.stories.performance != null:
		_game.stories.stop_show()
	else:
		_open_page(_menu)


func _cancel_pointers() -> void:
	var held: Array = _held.values()
	_held.clear()
	for button: Button in held:
		button.button_up.emit()
	_taps.clear()
	_slides.clear()
	_drags.clear()
	if fishing != null:
		fishing.release_press()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		go_back()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_cancel_pointers()
