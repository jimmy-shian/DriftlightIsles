extends SceneTree

const SIZE: int = 512


func _initialize() -> void:
	var blotch: Image = _layer(11, 0.008, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	var edge: Image = _layer(23, 0.022, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	var brush: Image = _layer(37, 0.035, 3, FastNoiseLite.TYPE_PERLIN)
	var grain: Image = _layer(41, 0.22, 2, FastNoiseLite.TYPE_SIMPLEX)
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			var wash: float = blotch.get_pixel(x, y).r
			var pooled: float = 1.0 - clampf(absf(edge.get_pixel(x, y).r - 0.5) * 14.0, 0.0, 1.0)
			var red: float = clampf((wash - 0.5) * 1.25 + 0.5 - pooled * 0.07, 0.0, 1.0)
			var stroke: float = brush.get_pixel(x, (y * 4) % SIZE).r
			out.set_pixel(x, y, Color(red, stroke, grain.get_pixel(x, y).r))
	out.save_png(OS.get_cmdline_user_args()[0])
	quit()


func _layer(seed_value: int, frequency: float, octaves: int, kind: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = kind
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise.get_seamless_image(SIZE, SIZE)
