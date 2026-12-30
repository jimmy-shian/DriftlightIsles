class_name MenuPanel
extends PanelContainer

signal closed

const WORLD_SCALE: float = 0.7
const BODY_SIZE: Vector2 = Vector2(960.0, 446.0)
const BUTTON_SIZE: Vector2 = Vector2(150.0, 72.0)

var make_button: Callable
var make_close: Callable
var close_button: Button
var game: Gameplay
var column: VBoxContainer
var header: HBoxContainer

static var _slowing: Dictionary = {}


func setup(gameplay: Gameplay) -> void:
	game = gameplay


func _ready() -> void:
	add_theme_stylebox_override("panel", SoftTheme.panel(true))
	theme = SoftTheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	add_child(column)
	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	if not self is MainMenu:
		header.draw.connect(func() -> void:
			SoftTheme.rule(header, header.size.y + 8.0, 0.33)
			var first := header.get_child(0) as Label
			if first != null and first.visible and not first.text.is_empty():
				PaintedBox.pencil(header.get_canvas_item(), Vector2(0, header.size.y + 8.0), 62.0, SoftTheme.CLAY, false, 2.7))
	column.add_child(header)
	_build()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	if make_close.is_valid():
		close_button = make_close.call(header)
	else:
		close_button = button(header, "關閉", BUTTON_SIZE)
	close_button.pressed.connect(close)
	hide()


func heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	SoftTheme.heading(label, 30)
	header.add_child(label)
	return label


# 圖片只參與繪製，捲動、點擊仍由原來的面板處理。
func illustration(art: Texture2D, span: Vector2) -> TextureRect:
	var sheet := TextureRect.new()
	sheet.texture = art
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sheet.custom_minimum_size = span
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := ShaderMaterial.new()
	edge.shader = preload("res://shaders/story_edge.gdshader")
	edge.set_shader_parameter("wash", preload("res://assets/textures/paint_wash.png"))
	sheet.material = edge
	return sheet


func scroll_area() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = BODY_SIZE
	column.add_child(scroll)
	return scroll


func _build() -> void:
	pass


func refresh() -> void:
	pass


func open() -> void:
	refresh()
	show()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func button(parent: Node, text: String, min_size: Vector2 = BUTTON_SIZE) -> Button:
	if make_button.is_valid():
		return make_button.call(parent, text, min_size)
	var made: Button = SoftTheme.button(text, min_size)
	parent.add_child(made)
	return made


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_slow(is_visible_in_tree())
	elif what == NOTIFICATION_EXIT_TREE:
		_slow(false)


func _slow(on: bool) -> void:
	if on:
		_slowing[get_instance_id()] = true
	else:
		_slowing.erase(get_instance_id())
	Engine.time_scale = WORLD_SCALE if not _slowing.is_empty() else 1.0
