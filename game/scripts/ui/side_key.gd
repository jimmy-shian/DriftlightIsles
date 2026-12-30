class_name SideKey
extends Button

var touch: TouchControls


func _has_point(point: Vector2) -> bool:
	return touch.on_context(global_position + point)
