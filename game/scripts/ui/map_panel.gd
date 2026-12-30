class_name MapPanel
extends MenuPanel

const ZOOM_MIN: float = 0.35
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 1.4
const DETAIL_ZOOM: float = 0.8
const NEAR_ZOOM: float = 1.6
const TAP_SLOP: float = 16.0
const TAP_REACH: float = 30.0
const SIDE_WIDTH: float = 246.0
const SIDE_HEIGHT: float = 102.0
const LAYER_ORDER: Array[String] = ["", "ground", "under", "water", "sky"]
const LAYER_ICONS: Dictionary[String, String] = {"": "map_layers", "ground": "island", "under": "cave", "water": "water_path", "sky": "sky"}
const RAYS: int = 28
const SIDES: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
const CORNERS: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]
const PIN_ROOM: float = 26.0
const VIEW_SIZE: Vector2 = Vector2(668.0, 446.0)
const INK: Color = Color("5c5145")
const LAND: Color = Color("c3c7ad")
const SKY: Color = Color("dce6e4")

var _cloud := PackedVector2Array([
	Vector2(-72, 5), Vector2(-57, 2), Vector2(-43, 1), Vector2(-35, -6), Vector2(-27, -8),
	Vector2(-20, -7), Vector2(-12, -15), Vector2(-4, -19), Vector2(7, -20), Vector2(16, -17),
	Vector2(23, -9), Vector2(35, -10), Vector2(46, -6), Vector2(51, 0), Vector2(75, 5),
	Vector2(37, 6), Vector2(9, 9), Vector2(-25, 7),
])

var zoom: float = 0.42
var focus: Vector2 = Vector2.ZERO
var view: Control
var travel_buttons: Dictionary = {}
var safety_button: Button

var layer: String = ""
var selected: String = ""
var mark_buttons: Array[Button] = []
var add_button: Button
var rename_button: Button
var favorite_button: Button
var delete_button: Button
var confirm_button: Button
var keep_button: Button
var back_button: Button
var layer_button: Button
var side_button: Button
var name_field: LineEdit
var name_done: Button
var name_cancel: Button

var _list: VBoxContainer
var _scroll: ScrollContainer
var _tools: Array[Control] = []
var _travel_pane: VBoxContainer
var _marks_pane: VBoxContainer
var _detail_pane: VBoxContainer
var _confirm_pane: VBoxContainer
var _naming: HBoxContainer
var _reasons: Dictionary = {}
var _empty: Label
var _group: TextureRect
var _detail: Label
var _question: Label
var _rows: Array[Dictionary] = []
var _cluster: Array[String] = []
var _press: Vector2 = Vector2.INF
var _finger: int = -1
var _taken: Array[Rect2] = []
var _outlines: Dictionary = {}
var _drawn_at: Vector3 = Vector3.INF
var _drawn_turn: float = 0.0


func _build() -> void:
	heading("地圖")
	for entry: Array in [["放大", ZOOM_STEP], ["縮小", 1.0 / ZOOM_STEP]]:
		var lens := button(header, entry[0], Vector2(96.0, 96.0))
		SoftTheme.symbol(lens, "zoom_in" if entry[1] > 1.0 else "zoom_out")
		lens.pressed.connect(zoom_by.bind(entry[1]))
		_tools.append(lens)
	var center := button(header, "回中", Vector2(96.0, 96.0))
	SoftTheme.symbol(center, "recenter")
	center.draw.connect(func() -> void: SoftTheme.divider(center, center.size.x + 6.0))
	center.pressed.connect(recenter)
	layer_button = button(header, "全部", Vector2(172.0, 96.0))
	layer_button.pressed.connect(_next_layer)
	side_button = button(header, "標記", Vector2(172.0, 96.0))
	side_button.pressed.connect(_swap_side)
	_tools.append_array([center, layer_button, side_button])
	_build_naming()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	view = Control.new()
	view.custom_minimum_size = VIEW_SIZE
	view.clip_contents = true
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/map_wash.gdshader")
	paper.set_shader_parameter("wash", preload("res://assets/textures/paint_wash.png"))
	paper.set_shader_parameter("sheet_size", VIEW_SIZE)
	view.resized.connect(func() -> void: paper.set_shader_parameter("sheet_size", view.size))
	view.material = paper
	view.draw.connect(_paint)
	view.gui_input.connect(_drag)
	row.add_child(view)
	row.draw.connect(func() -> void: SoftTheme.spine(row, view.get_rect().end.x + 13.0))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(266.0, VIEW_SIZE.y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(_scroll)
	_list = _pane(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_travel_pane = _pane(_list)
	_marks_pane = _pane(_list)
	_detail_pane = _pane(_list)
	_confirm_pane = _pane(_list)
	_build_travel()
	_build_marks()
	game.travel_points.marks.changed.connect(_marks_changed)
	game.discovery.discovered.connect(_on_found.unbind(2))
	_show_pane(_travel_pane)
	set_layer("")


func _pane(parent: Node) -> VBoxContainer:
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", 8)
	parent.add_child(pane)
	return pane


func _note(parent: Node, height: float = 0.0) -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(SIDE_WIDTH, height)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	parent.add_child(label)
	return label


func _side(parent: Node, title: String, icon_name: String) -> Button:
	var made: Button = button(parent, title, Vector2(SIDE_WIDTH, SIDE_HEIGHT))
	SoftTheme.captioned(made, icon_name, 44)
	SoftTheme.describe(made, title)
	return made


func _build_naming() -> void:
	_naming = HBoxContainer.new()
	_naming.add_theme_constant_override("separation", 14)
	_naming.hide()
	header.add_child(_naming)
	name_field = LineEdit.new()
	name_field.custom_minimum_size = Vector2(440.0, 72.0)
	name_field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_field.max_length = MapMarks.NAME_LIMIT
	name_field.placeholder_text = "標記名稱"
	name_field.add_theme_font_size_override("font_size", 28)
	name_field.text_submitted.connect(_on_submitted)
	_naming.add_child(name_field)
	name_done = button(_naming, "完成改名", Vector2(96.0, 96.0))
	SoftTheme.symbol(name_done, "done")
	name_done.pressed.connect(finish_rename)
	name_cancel = button(_naming, "取消改名", Vector2(96.0, 96.0))
	SoftTheme.symbol(name_cancel, "undo")
	name_cancel.pressed.connect(_end_naming)


func _build_travel() -> void:
	safety_button = button(_travel_pane, "回到安全平台", Vector2(SIDE_WIDTH, SIDE_HEIGHT))
	SoftTheme.symbol(safety_button, "home")
	safety_button.pressed.connect(_to_safety)
	for place: Dictionary in game.discovery.places:
		var made: Button = _side(_travel_pane, "傳送 " + str(place["title"]), "travel")
		made.text = str(place["title"])
		made.pressed.connect(_travel.bind(str(place["id"])))
		made.hide()
		travel_buttons[place["id"]] = made
		var reason := _note(_travel_pane)
		reason.text = TravelPoints.BLOCKED
		reason.hide()
		_reasons[place["id"]] = reason


func _build_marks() -> void:
	add_button = _side(_marks_pane, "標記這裡", "map_add")
	add_button.pressed.connect(add_here)
	_group = SoftTheme.stamp("map_group", 72)
	_group.hide()
	_marks_pane.add_child(_group)
	_empty = _note(_marks_pane, SIDE_HEIGHT)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	_detail_pane.add_child(top)
	back_button = button(top, "回標記清單", Vector2(SIDE_HEIGHT, SIDE_HEIGHT))
	SoftTheme.symbol(back_button, "prev")
	back_button.pressed.connect(_to_list)
	_detail = _note(top, SIDE_HEIGHT)
	_detail.custom_minimum_size.x = SIDE_WIDTH - SIDE_HEIGHT - 10.0
	favorite_button = _side(_detail_pane, "收藏", "map_favorite")
	favorite_button.pressed.connect(_toggle_favorite)
	rename_button = _side(_detail_pane, "改名", "map_name")
	rename_button.pressed.connect(begin_rename)
	delete_button = _side(_detail_pane, "刪除", "remove")
	delete_button.pressed.connect(_ask_delete)
	_question = _note(_confirm_pane, SIDE_HEIGHT)
	confirm_button = _side(_confirm_pane, "確定刪除", "remove")
	confirm_button.pressed.connect(_delete)
	keep_button = _side(_confirm_pane, "留著", "undo")
	keep_button.pressed.connect(_show_detail)


func refresh() -> void:
	_end_naming()
	selected = ""
	_cluster.clear()
	_refresh_travel()
	_trace()
	_refresh_rows()
	_show_pane(_travel_pane)
	recenter()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_finger = -1
		_press = Vector2.INF


func close() -> void:
	_end_naming()
	_press = Vector2.INF
	_finger = -1
	super.close()


func _refresh_travel() -> void:
	var found: Array[String] = game.travel_points.found_ids()
	var open_ids: Array[String] = game.travel_points.open_ids()
	for id: String in travel_buttons:
		var made: Button = travel_buttons[id]
		made.visible = id in found
		made.disabled = id not in open_ids
		(_reasons[id] as Label).visible = made.visible and made.disabled


func _show_pane(pane: VBoxContainer) -> void:
	for each: VBoxContainer in [_travel_pane, _marks_pane, _detail_pane, _confirm_pane]:
		each.visible = each == pane
	_scroll.scroll_vertical = 0
	var travelling: bool = pane == _travel_pane
	side_button.text = "標記" if travelling else "傳送"
	SoftTheme.captioned(side_button, "map_pin" if travelling else "travel", 44)
	SoftTheme.describe(side_button, "切換到%s清單" % side_button.text)


func _swap_side() -> void:
	if _travel_pane.visible:
		_to_list()
	else:
		selected = ""
		_refresh_travel()
		_show_pane(_travel_pane)
		view.queue_redraw()


func _to_list() -> void:
	_end_naming()
	selected = ""
	_cluster.clear()
	_refresh_rows()
	_show_pane(_marks_pane)
	view.queue_redraw()


func _next_layer() -> void:
	set_layer(LAYER_ORDER[(LAYER_ORDER.find(layer) + 1) % LAYER_ORDER.size()])


func set_layer(id: String) -> void:
	layer = id
	layer_button.text = "全部" if id == "" else MapMarks.LAYERS[id]
	SoftTheme.captioned(layer_button, LAYER_ICONS[id], 44)
	SoftTheme.describe(layer_button, "圖層：" + layer_button.text)
	SoftTheme.mark(layer_button, id != "")
	_cluster.clear()
	if selected != "" and _find(selected).is_empty():
		selected = ""
		if not _travel_pane.visible:
			_show_pane(_marks_pane)
	_refresh_rows()
	view.queue_redraw()


func shown_places() -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	for place: Dictionary in game.discovery.places:
		if place["id"] == DiscoveryLog.HOME or game.discovery.known(place["id"]):
			shown.append(place)
	return shown


func spots() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var marks: MapMarks = game.travel_points.marks
	for favorite: bool in [true, false]:
		for id: String in marks.ids():
			if marks.is_favorite(id) == favorite:
				found.append({"id": id, "title": marks.name_of(id), "at": marks.position_of(id), "layer": marks.layer(id), "favorite": favorite, "own": true})
	for id: String in game.discovery.entries:
		var row: Dictionary = game.discovery.entries[id]
		var at: Vector3 = game.discovery.position_of(id)
		if at.is_finite() and row["category"] != "島嶼":
			found.append({"id": id, "title": str(row["title"]), "at": at, "layer": marks.layer_of(str(row["category"]), at), "favorite": false, "own": false})
	return found.filter(func(spot: Dictionary) -> bool: return layer == "" or spot["layer"] == layer)


func shown_spots() -> Array[Dictionary]:
	return _rows.filter(_shows)


func _shows(spot: Dictionary) -> bool:
	if spot["id"] == selected or zoom >= NEAR_ZOOM:
		return true
	return zoom >= DETAIL_ZOOM and (spot["favorite"] or not spot["own"])


func _find(id: String) -> Dictionary:
	for spot: Dictionary in spots():
		if spot["id"] == id:
			return spot
	return {}


func _marks_changed() -> void:
	if not visible:
		return
	_refresh_rows()
	view.queue_redraw()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at: Vector3 = game.player.global_position
	var turn: float = game.player.visual.global_rotation.y
	if Vector2(at.x, at.z).distance_to(Vector2(_drawn_at.x, _drawn_at.z)) * zoom < 0.5 and absf(angle_difference(turn, _drawn_turn)) < 0.03:
		return
	_drawn_at = at
	_drawn_turn = turn
	view.queue_redraw()


func _on_found() -> void:
	if not visible:
		return
	_trace()
	_refresh_travel()
	_marks_changed()


func _refresh_rows() -> void:
	var marks: MapMarks = game.travel_points.marks
	_rows = spots()
	while mark_buttons.size() < _rows.size():
		var made: Button = _side(_marks_pane, "標記", "map_pin")
		made.add_theme_font_size_override("font_size", 20)
		made.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		made.pressed.connect(_pick_row.bind(mark_buttons.size()))
		mark_buttons.append(made)
	for i: int in mark_buttons.size():
		var made: Button = mark_buttons[i]
		made.visible = i < _rows.size() and (_cluster.is_empty() or _rows[i]["id"] in _cluster)
		if i >= _rows.size():
			continue
		var spot: Dictionary = _rows[i]
		made.text = str(spot["title"])
		SoftTheme.captioned(made, _icon_of(spot), 40)
		SoftTheme.describe(made, "%s，%s" % [spot["title"], _kind_of(spot)])
		SoftTheme.mark(made, spot["id"] == selected)
	add_button.visible = _cluster.is_empty()
	_group.visible = not _cluster.is_empty()
	add_button.disabled = marks.is_full()
	_empty.visible = _rows.is_empty() or marks.is_full() or not _cluster.is_empty()
	if not _cluster.is_empty():
		_empty.text = "這裡重疊了 %d 個地點，選一個來看" % _cluster.size()
	elif marks.is_full():
		_empty.text = "標記已滿 %d 個，刪掉不用的才能再加" % MapMarks.LIMIT
	else:
		_empty.text = "這個圖層還沒有標記"


func _icon_of(spot: Dictionary) -> String:
	if spot["own"]:
		return "map_favorite" if spot["favorite"] else "map_pin"
	return LAYER_ICONS.get(spot["layer"], "island")


func _kind_of(spot: Dictionary) -> String:
	var kind: String = MapMarks.LAYERS.get(spot["layer"], "其他")
	if not spot["own"]:
		return kind + "地標"
	return kind + ("收藏" if spot["favorite"] else "標記")


func _pick_row(index: int) -> void:
	if index < _rows.size():
		select(_rows[index]["id"])


func select(id: String) -> bool:
	var spot: Dictionary = _find(id)
	if spot.is_empty():
		return false
	_end_naming()
	selected = id
	var at: Vector3 = spot["at"]
	focus = Vector2(at.x, at.z)
	_refresh_rows()
	if spot["own"]:
		_show_detail()
	elif not _marks_pane.visible:
		_show_pane(_marks_pane)
	view.queue_redraw()
	return true


func _show_detail() -> void:
	var spot: Dictionary = _find(selected)
	if spot.is_empty():
		_to_list()
		return
	_detail.text = "%s\n%s" % [spot["title"], _kind_of(spot)]
	favorite_button.text = "取消收藏" if spot["favorite"] else "收藏"
	SoftTheme.captioned(favorite_button, "map_unfavorite" if spot["favorite"] else "map_favorite", 44)
	SoftTheme.describe(favorite_button, favorite_button.text)
	SoftTheme.mark(favorite_button, spot["favorite"])
	_show_pane(_detail_pane)


func add_here() -> void:
	var id: String = game.travel_points.marks.add("", game.player.global_position)
	if id == "":
		return
	if _find(id).is_empty():
		set_layer("")
	select(id)


func _toggle_favorite() -> void:
	var marks: MapMarks = game.travel_points.marks
	marks.set_favorite(selected, not marks.is_favorite(selected))
	_show_detail()


func _ask_delete() -> void:
	_end_naming()
	_question.text = "刪除「%s」？刪掉就找不回來了" % game.travel_points.marks.name_of(selected)
	_show_pane(_confirm_pane)


func _delete() -> void:
	game.travel_points.marks.remove(selected)
	_to_list()


func begin_rename() -> void:
	if not game.travel_points.marks.has(selected):
		return
	for tool: Control in _tools:
		tool.hide()
	_naming.show()
	name_field.text = game.travel_points.marks.name_of(selected)
	name_field.grab_focus()
	name_field.edit()
	name_field.select_all()


func finish_rename() -> void:
	if not _naming.visible:
		return
	if name_field.has_ime_text():
		name_field.apply_ime()
	var renamed: bool = game.travel_points.marks.rename(selected, name_field.text)
	_end_naming()
	if renamed:
		_show_detail()


func _on_submitted(_text: String) -> void:
	finish_rename()


func _end_naming() -> void:
	if not _naming.visible:
		return
	name_field.unedit()
	name_field.release_focus()
	_naming.hide()
	for tool: Control in _tools:
		tool.show()


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	view.queue_redraw()


func recenter() -> void:
	focus = Vector2(game.player.global_position.x, game.player.global_position.z)
	view.queue_redraw()


func to_screen(point: Vector3) -> Vector2:
	return view.size * 0.5 + (Vector2(point.x, point.z) - focus) * zoom


func _travel(id: String) -> void:
	if game.travel(id):
		close()
	else:
		_refresh_travel()


func _to_safety() -> void:
	game.return_to_safety()
	close()


func _drag(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _press.is_finite() and motion.position.distance_to(_press) > TAP_SLOP:
			_press = Vector2.INF
		pan(motion.relative)
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_press = click.position
		elif _press.is_finite():
			_press = Vector2.INF
			tap(click.position)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _finger < 0 and not touch.canceled and view.get_global_rect().has_point(touch.position):
			_finger = touch.index
			_press = touch.position
		elif not touch.pressed and touch.index == _finger:
			var quick: bool = _press.is_finite() and not touch.canceled
			_finger = -1
			_press = Vector2.INF
			if quick:
				tap(touch.position - view.global_position)
	var slide := event as InputEventScreenDrag
	if slide != null and slide.index == _finger and _press.is_finite() and slide.position.distance_to(_press) > TAP_SLOP:
		_press = Vector2.INF


func tap(point: Vector2) -> void:
	if _naming.visible or _confirm_pane.visible:
		return
	var hits: Array[String] = []
	var me: Vector2 = to_screen(game.player.global_position)
	for spot: Dictionary in shown_spots():
		var at: Vector2 = to_screen(spot["at"])
		if minf(pin_point(at, me).distance_to(point), at.distance_to(point)) <= TAP_REACH:
			hits.append(spot["id"])
	if hits.size() == 1:
		_cluster.clear()
		select(hits[0])
	elif hits.size() > 1:
		selected = ""
		_cluster = hits
		_refresh_rows()
		_show_pane(_marks_pane)
		view.queue_redraw()


func pan(offset: Vector2) -> void:
	focus -= offset / zoom
	view.queue_redraw()


func _trace() -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for place: Dictionary in shown_places():
		if _outlines.has(place["id"]):
			continue
		var center: Vector3 = place["center"]
		var radius: float = place["radius"]
		var points := PackedVector2Array()
		for i: int in RAYS:
			var way := Vector2.from_angle(i * TAU / RAYS)
			var reach: float = radius * 1.15
			while reach > radius * 0.2:
				var from := Vector3(center.x + way.x * reach, 120.0, center.z + way.y * reach)
				var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 220.0, 1)
				if not space.intersect_ray(query).is_empty():
					break
				reach -= maxf(radius * 0.06, 2.0)
			points.append(way * reach)
		_outlines[place["id"]] = points


func _sky() -> void:
	var bounds := Rect2(Vector2.ZERO, view.size)
	view.draw_rect(bounds, SKY)
	# 用幾筆稀薄的白顏料畫出浮雲，避開左上角的羅盤。
	for cloud: Vector3 in [Vector3(160, 68, 0.78), Vector3(343, 335, 0.93), Vector3(537, 180, 1.08), Vector3(148, 250, 1.14), Vector3(351, 115, 0.63)]:
		var drift := Transform2D(-0.06, Vector2(cloud.x, cloud.y)).scaled_local(Vector2.ONE * cloud.z)
		var contour := drift * _cloud
		view.draw_polygon(contour, PackedColorArray([Color("f5eee5", 0.42)]))
		view.draw_polyline(contour.slice(0, 15), Color("fffaf0", 0.52), 1.25, true)
		view.draw_line(drift * Vector2(-50, 11), drift * Vector2(62, 10), Color("fffaee", 0.42), 1.6, true)
	var compass := Vector2(51, 51)
	view.draw_arc(compass, 23, 0, TAU, 48, Color("a69278"), 1.0, true)
	for i: int in 8:
		var way := Vector2.from_angle(i * TAU / 8.0)
		var radius := 32.0 if i % 2 == 0 else 15.0
		var span := way.orthogonal() * 4.5
		var tip := compass + way * radius
		view.draw_colored_polygon(PackedVector2Array([compass + span, tip, compass]), INK)
		view.draw_colored_polygon(PackedVector2Array([compass - span, tip, compass]), SoftTheme.PAPER)
	view.draw_circle(compass, 3.5, SoftTheme.GOLD)


func _island(shape: PackedVector2Array) -> void:
	var center := Vector2.ZERO
	for point: Vector2 in shape:
		center += point
	center /= shape.size()
	var shore := PackedVector2Array()
	var top := PackedVector2Array()
	for point: Vector2 in shape:
		shore.append(point + Vector2(1.0, 4.0))
		top.append(point.lerp(center, 0.10))
	view.draw_colored_polygon(shore, Color("a69278", 0.46))
	view.draw_colored_polygon(shape, Color("e8dcc4"))
	view.draw_colored_polygon(top, LAND)
	var mountain_scale := center.distance_to(top[0]) * 0.023
	view.draw_set_transform(center, 0, Vector2.ONE * mountain_scale)
	# 保留島的實際輪廓，內側用淡筆描出坡線。
	for i: int in 3:
		var ridge := Vector2(-16 + 11 * i, -9 - 7 * (i % 2))
		var line := PackedVector2Array([ridge + Vector2(-9, 9), ridge, ridge + Vector2(8, 8)])
		view.draw_polyline(line, Color(INK, 0.65), 1.1, true)
		view.draw_line(ridge + Vector2(1, 2), ridge + Vector2(5, 7), Color(SoftTheme.PAPER, 0.88), 1.2, true)
	view.draw_set_transform(Vector2.ZERO)
	shape.append(shape[0])
	view.draw_polyline(shape, Color(INK, 0.85), 1.15, true)


func _caption(at: Vector2, title: String, font_size: int, gap: float, needed: bool, avoid: Rect2 = Rect2()) -> void:
	var font: Font = SoftTheme.bold()
	var span: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var bounds := Rect2(Vector2.ZERO, view.size).grow(-12.0)
	var half: Vector2 = span * 0.5
	var chosen := Rect2()
	for ring: int in 6 if needed else 2:
		var reach: float = gap + ring * 16.0
		for way: Vector2 in SIDES if ring == 0 else SIDES + CORNERS:
			var area := Rect2(at + way * (half + Vector2.ONE * reach) - half, span)
			if bounds.encloses(area) and not avoid.intersects(area) and not _taken.any(func(other: Rect2) -> bool: return other.intersects(area)):
				chosen = area
				break
		if chosen.has_area():
			break
	if not chosen.has_area():
		if not needed:
			return
		chosen = Rect2(at + Vector2(gap, -half.y), span)
		chosen.position = chosen.position.clamp(bounds.position, (bounds.end - span).max(bounds.position))
	_taken.append(chosen.grow(7.0))
	var base: Vector2 = chosen.position + Vector2(0.0, font.get_ascent(font_size))
	view.draw_string_outline(font, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, SoftTheme.PAPER)
	view.draw_string(font, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _pin(at: Vector2, spot: Dictionary) -> void:
	if spot["id"] == selected:
		view.draw_circle(at, 15.0, Color(SoftTheme.PAPER, 0.92))
		view.draw_arc(at, 15.0, 0, TAU, 32, SoftTheme.CLAY, 1.6, true)
	if not spot["own"]:
		view.draw_circle(at, 6.0, SoftTheme.PAPER)
		view.draw_circle(at, 4.5, SoftTheme.PINE)
		return
	var shape := PackedVector2Array()
	var count: int = 10 if spot["favorite"] else 4
	for i: int in count:
		var reach: float = 5.0 if spot["favorite"] and i % 2 == 1 else 10.0
		shape.append(at + Vector2.from_angle(i * TAU / count - PI * 0.5) * reach)
	view.draw_colored_polygon(shape, SoftTheme.GOLD if spot["favorite"] else SoftTheme.CLAY)
	shape.append(shape[0])
	view.draw_polyline(shape, INK, 1.2, true)


func pin_point(at: Vector2, me: Vector2) -> Vector2:
	if at.distance_to(me) >= PIN_ROOM:
		return at
	return me + Vector2(0.0, -PIN_ROOM - 6.0)


func _paint_lands(home: Rect2) -> void:
	if game.shape == null or not game.discovery.known(ShapeIsle.RECORD):
		return
	for id: String in game.shape.land_world.islands:
		var land: LabIsland = game.shape.land_world.island(id)
		var middle: Vector3 = land.to_scene(land.middle)
		var shape := PackedVector2Array()
		for i: int in 28:
			var wave: float = 0.88 + 0.06 * sin(i * TAU / 28.0 * 3.0 + land.solid_units % 7)
			shape.append(to_screen(middle) + Vector2.from_angle(i * TAU / 28.0) * land.reach * wave * zoom)
		_island(shape)
		if id == ShapeIsle.ROOT and Rect2(Vector2.ZERO, view.size).has_point(to_screen(middle)):
			_caption(to_screen(middle), ShapeIsle.TITLE, 20, maxf(14.0, land.reach * zoom + 7.0), true, home)


func _paint() -> void:
	_sky()
	var bounds := Rect2(Vector2.ZERO, view.size)
	var me: Vector2 = to_screen(game.player.global_position)
	_taken = [Rect2(18.0, 18.0, 66.0, 66.0), Rect2(me, Vector2.ZERO).grow(22.0)]
	var places: Array[Dictionary] = shown_places()
	var home := Rect2()
	for place: Dictionary in places:
		var shape := PackedVector2Array()
		var center := to_screen(place["center"])
		for point: Vector2 in _outlines.get(place["id"], PackedVector2Array()):
			shape.append(center + point * zoom)
		if shape.size() > 2:
			_island(shape)
			if place["id"] == DiscoveryLog.HOME:
				home = Rect2(center, Vector2.ZERO)
				for point: Vector2 in shape:
					home = home.expand(point)
				home = home.grow(7.0)
	_paint_lands(home)
	var shown: Array[Dictionary] = shown_spots().filter(func(spot: Dictionary) -> bool: return bounds.has_point(to_screen(spot["at"])))
	shown.reverse()
	for spot: Dictionary in shown:
		_taken.append(Rect2(to_screen(spot["at"]), Vector2.ZERO).grow(17.0))
	for place: Dictionary in places:
		var at: Vector2 = to_screen(place["landing"])
		view.draw_circle(at, 6.0, INK)
		view.draw_circle(at, 3.0, SoftTheme.PAPER)
		if bounds.has_point(at):
			_taken.append(Rect2(at, Vector2.ZERO).grow(13.0))
	for spot: Dictionary in shown:
		var at: Vector2 = to_screen(spot["at"])
		var lifted: Vector2 = pin_point(at, me)
		if lifted != at:
			view.draw_line(at, lifted, INK, 1.6, true)
			_taken.append(Rect2(lifted, Vector2.ZERO).grow(23.0))
		_pin(lifted, spot)
	for spot: Dictionary in shown:
		if spot["id"] == selected:
			_caption(pin_point(to_screen(spot["at"]), me), str(spot["title"]), 18, 26.0, true)
	for place: Dictionary in places:
		if bounds.has_point(to_screen(place["landing"])):
			_caption(to_screen(place["landing"]), str(place["title"]), 20, 24.0, true)
	shown.reverse()
	for spot: Dictionary in shown:
		if spot["id"] != selected:
			_caption(pin_point(to_screen(spot["at"]), me), str(spot["title"]), 16, 20.0, false)
	var here: Vector2 = me
	var turn: float = game.player.visual.global_rotation.y
	var ahead := Vector2(-sin(turn), -cos(turn))
	var side := ahead.orthogonal()
	view.draw_circle(here, 13, Color(SoftTheme.PAPER, 0.93))
	view.draw_arc(here, 13, 0, TAU, 32, INK, 1.2, true)
	view.draw_colored_polygon(PackedVector2Array([here + ahead * 14.0, here - ahead * 8.0 + side * 8.0, here - ahead * 8.0 - side * 8.0]), SoftTheme.PINE)
