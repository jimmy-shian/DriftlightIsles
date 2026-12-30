class_name SoftSlider
extends Button

signal moved(ratio: float)

const KNOB: float = 54.0
const RAIL: float = 2.5

var ratio: float = 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func show_ratio(next: float) -> void:
	ratio = clampf(next, 0.0, 1.0)
	queue_redraw()


func slide(at: Vector2) -> void:
	var span: float = maxf(size.x - KNOB, 1.0)
	moved.emit(clampf((at.x - global_position.x - KNOB * 0.5) / span, 0.0, 1.0))


func point_at(where: float) -> Vector2:
	return global_position + Vector2(KNOB * 0.5 + (size.x - KNOB) * where, size.y * 0.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			slide(global_position + click.position)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		slide(global_position + (event as InputEventMouseMotion).position)


func _draw() -> void:
	var middle: float = size.y * 0.5
	var at: float = KNOB * 0.5 + (size.x - KNOB) * ratio
	draw_style_box(SoftTheme.groove(Color(SoftTheme.SIDE, 0.28), 5), Rect2(4, middle - 5, size.x - 8, 10))
	draw_style_box(SoftTheme.groove(Color(SoftTheme.GOLD, 0.75), 5), Rect2(4, middle - 5, at - 4, 10))
	PaintedBox.pencil(get_canvas_item(), Vector2(4, middle), at - 4.0, Color("c39643"), false, RAIL)
	SoftTheme.peg(get_canvas_item(), Vector2(at, middle), SoftTheme.SAGE)
