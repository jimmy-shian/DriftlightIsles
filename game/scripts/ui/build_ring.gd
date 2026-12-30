class_name BuildRing
extends PanelContainer

signal closed

const SLOTS: int = 4
const CARD: Vector2 = Vector2(96.0, 96.0)
const GAP: int = 7
const RING_HEIGHT: float = 46.0
const SWIPE: float = 48.0
const TURN_SEC: float = 0.24
const SETTLE_SEC: float = 0.3
const FACES: Array[Dictionary] = [
	{"id": "place", "title": "放置", "icon": "build"},
	{"id": "stock", "title": "原料", "icon": "stack"},
	{"id": "cut", "title": "切削", "icon": "lab_cut"},
	{"id": "group", "title": "組合", "icon": "glue"},
]

var front: int = 0
var left_button: Button
var right_button: Button
var close_button: Button
var strip: Control

var _title: Label
var _slots: HBoxContainer
var _items: Array[Array] = [[], [], [], []]
var _pages: Array[int] = [0, 0, 0, 0]
var _angle: float = 0.0
var _swipe: Vector2 = Vector2.ZERO
var _swiped: bool = false
var _placed: Dictionary[Button, int] = {}
var _pressed: Button
var _pressed_slot: int = -1
var _since: float = SETTLE_SEC


func _ready() -> void:
	var paper: PaintedBox = SoftTheme.panel()
	paper.content_margin_left = 12.0
	paper.content_margin_right = 12.0
	paper.content_margin_top = 6.0
	paper.content_margin_bottom = 9.0
	paper.tone.a = 0.86
	add_theme_stylebox_override("panel", paper)
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(make_tile: Callable) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	strip = Control.new()
	strip.custom_minimum_size.y = RING_HEIGHT
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(_draw_ring)
	column.add_child(strip)
	_title = Label.new()
	SoftTheme.heading(_title, 24)
	_title.position = Vector2(8.0, 4.0)
	strip.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP * 2)
	column.add_child(row)
	left_button = make_tile.call(row, "prev", "左面", CARD)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", GAP)
	_slots.custom_minimum_size = Vector2(SLOTS * (CARD.x + GAP) - GAP, CARD.y)
	row.add_child(_slots)
	_slots.draw.connect(_draw_dividers)
	SoftTheme.divide_columns(_slots)
	right_button = make_tile.call(row, "next", "右面", CARD)
	close_button = make_tile.call(row, "overview", "收合", CARD)
	left_button.pressed.connect(turn.bind(-1))
	right_button.pressed.connect(turn.bind(1))
	close_button.pressed.connect(func() -> void: closed.emit())


func holder() -> Control:
	return _slots


func add_item(face: String, button: Button, wanted: Callable = Callable()) -> void:
	_items[_index(face)].append({"button": button, "wanted": wanted})


func show_face(id: String) -> void:
	front = _index(id)
	_angle = front
	refresh()


func turn(step: int) -> void:
	front = posmod(front + step, FACES.size())
	refresh()


func page(step: int) -> void:
	_pages[front] += step
	refresh()


func pages() -> int:
	return maxi(ceili(float(_available(front).size()) / SLOTS), 1)


func refresh() -> void:
	if _title == null:
		return
	_pages[front] = posmod(_pages[front], pages())
	var shown: Array = _available(front).slice(_pages[front] * SLOTS, (_pages[front] + 1) * SLOTS)
	var slots: Dictionary[Button, int] = {}
	for i: int in shown.size():
		slots[shown[i]["button"]] = i
	_placed = slots
	for face: Array in _items:
		for item: Dictionary in face:
			(item["button"] as Button).visible = item in shown
	_title.text = FACES[front]["title"] + ("　%d／%d" % [_pages[front] + 1, pages()] if pages() > 1 else "")
	SoftTheme.describe(left_button, FACES[posmod(front - 1, 4)]["title"])
	SoftTheme.describe(right_button, FACES[posmod(front + 1, 4)]["title"])
	strip.queue_redraw()


func accepts(made: Button) -> bool:
	var slot: int = _placed.get(made, -1)
	if _since < SETTLE_SEC and made != _pressed and slot == _pressed_slot:
		return false
	_pressed = made
	_pressed_slot = slot
	_since = 0.0
	return true


func swipe_start() -> void:
	_swipe = Vector2.ZERO
	_swiped = false


func swipe(offset: Vector2) -> void:
	_swipe += offset
	if _swiped:
		return
	if absf(_swipe.x) >= SWIPE and absf(_swipe.x) > absf(_swipe.y):
		_swiped = true
		turn(-1 if _swipe.x > 0.0 else 1)
	elif absf(_swipe.y) >= SWIPE:
		_swiped = true
		page(1 if _swipe.y < 0.0 else -1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		swipe_start()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		swipe(event.relative)


func _process(delta: float) -> void:
	_since += delta / Engine.time_scale
	if not is_visible_in_tree():
		return
	var away: float = wrapf(front - _angle, -2.0, 2.0)
	if absf(away) > 0.001:
		_angle = wrapf(_angle + clampf(away, -delta / (TURN_SEC * Engine.time_scale), delta / (TURN_SEC * Engine.time_scale)), 0.0, 4.0)
		strip.queue_redraw()


func _available(face: int) -> Array:
	return _items[face].filter(func(item: Dictionary) -> bool: return not (item["wanted"] as Callable).is_valid() or item["wanted"].call())


func _index(id: String) -> int:
	for i: int in FACES.size():
		if FACES[i]["id"] == id:
			return i
	return 0


func _draw_dividers() -> void:
	SoftTheme.divider(_slots, -GAP)
	SoftTheme.divider(_slots, _slots.size.x + GAP)


func _draw_ring() -> void:
	var middle := Vector2(strip.size.x * 0.5, 21.0)
	var reach := Vector2(132.0, 8.0)
	var line := PackedVector2Array()
	for i: int in 25:
		line.append(middle + Vector2(cos(i * PI / 24.0), sin(i * PI / 24.0)) * reach)
	strip.draw_polyline(line, Color(SoftTheme.INK, 0.26), 1.0, true)
	strip.draw_circle(middle, 2.5, SoftTheme.GOLD, true, -1.0, true)
	var order: Array = range(FACES.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _depth(a) < _depth(b))
	for i: int in order:
		var depth: float = _depth(i)
		var side: float = lerpf(18.0, 32.0, depth)
		var at: Vector2 = middle + Vector2(sin((i - _angle) * PI * 0.5), cos((i - _angle) * PI * 0.5)) * reach
		var lit: bool = i == front
		if lit:
			SoftTheme.knob(strip.get_canvas_item(), at, side * 1.5, Color("dbe5d9"))
			PaintedBox.pencil(strip.get_canvas_item(), at + Vector2(-14, 16), 28, SoftTheme.GOLD, false, 1.8)
		strip.draw_texture_rect(SoftTheme.glyph(FACES[i]["icon"], lit), Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1.0, 1.0, 1.0, lerpf(0.5, 1.0, depth)))


func _depth(face: int) -> float:
	return cos((face - _angle) * PI * 0.5) * 0.5 + 0.5
