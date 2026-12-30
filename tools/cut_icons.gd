extends SceneTree

const DIR := "res://assets/ui/buttons/"
const OUT := 256
const INNER := 232


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sheet := Image.load_from_file(args[0])
	sheet.convert(Image.FORMAT_RGBA8)
	var columns := int(args[1])
	var rows := int(args[2])
	var names := args[3].split(",")
	var back := sheet.get_pixel(4, 4)
	var cell := Vector2i(sheet.get_width() / columns, sheet.get_height() / rows)
	for i in names.size():
		if names[i] == "-":
			continue
		var art := sheet.get_region(Rect2i(Vector2i(i % columns, i / columns) * cell, cell))
		_key(art, back)
		_save(art.get_region(art.get_used_rect()), names[i])
	quit()


func _key(art: Image, back: Color) -> void:
	for y in art.get_height():
		for x in art.get_width():
			var c := art.get_pixel(x, y)
			var far := Vector3(c.r - back.r, c.g - back.g, c.b - back.b).length()
			var a := smoothstep(0.045, 0.16, far)
			if a <= 0.0:
				art.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			art.set_pixel(x, y, Color(
				clampf((c.r - back.r * (1.0 - a)) / a, 0.0, 1.0),
				clampf((c.g - back.g * (1.0 - a)) / a, 0.0, 1.0),
				clampf((c.b - back.b * (1.0 - a)) / a, 0.0, 1.0), a))


func _save(art: Image, name: String) -> void:
	var fit := float(INNER) / maxi(art.get_width(), art.get_height())
	art.resize(int(art.get_width() * fit), int(art.get_height() * fit), Image.INTERPOLATE_LANCZOS)
	var at := Vector2i((OUT - art.get_width()) / 2, (OUT - art.get_height()) / 2)
	var shade := Image.create(OUT, OUT, false, Image.FORMAT_RGBA8)
	for y in art.get_height():
		for x in art.get_width():
			shade.set_pixel(at.x + x, at.y + y, Color(0.3, 0.22, 0.15, art.get_pixel(x, y).a * 0.55))
	shade.resize(OUT / 8, OUT / 8, Image.INTERPOLATE_LANCZOS)
	shade.resize(OUT, OUT, Image.INTERPOLATE_CUBIC)
	var out := Image.create(OUT, OUT, false, Image.FORMAT_RGBA8)
	out.blend_rect(shade, Rect2i(0, 0, OUT, OUT), Vector2i(0, 3))
	out.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), at)
	out.save_png(DIR + name + ".png")
