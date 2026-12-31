class_name ShapePanel
extends MenuPanel

const WIDE: Vector2 = Vector2(290.0, 92.0)
const HOLD: Vector2 = Vector2(140.0, 82.0)
const STEERS: Array[Array] = [
	["forward", "前進", Vector3(1, 0, 0)], ["back", "後退", Vector3(-1, 0, 0)], ["left", "左轉", Vector3(0, -1, 0)],
	["right", "右轉", Vector3(0, 1, 0)], ["up", "上升", Vector3(0, 0, 1)], ["down", "下降", Vector3(0, 0, -1)],
]

var isle: ShapeIsle
var actions: Dictionary[String, Button] = {}
var note: Label

var _plan: Dictionary = {}
var _held: Array[Vector3] = []
var _seen: Array[String] = ["", ""]


func _build() -> void:
	isle = game.shape
	heading(ShapeIsle.TITLE)
	note = Label.new()
	note.add_theme_color_override("font_color", SoftTheme.PINE)
	note.add_theme_font_size_override("font_size", 24)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size = Vector2(BODY_SIZE.x, 66.0)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(note)
	var ports: HBoxContainer = _line()
	for id: String in ShapeIsle.BERTHS:
		_action(ports, "sail_" + id, ShapeIsle.BERTHS[id]["title"], "lab_sail", WIDE, _sail.bind(id))
	var steers: HBoxContainer = _line()
	for row: Array in STEERS:
		var pad: Button = button(steers, row[1], HOLD)
		SoftTheme.dress(pad, "index")
		pad.button_down.connect(_steer.bind(row[2], true))
		pad.button_up.connect(_steer.bind(row[2], false))
		actions[row[0]] = pad
	var tools: HBoxContainer = _line()
	_action(tools, "anchor", "停駐", "lab_anchor", Vector2(170.0, 92.0), _anchor)
	_action(tools, "snapshot", "快照", "lab_snapshot", Vector2(170.0, 92.0), _snap)
	_action(tools, "preview", "預覽", "lab_preview", Vector2(170.0, 92.0), _preview)
	_action(tools, "restore", "還原", "lab_restore", Vector2(170.0, 92.0), _restore)
	_action(tools, "undo", "取消還原", "undo", Vector2(210.0, 92.0), _take_back)
	visibility_changed.connect(_on_visibility_changed)


func _line() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	SoftTheme.divide_columns(row, 0.24)
	return row


func _action(parent: Node, id: String, title: String, icon: String, span: Vector2, action: Callable) -> void:
	var made: Button = button(parent, title, span)
	SoftTheme.captioned(made, icon, 46)
	made.pressed.connect(action)
	actions[id] = made


func refresh() -> void:
	_plan = {}
	_say(_where())
	_sync()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _seen == [isle.berth, isle.bound_for]:
		return
	_say(_where() if _held.is_empty() else "駕駛中")
	_sync()


func _where() -> String:
	if isle.bound_for != "":
		return "航向%s" % ShapeIsle.BERTHS[isle.bound_for]["title"]
	return "停在%s" % ShapeIsle.BERTHS[isle.berth]["title"] if isle.berth != "" else "停駐中"


func _say(text: String) -> void:
	note.text = text


func _sync() -> void:
	_seen = [isle.berth, isle.bound_for]
	for id: String in ShapeIsle.BERTHS:
		actions["sail_" + id].disabled = isle.berth == id
		SoftTheme.mark(actions["sail_" + id], isle.bound_for == id)
	actions["restore"].disabled = _plan.is_empty()
	actions["undo"].disabled = not isle.can_take_back()


func _sail(id: String) -> void:
	_held.clear()
	var why: String = isle.sail(id)
	refresh()
	if why != "":
		_say(why)


func _steer(pad: Vector3, down: bool) -> void:
	if not down and not _held.has(pad):
		return
	_held.erase(pad)
	if down:
		_held.append(pad)
	_drive()


func _drive() -> void:
	var way: Vector3 = Vector3.ZERO if _held.is_empty() else _held.back()
	var why: String = isle.steer(way.x, way.y, way.z)
	if why != "":
		_held.clear()
		_say(why)
		return
	_say("駕駛中" if way != Vector3.ZERO else "停駐中")
	_sync()


func _release() -> void:
	if not _held.is_empty():
		_held.clear()
		_drive()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_release()


func _anchor() -> void:
	_held.clear()
	isle.anchor()
	refresh()


func _snap() -> void:
	var done: bool = isle.snap()
	refresh()
	_say("已建立快照" if done else "無法建立快照")
	game.request_save()


func _preview() -> void:
	var plan: Dictionary = isle.preview()
	_plan = plan if plan["refuse"] == "" else {}
	if _plan.is_empty():
		_say(plan["refuse"])
	else:
		var gain: float = 0.0
		var loss: float = 0.0
		for id: String in plan["islands"]:
			gain += plan["islands"][id]["gain"]
			loss += plan["islands"][id]["loss"]
		_say("補回 %.0f m³，移除 %.0f m³，併回 %d 座島" % [gain, loss, (plan["absorb"] as Array).size()])
	_sync()


func _restore() -> void:
	var why: String = isle.restore(_plan)
	refresh()
	_say("已還原" if why == "" else why)
	game.request_save()


func _take_back() -> void:
	var why: String = isle.take_back()
	refresh()
	_say("已取消還原" if why == "" else why)
	game.request_save()
