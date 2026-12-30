class_name SwitchBox
extends StyleBox

var lit: bool = false
var position: float = 0.0


func _draw(item: RID, rect: Rect2) -> void:
	var center := rect.get_center()
	var tint := SoftTheme.SAGE if lit else SoftTheme.SAND
	var rail := SoftTheme.groove(Color(SoftTheme.SAGE if lit else SoftTheme.SIDE, 0.48), 10)
	rail.draw(item, Rect2(center - Vector2(51, 10), Vector2(102, 20)))
	PaintedBox.pencil(item, center - Vector2(49, 0), 98, Color(SoftTheme.INK, 0.45), false, 1.4)
	var tab := center + Vector2(lerpf(-36.0, 36.0, position), 0)
	SoftTheme.peg(item, tab, tint)
