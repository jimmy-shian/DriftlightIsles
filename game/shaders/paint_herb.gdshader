shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform sampler2D wc_foliage : repeat_enable, filter_linear_mipmap;
uniform vec3 player_position = vec3(0.0, -1000.0, 0.0);
uniform float upright = 0.6;

varying vec3 herb_at;
varying vec3 herb_normal;
varying float vary;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	herb_at = at;
	herb_normal = scaled_normal(MODEL_MATRIX, NORMAL);
	vary = sin(floor(at.x * 0.7) * 12.9 + floor(at.z * 0.7) * 78.2) * 0.5 + 0.5;
	vec3 away = at - player_position;
	vec3 push = vec3(away.x, 0.0, away.z) * (1.0 - smoothstep(0.3, 1.5, length(away))) * 0.25;
	VERTEX += (inverse(MODEL_MATRIX) * vec4((wind_sway(at, 1.0) + push) * (1.0 - COLOR.a), 0.0)).xyz;
}

void fragment() {
	vec3 color = to_display(COLOR.rgb);
	float petal = smoothstep(0.025, 0.16, max(color.r, color.b) - color.g) * smoothstep(0.48, 0.83, max(color.r, color.b));
	float green = smoothstep(0.015, 0.10, color.g - max(color.r, color.b));
	color = plant_wash(color, 1.0) * mix(vec3(0.92, 0.97, 1.03), vec3(1.05, 1.02, 0.95), vary);
	float far = smoothstep(8.0, 32.0, length(VERTEX));
	color = wc_leaf(color, wc_tri(wc_foliage, herb_at * 0.88, normalize(herb_normal)), far);
	float tip = smoothstep(0.02, 0.78, 1.0 - COLOR.a);
	vec3 tint = mix(vec3(0.268, 0.366, 0.343), vec3(0.458, 0.565, 0.388), smoothstep(0.0, 0.52, tip));
	tint = mix(tint, vec3(0.84, 0.87, 0.58), smoothstep(0.38, 1.0, tip));
	float strength = (1.0 - 0.42 * far);
	color = mix(color, tint, green * strength * 0.43);
	color = mix(color, vec3(0.953, 0.925, 0.862), petal * strength * (0.045 + 0.13 * tip));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(FRONT_FACING ? NORMAL : -NORMAL, up, upright));
	ALBEDO = mix(color, haze_color, smoothstep(30.0, 170.0, length(VERTEX)) * 0.35);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
