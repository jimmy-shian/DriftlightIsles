extends Control

signal picked(id: String)

const NAMES := {"home": "主島", "isle": "東島", "tow": "南島", "far": "遠島"}
const INK := Color("253f4b")
const PAPER := Color("fff6e2f2")
const SEA := Color("327073")
const GOLD := Color("ae6024")
const FONT := preload("res://assets/fonts/NotoSerifTC-Medium.ttf")
const PICK_RADIUS: float = 23.0

var world: LabWorld
var selected: String = "far"
var points: Dictionary[String, Vector2] = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	position = Vector2(get_viewport_rect().size.x - 380.0, 18.0)
	size = Vector2(360, 364)
	hide()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func cycle() -> void:
	var together: Dictionary = world.helm.convoy()
	var choices: Array[String] = []
	for id: String in world.islands:
		if not together.has(id):
			choices.append(id)
	selected = "" if choices.is_empty() else choices[(choices.find(selected) + 1) % choices.size()]
	show()
	queue_redraw()


func title(id: String) -> String:
	return str(NAMES.get(id, id)) if not id.is_empty() else "無可用目的地"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), INK, false, 2)
	draw_string(FONT, Vector2(18, 31), "選擇目的島", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	draw_string(FONT, Vector2(18, 342), "點選出航　Tab 切換　G 出航　Esc 收起", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	points.clear()
	var together: Dictionary = world.helm.convoy()
	if not world.islands.has(world.helm.home):
		return
	var origin: Vector3 = world.links.pivot(world.links.group_of(world.helm.home))
	var bounds := Rect2(Vector2(-1, -1), Vector2(2, 2))
	for id: String in world.islands:
		var land: LabIsland = world.island(id)
		var offset: Vector3 = land.to_scene(land.middle) - origin
		points[id] = Vector2(offset.x, offset.z)
		bounds = bounds.expand(points[id])
	var factor: float = minf(232.0 / bounds.size.x, 225.0 / bounds.size.y)
	for id: String in points:
		points[id] = Vector2(180, 181) + (points[id] - bounds.get_center()) * factor
	for link: Dictionary in world.links.links.values():
		draw_line(points[link["a"]], points[link["b"]], INK, 2.0, true)
	for id: String in points:
		var at: Vector2 = points[id]
		var tint: Color = INK if together.has(id) else GOLD if id == selected else SEA
		draw_circle(at, 9.0, tint, true, -1, true)
		if id == selected and not together.has(id):
			draw_arc(at, 14.0, 0.0, TAU, 40, GOLD, 2.0, true)
		draw_string(FONT, at + Vector2(-55, -18), title(id), HORIZONTAL_ALIGNMENT_CENTER, 110, 16, tint)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		choose_at(event.position)
		accept_event()


func choose_at(point: Vector2) -> void:
	var together: Dictionary = world.helm.convoy()
	var best: float = PICK_RADIUS
	var pick: String = ""
	for id: String in points:
		if together.has(id) or not world.islands.has(id):
			continue
		var distance: float = point.distance_to(points[id])
		if distance < best:
			pick = id
			best = distance
	if not pick.is_empty():
		selected = pick
		picked.emit(selected)
