shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 day_tint = vec3(1.0);
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float across = dot(at.xz, vec2(0.91, 1.13));
	float fall = at.y + TIME * 3.2;
	float filament = texture(grain, vec2(across * 0.47, fall * 0.066)).r;
	float streak = land_noise(vec2(across * 8.4 + 0.23 * filament, fall * 0.72));
	float glaze = land_noise(vec2(across * 2.1, fall * 0.38));
	vec3 water = mix(vec3(0.29, 0.56, 0.62), vec3(0.60, 0.80, 0.78), 0.28 + 0.72 * glaze);
	float detail = 1.0 - smoothstep(32.0, 100.0, length(VERTEX));
	float thread = 1.0 - smoothstep(0.012, 0.095, abs(streak - filament));
	float froth = smoothstep(0.51, 0.84, streak * 0.67 + filament * 0.33);
	froth += thread * detail * (0.14 + 0.26 * glaze);
	float crest = 1.0 - smoothstep(0.04, 0.68, UV.x + (streak - 0.5) * 0.18);
	float curl = smoothstep(0.0, 0.16, UV.x) * crest;
	water = mix(water, vec3(0.60, 0.80, 0.78), crest);
	water *= wc_waves(wc_water, vec2(across * 0.28, at.y * 0.10), TIME * vec2(0.006, 0.448));
	float foam = froth * mix(0.79, 0.13, crest) + curl * (0.32 + 0.46 * glaze);
	ALBEDO = mix(water, vec3(0.99, 0.96, 0.86), min(foam, 1.0)) * day_tint;
	float tail = min(4.6, (UV.x + UV.y) * 0.58);
	float drift = (0.20 + 0.23 * glaze + 0.32 * filament) * tail;
	float veil = smoothstep(0.0, drift + tail * 0.48, UV.y);
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.90, 0.87) * day_tint, (1.0 - veil) * 0.62);
	ALPHA = mix(1.0, 0.69 + 0.29 * min(1.0, streak + foam), smoothstep(1.1, 3.2, UV.x)) * veil;
}
