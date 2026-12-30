shader_type spatial;
render_mode specular_disabled, cull_disabled, shadows_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"

uniform vec4 leaf_tone = vec4(0.0);
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
varying vec3 tint;

void vertex() {
	tint = plant_wash(mix(INSTANCE_CUSTOM.rgb, leaf_tone.rgb, leaf_tone.a), 0.8);
	float tip = smoothstep(0.0, 0.96, UV.y);
	float petal = smoothstep(0.03, 0.14, tint.r - tint.g) * smoothstep(0.02, 0.15, tint.b - tint.g + 0.05);
	vec3 leaf = mix(vec3(0.29, 0.385, 0.35), vec3(0.84, 0.87, 0.58), tip);
	tint = mix(tint, leaf, (1.0 - petal) * (0.41 - tip * 0.13));
	tint = mix(tint, vec3(0.995, 0.877, 0.83), petal * (0.08 + 0.18 * tip));
}

void fragment() {
	float grain = texture(paper, UV * 0.6).g;
	float edge = smoothstep(0.24, 0.53, length(UV - 0.5));
	ALBEDO = mix(tint * (0.95 + grain * 0.1), vec3(0.953, 0.925, 0.862), edge * (0.09 + 0.14 * UV.y));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
