shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/object_wash.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D wc_cobble : repeat_enable, filter_linear_mipmap;
uniform bool land = false;
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);

varying vec3 paint_at;
varying vec3 paint_normal;

void vertex() {
	paint_at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	paint_normal = NORMAL;
	if (COLOR.a < 0.995) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - COLOR.a), 0.0)).xyz;
	}
}

void fragment() {
	float reach = length(VERTEX);
	float stone_far = smoothstep(14.0, 46.0, reach);
	float footprint = length(fwidth(paint_at));
	float detail = (1.0 - stone_far) * (1.0 - smoothstep(0.04, 0.19, footprint));
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (land) {
		vec3 base = to_display(COLOR.rgb);
		vec3 axis = normalize(paint_normal);
		float green = base.g - max(base.r, base.b);
		float pale = min(base.r, min(base.g, base.b));
		float gold = 0.0;
		vec3 brush = texture(wash_map, brush_uv(paint_at) * 0.27).rgb;
		float pool = smoothstep(0.30, 0.68, brush.r * 0.74 + brush.g * 0.26);
		vec3 stone;
		if (green > 0.025 || (pale > 0.80 && base.r - base.b < 0.075) || (green > 0.005 && pale > 0.25)) {
			stone = land_ground(base, paint_at, axis);
		} else {
			stone = land_rock(base, paint_at, axis, reach, 0.8);
			float timber = smoothstep(0.104, 0.116, base.r - base.g) * (1.0 - smoothstep(0.52, 0.60, base.g));
			float neutral = (1.0 - timber) * (1.0 - smoothstep(0.21, 0.34, abs(base.r - base.g) + abs(base.g - base.b)));
			vec3 cobble = wc_tri(wc_cobble, paint_at * 0.34, axis);
			stone = mix(base, wc_stone(stone, cobble), neutral * (1.0 - 0.22 * stone_far));
			gold = smoothstep(0.155, 0.215, base.g - base.b) * smoothstep(0.235, 0.30, base.r - base.b) * (1.0 - smoothstep(0.0, 0.025, green));
			if (detail > 0.001) {
				float sun = dot(world_normal, sun_direction);
				float facing = abs(dot(NORMAL, VIEW));
				float up = world_normal.y;
				float cut = land_noise(brush_uv(paint_at) * 3.1 + vec2(2.7, 8.4));
				float stroke = mix(pool, cut, 0.54);
				stone = masonry_wash(stone, cobble.g, stroke, sun, up, facing, neutral * detail);
				float foot = (1.0 - smoothstep(0.53, 0.77, base.g)) * (1.0 - smoothstep(0.0, 0.55, up));
				float corner = smoothstep(0.06, 0.31, min(abs(axis.x), abs(axis.z)) + abs(up) * 0.55) * (1.0 - smoothstep(0.52, 0.90, up));
				float moss = smoothstep(0.54, 0.79, cut + (0.74 - cobble.g) * 1.6) * max(foot, corner);
				stone = mix(stone, SAGE, moss * 0.33 * neutral * detail);
				stone += vec3(0.054, 0.034, 0.014) * max(foot, corner) * (1.0 - smoothstep(-0.3, 0.55, sun)) * detail;
				stone *= mix(vec3(1.0), object_light(smoothstep(-0.36, 0.66, sun)) * (0.91 + 0.18 * stroke), timber * detail);
			}
		}
		// 與建材共用紙紋，顏料沿石面暈開。背光處帶冷色，轉角仍保留暖光。
		vec3 glaze = mix(vec3(0.945, 0.936, 0.948), vec3(1.02, 1.01, 1.0), pool);
		stone *= mix(vec3(1.0), glaze, 1.0 - smoothstep(10.0, 32.0, reach));
		ALBEDO = mix(mix(stone, land_rim(stone, NORMAL, VIEW, reach, 0.0), 0.84), base, gold);
	} else {
		// 服裝、釣具與魚身沿用原有配色，避免套入草地與岩層的色調。
		// 大型牆面也共用這個材質，以三向投影避免側面出現斜向拉痕。
		vec3 dab = wash_at(paint_at * 5.0, normalize(paint_normal));
		vec3 paper = texture(wash_map, brush_uv(paint_at) * 0.71).rgb;
		dab = mix(dab, paper, 0.64 + 0.08 * detail);
		vec3 base = to_display(COLOR.rgb) * (1.0 + (dab.b - 0.5) * (0.10 + 0.045 * detail));
		float value = dot(base, vec3(0.299, 0.587, 0.114));
		float tint = max(max(base.r, base.g), base.b) - min(min(base.r, base.g), base.b);
		float cool_leaf = smoothstep(0.008, 0.042, base.g - base.r);
		float stone = (1.0 - smoothstep(0.09, 0.15, tint)) * (1.0 - cool_leaf) * smoothstep(0.30, 0.44, value) * (1.0 - smoothstep(0.84, 0.94, value));
		base = mix(base, value * vec3(1.24, 1.07, 0.88), stone * 0.75 * smoothstep(1.6, 3.2, length(paint_at)));
		stone *= smoothstep(1.6, 3.2, length(paint_at));
		if (stone > 0.01) {
			base = mix(base, wc_stone(base, wc_tri(wc_cobble, paint_at * 0.42, normalize(paint_normal))), stone * (1.0 - 0.22 * stone_far));
		}
		float sunlit = smoothstep(-0.38, 0.70, dot(world_normal, sun_direction) + (dab.g - 0.5) * 0.18 * detail);
		float strength = (0.56 + 0.44 * stone) * (1.0 - smoothstep(0.18, 0.38, tint));
		vec3 washed = object_wash(base, mix(0.5, dab.r, detail), NORMAL, VIEW, world_normal.y, reach);
		ALBEDO = mix(washed, base, stone * 0.16) * mix(vec3(1.0), object_light(sunlit), strength * detail);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
