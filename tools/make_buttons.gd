extends SceneTree

const DIR := "res://assets/ui/buttons/"
const SIZE := 384
const OUT := 256

const CREAM := "#f6ecd8"

var edge := FastNoiseLite.new()
var grain := FastNoiseLite.new()
var cloud := FastNoiseLite.new()


func _initialize() -> void:
	edge.seed = 3
	edge.frequency = 0.022
	grain.seed = 11
	grain.frequency = 0.22
	cloud.seed = 23
	cloud.frequency = 0.012
	_make("disc", [])
	_pill()
	quit()


func _dot(x: float, y: float, r: float) -> String:
	return "<circle cx='%s' cy='%s' r='%s' fill='#000'/>" % [x, y, r]


func _mask(body: String) -> Image:
	var image := Image.new()
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='100' height='100' viewBox='0 0 100 100'>%s</svg>" % body, SIZE / 100.0)
	return image


func _alpha(mask: Image, x: float, y: float) -> float:
	return mask.get_pixel(clampi(int(x), 0, mask.get_width() - 1), clampi(int(y), 0, mask.get_height() - 1)).a


func _wash(canvas: Image, mask: Image, tone: Color, opacity: float, wobble: float, rim: float) -> void:
	for y in canvas.get_height():
		for x in canvas.get_width():
			var u := x + edge.get_noise_2d(x, y) * wobble
			var v := y + edge.get_noise_2d(x + 517.0, y + 91.0) * wobble
			var a := _alpha(mask, u, v)
			if a <= 0.01:
				continue
			var inner := minf(minf(_alpha(mask, u - 5, v), _alpha(mask, u + 5, v)), minf(_alpha(mask, u, v - 5), _alpha(mask, u, v + 5)))
			var shade := 1.0 + cloud.get_noise_2d(x, y) * 0.14 + grain.get_noise_2d(x, y) * 0.07 - (1.0 - inner) * rim
			var color := Color(tone.r * shade, tone.g * shade, tone.b * shade, a * opacity)
			canvas.set_pixel(x, y, canvas.get_pixel(x, y).blend(color))


func _pill() -> void:
	var mask := Image.new()
	mask.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='240' height='80'><rect x='4' y='4' width='232' height='72' rx='36' fill='#000'/></svg>")
	var canvas := Image.create(240, 80, false, Image.FORMAT_RGBA8)
	_wash(canvas, mask, Color(CREAM), 0.95, 4.0, 0.2)
	canvas.save_png(DIR + "pill.png")


func _make(name: String, layers: Array) -> void:
	var canvas := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var disc := _mask(_dot(50, 50, 46.5))
	_wash(canvas, disc, Color(CREAM), 0.92, 6.0, 0.16)
	for layer: Array in layers:
		var tone := Color(layer[0] as String)
		_wash(canvas, _mask(layer[1]), tone, 0.97, 4.0, 0.0 if layer[0] == CREAM else 0.2)
	canvas.resize(OUT, OUT, Image.INTERPOLATE_LANCZOS)
	canvas.save_png(DIR + name + ".png")
