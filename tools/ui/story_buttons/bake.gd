extends SceneTree

# 只供離線製圖。先合併筆觸，再以固定種子加入水彩沉澱。遊戲不需讀 SVG 或逐像素處理。
const OUTPUT := "res://assets/ui/sandstone/journal/"
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var argv := OS.get_cmdline_user_args()
	if argv.is_empty():
		push_error("請指定 compose.py 產生的圖稿路徑")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(argv[0]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	_noise.seed = 47
	_noise.frequency = 0.065
	_rng.seed = 21
	var ink := Image.create_empty(data.width, data.height, false, Image.FORMAT_RGBA8)
	var raised := Image.create_empty(data.width, data.height, false, Image.FORMAT_RGBA8)
	var atlas: String = data.get("atlas", "icons")
	var selected := argv.slice(1)
	if not selected.is_empty():
		for key: String in selected:
			if not data.glyphs.has(key):
				push_error("圖集沒有指定圖示 " + key)
				quit(1)
				return
		if not _load_atlas(ink, atlas) or not _load_atlas(raised, atlas + "_on"):
			quit(1)
			return
	for key: String in data.glyphs:
		var rect: Array = data.layout[key]
		var offset := Vector2i(int(rect[0]), int(rect[1]))
		var size := Vector2i(int(rect[2]), int(rect[3]))
		var img := Image.new()
		if img.load_svg_from_string(data.glyphs[key]) != OK:
			push_error("圖示無法載入 " + key)
			quit(1)
			return
		img.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		# 飛行圖章以實際筆觸外框置中，讓指尖、圓心與不同姿勢的圖案共用同一點。
		if key in ["jump", "climb", "descend", "flap", "thrust", "dive", "surface"]:
			var bounds := img.get_used_rect()
			var centered := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
			centered.blit_rect(img, bounds, Vector2i(Vector2(size - bounds.size) * 0.5))
			img = centered
		_pigment(img, false)
		if not selected.is_empty() and key not in selected:
			continue
		if img.get_used_rect().size.x < 16:
			push_error("無法烘焙圖示 " + key)
			quit(1)
			return
		ink.blit_rect(img, Rect2i(Vector2i.ZERO, size), offset)
		raised.blit_rect(_selected(img), Rect2i(Vector2i.ZERO, size), offset)
	_save(ink, atlas)
	_save(raised, atlas + "_on")
	if not selected.is_empty():
		print("烘焙完成 ", atlas, " ", selected)
		quit()
		return
	for plate: String in data.plates:
		var img := Image.new()
		if img.load_svg_from_string(data.plates[plate]) != OK:
			push_error(plate)
			quit(1)
			return
		_pigment(img, true)
		_save(img, plate)
	print("烘焙完成 ", data.glyphs.size(), " 枚圖示，", data.plates.size(), " 張底板")
	quit()


func _load_atlas(img: Image, key: String) -> bool:
	var size := img.get_size()
	var result := img.load_png_from_buffer(FileAccess.get_file_as_bytes(OUTPUT + key + ".png"))
	if result != OK or img.get_size() != size or img.get_format() != Image.FORMAT_RGBA8:
		push_error("既有圖集格式或尺寸不符 " + key)
		return false
	return true


func _save(img: Image, key: String) -> void:
	if img.save_png(OUTPUT + key + ".png") != OK:
		push_error("無法寫入 " + key)
		quit(1)


func _rim(img: Image, x: int, y: int, step: int) -> Vector2:
	var lo := 1.0
	var hi := 0.0
	for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var px := clampi(x + delta.x * step, 0, img.get_width() - 1)
		var py := clampi(y + delta.y * step, 0, img.get_height() - 1)
		var alpha := img.get_pixel(px, py).a
		lo = minf(lo, alpha)
		hi = maxf(hi, alpha)
	return Vector2(lo, hi)


func _pigment(img: Image, slab: bool) -> void:
	var source := img if slab else img.duplicate() as Image
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c := source.get_pixel(x, y)
			if slab and c.a < 0.01:
				continue
			var fiber := _rng.randf_range(-1.0, 1.0)
			var dry := _noise.get_noise_2d(x, y)
			var grain := dry * 0.021 + fiber * 0.019
			if not slab:
				var rim := _rim(source, x, y, 2)
				if c.a + rim.y < 0.002:
					continue
				var pool := _noise.get_noise_2d(x * 0.37 + 29.0, y * 0.37)
				var wet := clampf(c.a - rim.x, 0.0, 1.0)
				grain = dry * 0.14 + pool * 0.16 + fiber * 0.089 - wet * 0.18
				c.a *= clampf(0.97 + dry * 0.09 + fiber * 0.045 + wet * 0.1, 0.78, 1.0)
				c = Color(Color("94542e"), rim.y * (0.16 + dry * 0.12)).blend(c)
			var shine := 1.0 + grain
			img.set_pixel(x, y, Color(c.r * shine, c.g * shine, c.b * shine, c.a))


func _selected(source: Image) -> Image:
	var size := source.get_size()
	var result := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var c := source.get_pixel(x, y)
			var rim := _rim(source, x, y, 3)
			if c.a + rim.y < 0.003:
				continue
			var light := smoothstep(0.12, 0.76, c.get_luminance())
			var pigment := Color("31594e").lerp(Color("ffe39b"), light)
			var high := maxf(c.a - rim.x, 0.0) * (1.0 - float(y) / size.y)
			c = c.lerp(Color(pigment, c.a), 0.48)
			c = c.lerp(Color(Color("fff0bc"), c.a), high * 0.53)
			result.set_pixel(x, y, Color(Color("edbf58"), rim.y * 0.73).blend(c))
	return result
