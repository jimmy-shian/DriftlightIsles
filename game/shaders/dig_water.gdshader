shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/plant_wash.gdshaderinc"
uniform sampler2D wc_water : repeat_enable, filter_linear_mipmap;
uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform vec3 reflected_sky = vec3(0.83, 0.90, 0.94);
uniform vec3 day_tint = vec3(1.0);
uniform bool raining = false;

varying vec2 flat_position;
varying float water_depth;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_position = p.xz;
	// 同一份坑面投影成水平面，UV.x 保留各點原先的海拔。
	water_depth = p.y - UV.x;
}

void fragment() {
	vec2 p = flat_position;
	float wash = texture(wash_map, p * vec2(0.14, 0.36) + TIME * vec2(0.015, -0.01)).r;
	float glint = texture(wash_map, p * vec2(0.18, 0.89) - TIME * vec2(0.013, 0.008)).g;
	float facing = abs(dot(NORMAL, VIEW));
	float reflectance = pow(clamp(1.0 - facing, 0.0, 1.0), 2.0);
	float depth_mix = smoothstep(0.0, 0.9, water_depth);
	vec3 tint = mix(vec3(0.60, 0.80, 0.78), vec3(0.29, 0.56, 0.62), depth_mix);
	vec3 base = mix(tint * day_tint, reflected_sky, reflectance * 0.6 + 0.14 * wash);
	base *= wc_waves(wc_water, p * 0.34, TIME * vec2(0.021, -0.013));
	float shore = 1.0 - smoothstep(0.016, 0.072, water_depth + (wash - 0.5) * 0.06);
	float net_a = 1.0 - smoothstep(0.008, 0.082, abs(wash - glint));
	float net_b = 1.0 - smoothstep(0.012, 0.091, abs(wash + glint - 1.0));
	float shine = smoothstep(0.60, 0.80, glint) * smoothstep(0.43, 0.67, wash);
	shine += (net_a * 0.28 + net_b * 0.19) * smoothstep(0.05, 0.32, facing);
	if (raining) {
		// 每格一滴，錯開漣漪的圓心、相位與明暗。
		vec2 q = p * 1.42;
		vec2 cell = floor(q);
		vec3 seed = texture(wash_map, cell * 0.173 + 0.32).rgb;
		vec2 center = clamp(seed.xy, vec2(0.35), vec2(0.65));
		float life = fract(TIME * 1.34 + seed.z * 3.0 + UV.y);
		float ring = abs(length(fract(q) - center) - life * 0.34);
		shine += (1.0 - smoothstep(0.005, 0.024 + min(0.026, fwidth(ring)), ring)) * (1.0 - life) * 1.34;
	}
	float light = min(1.0, 0.54 * shore + 0.75 * shine * (1.0 - smoothstep(18.0, 66.0, length(VERTEX))));
	ALBEDO = mix(base * (0.9 + 0.2 * wash), vec3(0.99, 0.96, 0.86) * day_tint, light);
	ALPHA = smoothstep(0.001, 0.018, water_depth) * min(0.9, 0.32 + 0.31 * depth_mix + light * 0.36 + reflectance * 0.16);
}
