class_name HintBubble
extends CanvasLayer

const _FADE_IN_SEC: float = 0.25
const _FADE_OUT_SEC: float = 0.30
const _READ_SEC: float = 2.0
const _LINE_CHARS: int = 24
const _WRAP_WIDTH: float = 620.0
const _STOPS: String = "。；，、！？"

var _seen: Dictionary[String, bool] = {}
var _current_id: String = ""
var _unread: float = 0.0
var _container: MarginContainer = null
var _center: CenterContainer = null
var _panel: PanelContainer = null
var _label: Label = null
var _tween: Tween = null


func _ready() -> void:
	layer = 20
	_ensure_ui()
	var controls: TouchControls = _controls()
	if controls != null:
		controls.layout_changed.connect(_fit_safe_area)


func _process(delta: float) -> void:
	if _current_id.is_empty():
		return
	_unread = maxf(_unread - delta, 0.0)
	var controls: TouchControls = _controls()
	if controls != null and not controls.hud_visible:
		_kill_tween()
		_forget_unread()
		_current_id = ""
		_panel.hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_kill_tween()


func show_hint(id: String, text: String, seconds: float = 4.0) -> void:
	if id.is_empty() or text.is_empty():
		return
	if _seen.has(id):
		return
	var controls: TouchControls = _controls()
	if controls != null and not controls.hud_visible:
		return
	_forget_unread()
	_seen[id] = true
	_ensure_ui()
	_fit_safe_area()
	_kill_tween()
	_current_id = id
	_unread = minf(_READ_SEC, seconds)
	_label.text = balanced(text)
	var long_line: bool = Array(_label.text.split("\n")).any(func(line: String) -> bool: return line.length() > _LINE_CHARS)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long_line else TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size = Vector2(_WRAP_WIDTH if long_line else 0.0, 0.0)
	_panel.visible = true
	if is_inside_tree():
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		var hold: float = maxf(seconds, 0.0)
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_SINE)
		_tween.set_ease(Tween.EASE_OUT)
		_tween.tween_property(_panel, "modulate:a", 1.0, _FADE_IN_SEC)
		if hold > 0.0:
			_tween.tween_interval(hold)
		_tween.set_ease(Tween.EASE_IN)
		_tween.tween_property(_panel, "modulate:a", 0.0, _FADE_OUT_SEC)
		_tween.tween_callback(_finish_hide.bind(id))
	else:
		_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _forget_unread() -> void:
	if not _current_id.is_empty() and _unread > 0.0:
		_seen.erase(_current_id)


static func balanced(text: String) -> String:
	var lines: PackedStringArray = []
	var line: String = ""
	var part: String = ""
	for i: int in text.length():
		part += text[i]
		if not _STOPS.contains(text[i]) and i < text.length() - 1:
			continue
		if not line.is_empty() and line.length() + part.length() > _LINE_CHARS:
			lines.append(line.strip_edges())
			line = ""
		line += part
		part = ""
	lines.append(line.strip_edges())
	return "\n".join(lines)


func panel() -> PanelContainer:
	_ensure_ui()
	return _panel


func _controls() -> TouchControls:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(TouchControls.GROUP) as TouchControls


func _fit_safe_area() -> void:
	var controls: TouchControls = _controls()
	if controls != null:
		var safe: Rect2 = controls.get_safe_rect()
		# 系統鈕已直排。左右等量留白，慣用手切換時提示仍對齊安全區中心。
		var inset: float = TouchControls.SYSTEM_TILE.x * controls.system_scale() + TouchControls.EDGE * 2.0
		var wide: float = _container.get_viewport_rect().size.x
		_container.offset_top = safe.position.y + TouchControls.EDGE
		_container.offset_bottom = _container.offset_top
		_container.offset_left = safe.position.x + inset
		_container.offset_right = safe.end.x - wide - inset


func dismiss(id: String) -> void:
	if id.is_empty() or _current_id != id:
		return
	_kill_tween()
	_current_id = ""
	if _panel == null:
		return
	if is_inside_tree() and _panel.visible and _panel.modulate.a > 0.01:
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_SINE)
		_tween.set_ease(Tween.EASE_IN)
		_tween.tween_property(_panel, "modulate:a", 0.0, _FADE_OUT_SEC)
		_tween.tween_callback(_hide_if_idle)
	else:
		_panel.visible = false
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)


func export_seen() -> Array:
	var result: Array = []
	for key: String in _seen:
		if key != _current_id or _unread <= 0.0:
			result.append(key)
	return result


func import_seen(ids: Array) -> void:
	_seen.clear()
	for item: Variant in ids:
		if item is String:
			var id_str: String = item as String
			if not id_str.is_empty():
				_seen[id_str] = true


func _ensure_ui() -> void:
	if _panel != null:
		return
	_container = MarginContainer.new()
	_container.name = "HintBubbleMargin"
	_container.anchor_left = 0.0
	_container.anchor_right = 1.0
	_container.anchor_top = 0.0
	_container.anchor_bottom = 0.0
	_container.offset_left = 24.0
	_container.offset_right = -24.0
	_container.offset_top = 24.0
	_container.offset_bottom = 24.0
	_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_container.grow_vertical = Control.GROW_DIRECTION_END
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.focus_mode = Control.FOCUS_NONE
	add_child(_container)

	_center = CenterContainer.new()
	_center.name = "HintBubbleCenter"
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.focus_mode = Control.FOCUS_NONE
	_container.add_child(_center)

	_panel = PanelContainer.new()
	_panel.name = "HintBubblePanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_panel.theme = GameHud.readable_theme()
	var paper := SoftTheme.inscription()
	paper.tone.a = 0.95
	_panel.add_theme_stylebox_override(&"panel", paper)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.focus_mode = Control.FOCUS_NONE
	_panel.visible = false
	_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_center.add_child(_panel)

	_label = Label.new()
	_label.name = "HintBubbleLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.focus_mode = Control.FOCUS_NONE
	_label.add_theme_font_override(&"font", SoftTheme.bold())
	_label.add_theme_color_override(&"font_color", SoftTheme.NIGHT)
	_label.add_theme_constant_override(&"line_spacing", 6)
	_panel.add_child(_label)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _finish_hide(id: String) -> void:
	if _current_id == id:
		_current_id = ""
		if _panel != null:
			_panel.visible = false
			_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _hide_if_idle() -> void:
	if _current_id.is_empty() and _panel != null:
		_panel.visible = false
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
