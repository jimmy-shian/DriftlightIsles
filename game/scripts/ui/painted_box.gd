class_name PaintedBox
extends StyleBox

var texture: Texture2D
var cut: float = 0.0
var edge: float = 0.0
var bleed: float = 0.0
var body: Vector2 = Vector2.ZERO
var flipped: bool = false
var tone: Color = Color.WHITE
var back: Color = Color.TRANSPARENT
var rule_color: Color = Color.TRANSPARENT
var accent: Color = Color.TRANSPARENT
var linen := false
var inscription := false
var side_mark: bool = false


static func pencil(item: RID, start: Vector2, width: float, color: Color, vertical: bool = false, weight: float = 1.0) -> void:
	if width < 2.0:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 13:
		var t := float(i) / 12.0
		var drift := sin(t * 11.0) * 0.35 + sin(i * 2.5) * 0.13
		points.append(start + (Vector2(drift, t * width) if vertical else Vector2(t * width, drift)))
		var pressure := smoothstep(0.0, 0.17, minf(t, 1.0 - t)) * (0.94 + sin(i * 3.8) * 0.06)
		colors.append(Color(color, color.a * pressure))
	RenderingServer.canvas_item_add_polyline(item, points, colors, weight, true)


func _draw(item: RID, rect: Rect2) -> void:
	if linen:
		var area := rect.grow_individual(24, 0, 24, 0)
		if inscription:
			area = rect.grow_individual(48, 20, 48, 20)
		var pad := Vector2.ONE * bleed * (cut / edge) if edge > 0.0 else Vector2.ZERO
		_paper(item, area, pad)
		var inset := rect.size.x * (0.06 if inscription else 0.008)
		pencil(item, rect.position + Vector2(inset, 1), rect.size.x - inset * 2.0, Color("76513bb0"))
		var lower := rect.size.x * (0.19 if inscription else 0.016)
		pencil(item, Vector2(rect.position.x + lower, rect.end.y - 1), rect.size.x - lower * 2.0, Color("be913ee0"), false, 1.5)
		return
	if back.a > 0.0:
		SoftTheme.slab("orb").draw_rect(item, rect.grow_individual(8, 3, 8, 3), false, back)
	if rule_color.a > 0.0:
		pencil(item, Vector2(rect.position.x, rect.end.y - 0.5), rect.size.x, rule_color)
	if texture != null:
		_draw_paint(item, rect)
	if accent.a > 0.0:
		var span := rect.size[1 if side_mark else 0] * 0.52
		var start := Vector2(rect.get_center().x - span * 0.5, rect.end.y - rect.size.y * 0.075)
		if side_mark:
			start = Vector2(rect.position.x + 3.0, rect.get_center().y - span * 0.5)
		pencil(item, start, span, accent, side_mark, 2.6)
		var offset := Vector2(5, 0) if side_mark else Vector2(0, -5)
		pencil(item, start + offset, span, Color("c79950"), side_mark, 1.3)
		if side_mark:
			RenderingServer.canvas_item_add_circle(item, start + Vector2.DOWN * span * 0.5, 4.0, Color("9c5a3c"))


func _paper(item: RID, area: Rect2, pad: Vector2) -> void:
	if texture == null or not area.has_area():
		return
	var uv := pad / texture.get_size()
	var fade := (area.size * 0.16).min(Vector2.ONE * 22.0) / area.size
	var outer := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var inner := [fade, Vector2(1.0 - fade.x, fade.y), Vector2.ONE - fade, Vector2(fade.x, 1.0 - fade.y)]
	var clear := Color(tone, 0.0)
	var colors := PackedColorArray([clear, clear, tone, tone])
	for band: int in 5:
		var corners := inner
		if band < 4:
			var next := (band + 1) % 4
			corners = [outer[band], outer[next], inner[next], inner[band]]
		else:
			colors = PackedColorArray([tone, tone, tone, tone])
		var points := PackedVector2Array()
		var coords := PackedVector2Array()
		for corner: Vector2 in corners:
			points.append(area.position + area.size * corner)
			coords.append(uv + (Vector2.ONE - uv * 2.0) * corner)
		RenderingServer.canvas_item_add_polygon(item, points, colors, coords, texture.get_rid())


func _draw_paint(item: RID, rect: Rect2) -> void:
	if body == Vector2.ZERO:
		_slice(item, rect.grow(bleed))
		return
	var area: Rect2 = fitted(rect)
	area = area.grow(bleed * area.size.x / body.x)
	if flipped:
		area.size.x = -area.size.x
	RenderingServer.canvas_item_add_texture_rect(item, area, texture.get_rid(), false, tone)


func fitted(rect: Rect2) -> Rect2:
	var span: Vector2 = body * minf(rect.size.x / body.x, rect.size.y / body.y)
	return Rect2(rect.position + (rect.size - span) * 0.5, span)


func _slice(item: RID, area: Rect2) -> void:
	var full: Vector2 = texture.get_size()
	var side: float = minf(edge, minf(area.size.x, area.size.y) * 0.5)
	var from_x: Array[float] = [0.0, cut, full.x - cut, full.x]
	var from_y: Array[float] = [0.0, cut, full.y - cut, full.y]
	# 短按鈕的中段如果縮得比四角更小，縮圖取樣會把邊框暈成暗塊。
	# 取原圖中間足夠寬的區域，讓交界兩邊維持相同的像素密度。
	var center: Vector2 = ((area.size - Vector2.ONE * (side * 2.0)) * (cut / maxf(side, 0.001))).min(full - Vector2.ONE * (cut * 2.0))
	var to_x: Array[float] = [area.position.x, area.position.x + side, area.end.x - side, area.end.x]
	var to_y: Array[float] = [area.position.y, area.position.y + side, area.end.y - side, area.end.y]
	for y: int in 3:
		for x: int in 3:
			var to := Rect2(to_x[x], to_y[y], to_x[x + 1] - to_x[x], to_y[y + 1] - to_y[y])
			if to.size.x > 0.0 and to.size.y > 0.0:
				var source := Rect2(from_x[x], from_y[y], from_x[x + 1] - from_x[x], from_y[y + 1] - from_y[y])
				if x == 1:
					source.position.x = (full.x - center.x) * 0.5
					source.size.x = center.x
				if y == 1:
					source.position.y = (full.y - center.y) * 0.5
					source.size.y = center.y
				RenderingServer.canvas_item_add_texture_rect_region(item, to, texture.get_rid(), source, tone)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(bleed * maxf(1.0, rect.size.x / maxf(body.x, 1.0) if body != Vector2.ZERO else 1.0))
