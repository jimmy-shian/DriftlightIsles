extends SceneTree

var columns: int = 4
var rows: int = 3
const OUTPUT: int = 256


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sheet: Image = Image.load_from_file(args[0])
	sheet.convert(Image.FORMAT_RGBA8)
	var names: PackedStringArray = args[2].split(",")
	if args.size() > 3:
		columns = int(args[3])
		rows = int(args[4])
	var cell := Vector2(float(sheet.get_width()) / columns, float(sheet.get_height()) / rows)
	for i: int in names.size():
		var seed_point := Vector2i((Vector2(i % columns, int(i / columns)) + Vector2(0.5, 0.5)) * cell)
		var low: Vector2i = seed_point
		var high: Vector2i = seed_point
		var seen: Dictionary = {seed_point: true}
		var queue: Array[Vector2i] = [seed_point]
		var bounds := Rect2i(Vector2i.ZERO, sheet.get_size())
		while not queue.is_empty():
			var here: Vector2i = queue.pop_back()
			low = low.min(here)
			high = high.max(here)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = here + step
				if bounds.has_point(next) and not seen.has(next) and _solid(sheet.get_pixelv(next)):
					seen[next] = true
					queue.append(next)
		var span: Vector2i = high - low + Vector2i.ONE
		var radius: float = minf(span.x, span.y) * 0.5 - 3.0
		var center: Vector2 = Vector2(low) + Vector2(span) * 0.5
		var side: int = int(ceil(radius * 2.0))
		var corner := Vector2i((center - Vector2(radius, radius)).round())
		var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
		for y: int in side:
			for x: int in side:
				var at: Vector2i = corner + Vector2i(x, y)
				var color: Color = sheet.get_pixel(clampi(at.x, 0, sheet.get_width() - 1), clampi(at.y, 0, sheet.get_height() - 1))
				color.a = clampf(radius - Vector2(x + 0.5, y + 0.5).distance_to(Vector2(side, side) * 0.5), 0.0, 1.0)
				out.set_pixel(x, y, color)
		out.resize(OUTPUT, OUTPUT, Image.INTERPOLATE_LANCZOS)
		out.save_png(args[1].path_join(names[i] + ".png"))
		print(names[i], " ", span)
	quit()


func _solid(c: Color) -> bool:
	return not (c.r > 0.75 and c.b > 0.75 and c.g < 0.35)
