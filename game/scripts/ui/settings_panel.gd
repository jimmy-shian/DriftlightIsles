class_name SettingsPanel
extends PanelContainer

signal export_requested
signal import_requested
signal import_confirmed
signal import_cancelled
signal import_beside
signal worlds_requested
signal world_picked(path: String)
signal cleanup_requested
signal cleanup_confirmed(kind: String, agreed: Array)

const PAGES: Array[Dictionary] = [
	{"title": "操作", "rows": [["button_scale", "按鈕大小"], ["mirrored", "左右互換"], ["invert_pitch", "飛行俯仰反轉"], ["show_hud", "顯示操作圖示"], ["show_fps", "顯示幀率"]]},
	{"title": "鏡頭", "rows": [["sensitivity", "鏡頭靈敏度"], ["camera_distance", "鏡頭距離"], ["camera_follow", "自動跟隨強度"], ["comfort_camera", "舒適鏡頭"]]},
	{"title": "聲音", "rows": [["track", "選擇樂曲"], ["music", "背景音樂"], ["ambience", "環境聲"], ["sound", "音效與樂器"]]},
	{"title": "畫面", "rows": [["time", "時間"], ["weather", "天氣"], ["shadows", "陰影"], ["quality", "畫質"], ["frame_rate", "最高幀率"]]},
	{"title": "說明", "rows": []},
]
const WORDS: Dictionary = {"auto": "自動", "dawn": "清晨", "day": "白天", "dusk": "黃昏", "night": "夜晚", "clear": "晴", "cloudy": "多雲", "rain": "細雨", "petals": "飄花", "low": "省電", "mid": "標準", "high": "精緻", "30": "30 幀", "60": "60 幀", "120": "120 幀"}
const SYMBOLS: Array[String] = ["controls", "camera", "sound", "display", "help"]
const ROW_ICONS := {
	"button_scale": "zoom_in", "mirrored": "move", "invert_pitch": "wing_open", "show_hud": "controls", "show_fps": "fps",
	"sensitivity": "recenter", "camera_distance": "camera", "camera_follow": "compass", "comfort_camera": "life_fern",
	"track": "music_track", "music": "note_blossom", "ambience": "stream", "sound": "sound",
	"time": "time", "weather": "weather", "shadows": "lab_day", "quality": "quality", "frame_rate": "fps",
}
const STORAGE_TITLE: String = "存檔"
const STORAGE_NOTE: String = "換手機或解除安裝前，請先匯出存檔。\n可以存到這台裝置，或雲端硬碟的資料夾。\n雲端是否同步完成，請到該服務確認。"
const ASK_NOTE: String = "%s　版本 %s　保存於 %s\n可取代目前的世界，或另存新世界。"
const ACTION_SIZE: Vector2 = Vector2(300.0, 96.0)
const ASK_SIZE: Vector2 = Vector2(246.0, 96.0)
const SWITCH_WORLD_SIZE: Vector2 = Vector2(150.0, 96.0)
const WORLDS_PER_PAGE: int = 3
const CLEAN_TITLES: Dictionary[String, String] = {SaveCleanup.DRAFT: "暫存檔", SaveCleanup.BACKUP: "舊備份"}
const CLEAN_ASK: Dictionary[String, String] = {SaveCleanup.DRAFT: "清除 %d 個暫存檔，共 %s。\n世界不受影響。", SaveCleanup.BACKUP: "清除 %d 個舊備份，共 %s。\n清除後無法回到匯入前、更新前或損壞前的世界。"}
const HELP: String = "走動：{move}側任何地方按住拖曳　看四周：{act}側拖曳，雙指縮放\n跳躍：點{act}下大鈕　起飛：長按，或按住往上滑\n收合斗篷：長按大鈕上升，按住往下滑下降，放開懸停\n展開斗篷：長按大鈕前飛，上推爬升、下拉俯衝\n直式開關：往上滑展開斗篷，往下滑收合，也可以點\n\n水面：點大鈕下潛，點上方按鈕或長按大鈕躍出起飛\n水下：長按大鈕上浮，往下滑下潛\n\n水邊釣魚、故事石聆聽，拿出樂器後點樂器圖案演奏\n建造：點地面選位置，再點勾號放置\n挖地、採礦用工具鈕，靠近窪地可填回。選單看地圖與圖鑑"
const KEYS_HELP: String = "走動：W A S D 或在{move}側拖曳　慢走：按住 Alt\n看四周：按住右鍵拖曳，滾輪縮放\n跳躍：空白鍵　起飛：長按空白鍵\n收合斗篷：空白鍵上升、Ctrl 下降，F 展翼\n展開斗篷：長按空白鍵前飛，W S 爬升俯衝，放開懸停\n\n水面：空白鍵下潛，長按躍出起飛\n水下：長按空白鍵上浮，Ctrl 下潛\n\n釣魚、聆聽、演奏 E　挖地／採礦 G　填回 H　建造 B\n選單 Esc　背包 I　地圖 M　圖鑑 J　故事石 K　設定 O"
const ROW_GAP: int = 6
const PAGE_SIZE: Vector2 = Vector2(788.0, 504.0)
const SLIDER_SIZE: Vector2 = Vector2(392.0, 96.0)
const SWITCH_SIZE: Vector2 = Vector2(144.0, 96.0)
const ARROW_SIZE: Vector2 = Vector2(96.0, 96.0)

var settings: GameSettings
var make_button: Callable
var make_close: Callable
var make_arrow: Callable
var make_slider: Callable
var close_button: Button
var export_button: Button
var import_button: Button
var confirm_button: Button
var cancel_button: Button
var beside_button: Button
var worlds_button: Button
var clean_button: Button
var clear_button: Button
var keep_button: Button
var world_buttons: Array[Button] = []
var clean_buttons: Dictionary[String, Button] = {}

var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _heading: Label
var _help: Label
var _help_water: Label
var _help_actions: Label
var _storage: Label
var _notice: Label
var _notice_icon: TextureRect
var _views: Dictionary[String, Control] = {}
var _world_labels: Array[Label] = []
var _clean_labels: Dictionary[String, Label] = {}
var _worlds: Array[Dictionary] = []
var _world_page: int = 0
var _world_pager: Array[Button] = []
var _trash: Dictionary = {}
var _trash_kind: String = ""
var _values: Dictionary[String, Label] = {}
var _sliders: Dictionary[String, SoftSlider] = {}
var _switches: Dictionary[String, Button] = {}


func _ready() -> void:
	var frame: PaintedBox = SoftTheme.panel(true)
	frame.content_margin_left = 30.0
	frame.content_margin_right = 36.0
	frame.content_margin_top = 16.0
	frame.content_margin_bottom = 20.0
	add_theme_stylebox_override("panel", frame)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var spread := _row(self)
	spread.add_theme_constant_override("separation", 26)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	spread.add_child(tabs)
	for i: int in PAGES.size() + 1:
		var tab: Button = make_button.call(tabs, _title(i), Vector2(112, 96))
		SoftTheme.dress(tab, "bare_side")
		SoftTheme.symbol(tab, SYMBOLS[i] if i < SYMBOLS.size() else "save")
		tab.pressed.connect(show_page.bind(i))
		_tabs.append(tab)
	var spine := Control.new()
	spine.draw.connect(func() -> void: SoftTheme.spine(spine, 0.5))
	spine.custom_minimum_size.x = 1
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(spine)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	spread.add_child(column)
	var heading := _row(column)
	heading.draw.connect(func() -> void:
		SoftTheme.rule(heading, heading.size.y + 10.0, 0.32)
		PaintedBox.pencil(heading.get_canvas_item(), Vector2(0, heading.size.y + 10), 76, SoftTheme.CLAY, false, 2.5))
	_heading = Label.new()
	SoftTheme.heading(_heading)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_heading)
	close_button = make_close.call(heading)
	for page: Dictionary in PAGES:
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", ROW_GAP)
		body.custom_minimum_size = PAGE_SIZE
		column.add_child(body)
		body.draw.connect(_rule.bind(body))
		_pages.append(body)
		for row: Array in page["rows"]:
			_setting_row(body, str(row[0]), str(row[1]))
		if (page["rows"] as Array).is_empty():
			var sections := VBoxContainer.new()
			sections.add_theme_constant_override(&"separation", 24)
			body.add_child(sections)
			_help = Label.new()
			_help_water = Label.new()
			_help_actions = Label.new()
			for label: Label in [_help, _help_water, _help_actions]:
				label.add_theme_font_size_override(&"font_size", 24)
				label.add_theme_constant_override(&"line_spacing", 10)
				sections.add_child(label)
	_storage_page(column)
	visibility_changed.connect(_on_visibility)
	show_page(0)


func _title(index: int) -> String:
	return str(PAGES[index]["title"]) if index < PAGES.size() else STORAGE_TITLE


func _storage_page(parent: Node) -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.custom_minimum_size = PAGE_SIZE
	parent.add_child(body)
	_pages.append(body)
	_storage = _note(body)
	var actions := _row(body)
	actions.add_theme_constant_override("separation", 28)
	export_button = _action(actions, "匯出存檔", "save_export", export_requested)
	import_button = _action(actions, "匯入存檔", "save_import", import_requested)
	var more := _row(body)
	more.add_theme_constant_override("separation", 28)
	worlds_button = _action(more, "世界", "island", worlds_requested)
	clean_button = _action(more, "清理備份", "save_space", cleanup_requested)
	var asking := _row(body)
	asking.add_theme_constant_override("separation", 20)
	confirm_button = _action(asking, "備份並取代", "save_snapshot", import_confirmed, ASK_SIZE)
	beside_button = _action(asking, "另存新世界", "island", import_beside, ASK_SIZE)
	cancel_button = _action(asking, "先不要", "close", Signal(), ASK_SIZE)
	_views = {"home": actions, "more": more, "ask": asking, "worlds": _world_view(body), "clean": _clean_view(body), "clear": _clear_view(body)}
	var status := _row(body)
	_notice_icon = SoftTheme.stamp("save_error", 40)
	status.add_child(_notice_icon)
	_notice = _note(status)
	_notice.custom_minimum_size.x = PAGE_SIZE.x - 56.0
	_ask(false)


func _note(parent: Node) -> Label:
	var label := Label.new()
	label.custom_minimum_size.x = PAGE_SIZE.x
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_constant_override("line_spacing", 10)
	parent.add_child(label)
	return label


func _world_view(parent: Node) -> Control:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", ROW_GAP)
	parent.add_child(list)
	for i: int in WORLDS_PER_PAGE:
		var row := _row(list)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 24)
		row.add_child(label)
		_world_labels.append(label)
		var pick: Button = make_button.call(row, "切換", SWITCH_WORLD_SIZE)
		SoftTheme.dress(pick, "ribbon")
		pick.pressed.connect(_pick_world.bind(i))
		world_buttons.append(pick)
	var pager := _row(list)
	var less: Button = make_arrow.call(pager, "prev", ARROW_SIZE)
	less.pressed.connect(_turn_worlds.bind(-1))
	_back_button(pager)
	var next: Button = make_arrow.call(pager, "next", ARROW_SIZE)
	next.pressed.connect(_turn_worlds.bind(1))
	_world_pager = [less, next]
	return list


func _clean_view(parent: Node) -> Control:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", ROW_GAP)
	parent.add_child(list)
	for kind: String in CLEAN_TITLES:
		var row := _row(list)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 26)
		row.add_child(label)
		_clean_labels[kind] = label
		var clean: Button = make_button.call(row, "清除", SWITCH_WORLD_SIZE)
		clean.pressed.connect(ask_clear.bind(kind))
		clean_buttons[kind] = clean
	_back_button(_row(list))
	return list


func _clear_view(parent: Node) -> Control:
	var row := _row(parent)
	row.add_theme_constant_override("separation", 28)
	clear_button = make_button.call(row, "清除", ACTION_SIZE)
	SoftTheme.captioned(clear_button, "remove", 48)
	clear_button.pressed.connect(_clear)
	keep_button = make_button.call(row, "先不要", ACTION_SIZE)
	SoftTheme.captioned(keep_button, "close", 48)
	keep_button.pressed.connect(func() -> void: cleanup_requested.emit())
	return row


func _back_button(parent: Node) -> void:
	var back: Button = make_button.call(parent, "返回", ASK_SIZE)
	SoftTheme.dress(back, "ribbon")
	back.pressed.connect(func() -> void:
		show_notice("")
		_ask(false))


func _view(names: Array, words: String) -> void:
	for key: String in _views:
		_views[key].visible = key in names
	_storage.text = words
	_storage.visible = not words.is_empty()


func show_worlds(rows: Array[Dictionary], focus_path: String = "") -> void:
	_worlds = rows
	var focus: int = rows.find_custom(func(row: Dictionary) -> bool: return row["path"] == focus_path)
	@warning_ignore("integer_division")
	_world_page = maxi(focus, 0) / WORLDS_PER_PAGE
	_turn_worlds(0)
	_view(["worlds"], "")


func _turn_worlds(step: int) -> void:
	var count: int = maxi(ceili(float(_worlds.size()) / WORLDS_PER_PAGE), 1)
	_world_page = posmod(_world_page + step, count)
	for button: Button in _world_pager:
		button.visible = count > 1
	for i: int in WORLDS_PER_PAGE:
		var at: int = _world_page * WORLDS_PER_PAGE + i
		var row: Control = _world_labels[i].get_parent()
		row.visible = at < _worlds.size()
		if not row.visible:
			continue
		var entry: Dictionary = _worlds[at]
		var detail: String = _when(entry) if entry["readable"] else "尚無存檔"
		var title := str(entry["name"]).strip_edges()
		var identity := str(entry["world_id"])
		if title.is_empty() or (not identity.is_empty() and (title == identity or title == _short(identity))):
			title = "世界 %d" % (at + 1)
		if entry.get("archived", false):
			detail = "匯入前的備份　" + detail
		_world_labels[i].text = "%s\n%s" % [title, detail]
		SoftTheme.mark(world_buttons[i], entry["active"])
		world_buttons[i].text = "使用中" if entry["active"] else "還原" if entry.get("archived", false) else "切換"
		world_buttons[i].disabled = entry["active"] or not entry["readable"]
		world_buttons[i].add_theme_color_override("font_disabled_color", SoftTheme.PINE if entry["active"] else Color(SoftTheme.INK, 0.45))


func _pick_world(index: int) -> void:
	var at: int = _world_page * WORLDS_PER_PAGE + index
	if at < _worlds.size():
		world_picked.emit(_worlds[at]["path"])


func show_cleanup(found: Dictionary) -> void:
	_trash = found
	_trash_kind = ""
	for kind: String in CLEAN_TITLES:
		var rows: Array = found.get(kind, [])
		_clean_labels[kind].text = "%s　%d 個　%s" % [CLEAN_TITLES[kind], rows.size(), String.humanize_size(SaveCleanup.total(rows))]
		clean_buttons[kind].disabled = rows.is_empty()
	show_notice("")
	_view(["clean"], "")


func ask_clear(kind: String) -> void:
	var rows: Array = _trash.get(kind, [])
	if rows.is_empty():
		return
	_trash_kind = kind
	show_notice("")
	_view(["clear"], CLEAN_ASK[kind] % [rows.size(), String.humanize_size(SaveCleanup.total(rows))])


func _clear() -> void:
	if _trash_kind.is_empty():
		return
	var kind: String = _trash_kind
	_trash_kind = ""
	cleanup_confirmed.emit(kind, _trash.get(kind, []))


func _short(id: String) -> String:
	var clean: String = id.strip_escapes().left(12)
	return clean if not clean.is_empty() else "舊存檔"


func _action(parent: Node, text: String, icon: String, request: Signal, span: Vector2 = ACTION_SIZE) -> Button:
	var button: Button = make_button.call(parent, text, span)
	SoftTheme.captioned(button, icon, 48)
	button.pressed.connect(_act.bind(request))
	return button


func _act(request: Signal) -> void:
	_ask(false, request == import_confirmed or request == import_beside)
	show_notice("")
	if not request.is_null():
		request.emit()


func _ask(asking: bool, confirmed: bool = false) -> void:
	if not asking and not confirmed and confirm_button.visible:
		import_cancelled.emit()
	_trash_kind = ""
	confirm_button.visible = asking
	export_button.visible = not asking
	import_button.visible = not asking
	_view(["ask"] if asking else ["home", "more"], _storage.text if asking else STORAGE_NOTE)


func ask_import(info: Dictionary) -> void:
	show_page(PAGES.size())
	_storage.text = ASK_NOTE % [("%s %s" % [info.get("name", ""), _short(str(info.get("world_id", "")))]).strip_edges(), info.get("world_schema_version", "未知"), _when(info)]
	if int(info.get("missing", 0)) > 0:
		_storage.text += "\n缺少 %d 個故事包，相關進度會保留。" % int(info["missing"])
	var twin: Dictionary = info.get("twin", {})
	if not twin.is_empty():
		_storage.text += "\n與「%s」是同一個世界，那份保存於 %s。" % [twin["name"], _when(twin)]
	_ask(true)


func show_notice(text: String, icon: String = "save_error") -> void:
	_notice.text = text
	_notice_icon.visible = not text.is_empty()
	if _notice_icon.visible:
		_notice_icon.texture = SoftTheme.glyph(icon)


func _when(info: Dictionary) -> String:
	var at: Variant = info.get("saved_at")
	if not (at is float or at is int) or float(at) <= 0.0:
		at = Time.get_unix_time_from_datetime_string(str(info.get("exported_at", "")).trim_suffix("Z"))
	if float(at) <= 0.0:
		return "不明的時間"
	var bias: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_datetime_string_from_unix_time(int(at) + bias, true).left(16)


func _on_visibility() -> void:
	if not is_visible_in_tree():
		_ask(false)
		show_notice("")


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


func _setting_row(parent: Node, key: String, title: String) -> void:
	var row: HBoxContainer = _row(parent)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(SoftTheme.stamp(ROW_ICONS[key], 46))
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size = Vector2(220, 0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 26)
	row.add_child(name_label)
	if GameSettings.RANGES.has(key):
		var amount := Label.new()
		amount.custom_minimum_size = Vector2(90, 0)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.add_theme_font_size_override("font_size", 26)
		row.add_child(amount)
		_values[key] = amount
		var slider: SoftSlider = make_slider.call(row, SLIDER_SIZE)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		SoftTheme.describe(slider, title)
		slider.moved.connect(_slide.bind(key))
		_sliders[key] = slider
		_show_value(key)
		return
	if not GameSettings.CHOICES.has(key):
		var toggle: Button = make_arrow.call(row, "", SWITCH_SIZE)
		toggle.set_meta(&"switch_label", title)
		SoftTheme.dress(toggle, "switch")
		toggle.pressed.connect(_change.bind(key, 1))
		_switches[key] = toggle
		_show_value(key)
		return
	var less: Button = make_arrow.call(row, "prev", ARROW_SIZE)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(150, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 26)
	row.add_child(value_label)
	var more: Button = make_arrow.call(row, "next", ARROW_SIZE)
	less.pressed.connect(_change.bind(key, -1))
	more.pressed.connect(_change.bind(key, 1))
	_values[key] = value_label
	_show_value(key)


func _rule(body: Control) -> void:
	for i: int in body.get_child_count() - 1:
		var row: Control = body.get_child(i)
		var y: float = row.position.y + row.size.y + ROW_GAP * 0.5
		SoftTheme.rule(body, y, 0.23)


func _slide(ratio: float, key: String) -> void:
	var span: Vector3 = GameSettings.RANGES[key]
	settings.put(key, lerpf(span.x, span.y, ratio))
	_show_value(key)


func _change(key: String, direction: int) -> void:
	settings.step(key, direction)
	_show_value(key)


func _show_value(key: String) -> void:
	var value: Variant = settings.value(key)
	var text: String = ""
	if value is bool:
		SoftTheme.toggle(_switches[key], value)
		return
	elif value is String:
		text = AudioDirector.title(value) if AudioDirector.CATALOG.has(value) else str(WORDS.get(value, value))
	else:
		var span: Vector3 = GameSettings.RANGES[key]
		_sliders[key].show_ratio(inverse_lerp(span.x, span.y, float(value)))
		text = "%d%%" % roundi(float(value) * 100.0)
	_values[key].text = text


func show_page(index: int) -> void:
	_heading.text = _title(index)
	_ask(false)
	show_notice("")
	var mirrored: bool = bool(settings.value("mirrored"))
	var guide: String = HELP if DisplayServer.is_touchscreen_available() else KEYS_HELP
	if bool(settings.value("invert_pitch")):
		guide = guide.replace("上推爬升、下拉俯衝", "上推俯衝、下拉爬升").replace("W S 爬升俯衝", "W S 俯衝爬升")
	var sections := guide.format({"move": "右" if mirrored else "左", "act": "左" if mirrored else "右"}).split("\n\n")
	_help.text = sections[0]
	_help_water.text = sections[1]
	_help_actions.text = sections[2]
	for i: int in _pages.size():
		_pages[i].visible = i == index
		SoftTheme.mark(_tabs[i], i == index)
	reset_size()
