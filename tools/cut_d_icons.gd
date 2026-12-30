extends SceneTree

# 母圖維持透明。鍵面、外圈與陰影離線合成，遊戲沿用原來的 PNG 路徑。
const ROOT := "res://../assets/art_masters/ui/d_hud/"
const DEST := "res://assets/ui/buttons/"
const SIZE := 256
const TOOLS := [
	"build", "bag", "settings", "instrument",
	"done", "close", "remove", "rotate",
	"undo", "place", "move", "fish",
	"time", "weather", "help", "",
]
const MOTION := [
	"jump", "climb", "thrust",
	"wing_open", "wing_close", "flap",
	"dive", "surface", "leap",
]
const FIT := {"build": 134, "bag": 146, "settings": 156, "instrument": 160,
	"jump": 161, "climb": 167, "thrust": 177, "wing_open": 174, "wing_close": 164,
	"flap": 170, "dive": 165, "surface": 155, "leap": 151,
	"done": 145, "close": 121, "remove": 143, "rotate": 137, "undo": 149, "fish": 145}
const FACE_CENTER := Vector2(128, 122)


func _initialize() -> void:
	var result := _cut("tools", TOOLS, [0, 313, 625, 942, 1254], [0, 315, 626, 937, 1254], 150)
	if result:
		result = _cut("motion", MOTION, [0, 443, 773, 1254], [0, 433, 776, 1254], 166)
	if result:
		result = _cut("panel", ["prev", "next", "close_seal"], [0, 724, 1448, 2172], [0, 724], 248)
	quit(0 if result else 1)


func _keycap(ocean: bool) -> Image:
	var plate := Image.create(SIZE * 2, SIZE * 2, false, Image.FORMAT_RGBA8)
	var grain := FastNoiseLite.new()
	grain.seed = 47
	grain.frequency = 0.26
	var wash := FastNoiseLite.new()
	wash.seed = 31
	wash.frequency = 0.027
	var light := Color("509695") if ocean else Color("fffcf0")
	var shade := Color("154551") if ocean else Color("e5bd82")
	for y in plate.get_height():
		for x in plate.get_width():
			var p := Vector2(x + 0.5, y + 0.5) * 0.5 - FACE_CENTER
			var stain := wash.get_noise_2d(x * 0.5, y * 0.5)
			var r := p.length() + 0.76 * stain
			var edge := (p - Vector2(0, 8)).length()
			var shadow := (p - Vector2(0, 12)).length()
			var side := clampf(0.5 + p.x / 232.0, 0.0, 1.0)
			var col := Color(0.13, 0.105, 0.08, 0.40 * (1.0 - smoothstep(113.0, 122.0, shadow)))
			if minf(edge, r) < 117.0:
				# 底圈比按鍵面低，固定上緣受光、下緣留出可見厚度。
				var metal := 0.5 + 0.5 * sin(12.0 * side - 0.8)
				col = Color("583c2b").lerp(Color("ba803f"), 0.55 * metal)
				if edge > 114.0:
					col = Color("5a402e")
			if r < 115.0:
				var gleam := clampf(0.53 - (p.y + p.x * 0.38) / 245.0 + 0.27 * sin(14.0 * side), 0.0, 1.0)
				col = Color("b57536").lerp(Color("fff4b6"), gleam)
				if r > 112.0:
					col = col.lerp(Color("fcf6dc"), 0.75)
				elif r < 106.5:
					col = Color("7b522b").lerp(Color("ce984f"), 1.0 - gleam)
			if r < 103.0:
				var amount := clampf(0.19 + (p.y + p.x * 0.35) / 285.0 + 0.48 * pow(r / 103.0, 3.0), 0.0, 1.0)
				col = light.lerp(shade, amount)
				# 面釉與內圈金線，空閒狀態即可辨認完整邊界。
				var glint := 1.0 - smoothstep(0.0, 43.0, (p - Vector2(-36, -66)).length())
				col = col.lerp(Color("fffdeb"), glint * (0.26 if ocean else 0.65))
				if r > 98.0:
					col = col.lerp(Color("ffffed"), clampf(0.12 - p.y / 175.0, 0.0, 0.69))
				elif absf(r - 93.5) < 1.0:
					col = col.lerp(Color("fbe5aa") if ocean else Color("bb8c4d"), 0.52)
				var axis := p.abs()
				if absf(maxf(axis.x, axis.y) - 93.5) + minf(axis.x, axis.y) * 0.62 < 4.0:
					col = Color("ffe5a3") if ocean else Color("bd8840")
			var noise := 1.0 + 0.072 * stain + 0.075 * grain.get_noise_2d(x * 0.5, y * 0.5)
			plate.set_pixel(x, y, Color(col.r * noise, col.g * noise, col.b * noise, col.a))
	plate.fix_alpha_edges()
	plate.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return plate


func _mount(plate: Image, art: Image) -> Image:
	var target := plate.duplicate() as Image
	var origin := Vector2i(FACE_CENTER) - art.get_size() / 2
	var shadow := art.duplicate() as Image
	for y in art.get_height():
		for x in art.get_width():
			shadow.set_pixel(x, y, Color(0.13, 0.085, 0.04, art.get_pixel(x, y).a * 0.38))
	var rect := Rect2i(Vector2i.ZERO, art.get_size())
	target.blend_rect(shadow, rect, origin + Vector2i(0, 4))
	target.blend_rect(art, rect, origin)
	return target


func _cut(file: String, items: Array, xs: Array, ys: Array, fit: int) -> bool:
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(ROOT + file + ".png"))
	if atlas == null or atlas.get_size() != Vector2i(xs.back(), ys.back()):
		push_error("圖集尺寸不符 " + file)
		return false
	atlas.convert(Image.FORMAT_RGBA8)
	var cols := xs.size() - 1
	var plate := _keycap(file == "motion") if file != "panel" else null
	for i in items.size():
		var key: String = items[i]
		if key.is_empty():
			continue
		var row := i / cols
		var col := i % cols
		var edges := [0, 380, 773, 1254] if file == "motion" and row == 2 else xs
		var tile := atlas.get_region(Rect2i(edges[col], ys[row], edges[col + 1] - edges[col], ys[row + 1] - ys[row]))
		# 忽略裁切留白中的極淡雜點，保留原稿抗鋸齒。
		for y in tile.get_height():
			for x in tile.get_width():
				if tile.get_pixel(x, y).a < 0.11:
					tile.set_pixel(x, y, Color.TRANSPARENT)
		var bounds := tile.get_used_rect()
		if bounds.size.x < 70 or bounds.size.y < 70:
			push_error("缺少圖示 " + key)
			return false
		var art := tile.get_region(bounds)
		art.fix_alpha_edges()
		var ratio := float(FIT.get(key, fit)) / maxi(art.get_width(), art.get_height())
		if file == "panel":
			# 三枚圓章去掉母圖輕微的橢圓形變，與既有按鈕對齊。
			art.resize(fit, fit, Image.INTERPOLATE_LANCZOS)
		else:
			# 方形和斜向圖案的角落也必須避開內圈金線。
			var extent := 1.0
			var center := Vector2(art.get_size()) * 0.5
			for y in art.get_height():
				for x in art.get_width():
					if art.get_pixel(x, y).a > 0.25:
						extent = maxf(extent, center.distance_to(Vector2(x, y)))
			ratio = minf(ratio, 86.0 / extent)
			art.resize(roundi(art.get_width() * ratio), roundi(art.get_height() * ratio), Image.INTERPOLATE_LANCZOS)
		var target: Image
		if plate != null:
			target = _mount(plate, art)
		else:
			target = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
			target.blit_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), (target.get_size() - art.get_size()) / 2)
		target.fix_alpha_edges()
		print(key, " ", bounds, " → ", art.get_size())
		if target.save_png(DEST + key + ".png") != OK:
			return false
	return true
