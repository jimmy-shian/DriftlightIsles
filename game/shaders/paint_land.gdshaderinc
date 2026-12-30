#include "res://shaders/plant_wash.gdshaderinc"
uniform sampler2D wc_meadow : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_sandstone : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_water : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray land_tiles : repeat_enable, filter_linear;

uniform sampler2D meadow_paper : repeat_enable, filter_linear_mipmap;

float land_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float land_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(land_tiles, vec3((i + f + 0.5) / 256.0, 0.0), 0.0).r;
}

vec3 land_ripple(vec2 at, float force) {
	return wc_waves(wc_water, at * 0.50, TIME * vec2(0.014, -0.009)) * (1.0 + (land_noise(at) - 0.5) * force);
}

vec3 land_meadow(float value) {
	vec3 low = mix(vec3(0.32, 0.47, 0.39), vec3(0.60, 0.68, 0.46), smoothstep(0.15, 0.50, value));
	return mix(low, vec3(0.86, 0.85, 0.60), smoothstep(0.50, 0.90, value));
}

float cliff_detail(float reach) {
	return 1.0 - smoothstep(24.0, 52.0, reach);
}

vec3 wc_cliff(vec3 base, vec3 p, vec3 n, float warmth, float reach) {
	float detail = cliff_detail(reach);
	vec3 dye = wc_tri(wc_sandstone, p * vec3(0.095, 0.105, 0.095), n);
	return mix(base, wc_tint(base, dye, vec3(0.7842, 0.7133, 0.6334), 1.42, warmth * 0.34), 0.65 * detail);
}

vec3 wc_cliff(vec3 base, vec3 p, vec3 n, float warmth) {
	return wc_cliff(base, p, n, warmth, 0.0);
}

vec3 meadow_pair(vec2 uv) {
	vec2 turned = vec2(0.8 * uv.x - 0.6 * uv.y, 0.6 * uv.x + 0.8 * uv.y);
	return mix(texture(wc_meadow, uv).rgb, texture(wc_meadow, turned * 0.53 + vec2(0.317, 0.719)).rgb, 0.42);
}

vec3 land_ground(vec3 color, vec3 p, vec3 n) {
	float green = smoothstep(0.02, 0.09, color.g - max(color.r, color.b));
	float snow = smoothstep(0.72, 0.86, min(color.r, color.b)) * (1.0 - green);
	float wide = land_noise(p.xz * 0.055 + 7.3);
	float soft = land_noise(p.zx * 0.19 + p.y * 0.1);
	float value = dot(color, vec3(0.299, 0.587, 0.114)) * 0.72 + 0.17 + (wide - 0.5) * 0.42 + (soft - 0.5) * 0.22;
	vec3 plain = color * (1.0 + (wide - 0.5) * mix(0.16, 0.06, snow)) * mix(vec3(1.05, 1.0, 0.92), vec3(1.0), snow);
	float zone = land_noise(p.zx * 0.032 + 21.7);
	// 同一片草坡的底色以大區塊分布，較小的色塊沿著原有噪聲暈開。
	float wash = smoothstep(0.38, 0.65, soft * 0.72 + wide * 0.28);
	vec3 grass = land_meadow(value) * mix(vec3(0.87, 0.95, 1.12), vec3(1.04, 1.02, 0.94), smoothstep(0.22, 0.74, zone));
	grass *= mix(vec3(0.95, 0.97, 1.02), vec3(1.045, 1.025, 0.97), wash);
	// 草葉和碎花貼著地表，隨坡面顏色淡出，坑緣與原地形採相同投影。
	vec2 sheet = p.xz * 0.072 + vec2(wide, zone) * 0.16;
	vec3 brush = texture(meadow_paper, sheet).rgb;
	float fleck = smoothstep(0.72, 0.86, brush.r);
	float pigment = smoothstep(0.48, 0.75, brush.g);
	grass *= mix(vec3(0.77, 0.82, 0.88), vec3(1.17, 1.095, 1.00), pigment);
	grass = mix(grass, vec3(0.98, 0.92, 0.73), fleck * (0.46 + wide * 0.4));
	vec3 q = p * 0.145 + vec3(wide, soft, zone) * 0.18;
	vec3 w = n * n;
	w *= w;
	w /= max(dot(w, vec3(1.0)), 0.0001);
	vec3 dye = meadow_pair(q.zy) * w.x + meadow_pair(q.xz) * w.y + meadow_pair(q.xy) * w.z;
	float flower = smoothstep(0.74, 0.87, dye.b);
	return wc_tint(mix(plain, grass, green), dye, vec3(0.6952, 0.7185, 0.5315), mix(0.87, 0.52, snow), green * (0.38 + flower * 0.46));
}

vec3 land_ground(vec3 color, vec3 p) {
	return land_ground(color, p, vec3(0.0, 1.0, 0.0));
}

vec3 land_warm(float value) {
	vec3 low = mix(vec3(0.49, 0.41, 0.42), vec3(0.83, 0.68, 0.55), smoothstep(0.22, 0.58, value));
	return mix(low, vec3(0.98, 0.88, 0.73), smoothstep(0.54, 0.86, value));
}

vec3 land_cool(float value) {
	vec3 low = mix(vec3(0.39, 0.39, 0.48), vec3(0.70, 0.675, 0.675), smoothstep(0.20, 0.54, value));
	return mix(low, vec3(0.93, 0.905, 0.87), smoothstep(0.52, 0.84, value));
}

vec3 land_sand(float value) {
	vec3 low = mix(vec3(0.50, 0.40, 0.35), vec3(0.83, 0.70, 0.58), smoothstep(0.18, 0.54, value));
	return mix(low, vec3(0.985, 0.885, 0.765), smoothstep(0.50, 0.84, value));
}

float land_speck(vec3 p, vec3 n, float reach) {
	if (reach > 11.0) {
		return 0.0;
	}
	vec2 face = abs(n.y) > 0.6 ? p.xz : vec2(abs(n.x) > abs(n.z) ? p.z : p.x, p.y);
	float dust = land_noise(face * 58.0);
	return (smoothstep(0.70, 0.88, dust) * 0.45 - (1.0 - smoothstep(0.14, 0.32, dust))) * (1.0 - smoothstep(3.5, 11.0, reach));
}

float land_layers(vec3 p, vec3 n, float side) {
	float turn = atan(n.z, n.x) * 1.4324 + (land_noise(vec2(p.y * 0.16, side * 0.05)) - 0.5) * 1.5;
	float slab = floor(turn);
	float cut = turn - slab;
	float here = land_hash(vec2(mod(slab, 9.0), 2.3));
	float next = land_hash(vec2(mod(slab + 1.0, 9.0), 2.3));
	float facet = mix(here, next, smoothstep(0.78, 0.94, cut)) - 0.5;
	float tilt = (land_noise(p.xz * 0.030) - 0.5) * 2.2;
	float h = p.y * 0.10 + tilt + (land_noise(vec2(side * 0.13, 7.0)) - 0.5) * 0.5;
	float index = floor(h);
	float f = h - index;
	float band = mix(land_hash(vec2(index - 1.0, 4.7)), land_hash(vec2(index, 4.7)), smoothstep(0.0, 0.16, f)) - 0.5;
	float show = smoothstep(0.30, 0.65, land_noise(vec2(side * 0.07 + 5.0, p.y * 0.09)));
	float glow = smoothstep(-6.0, 16.0, p.y) * 0.05;
	return facet * 0.13 + band * 0.07 * show + (smoothstep(0.0, 0.5, f) - 0.6) * 0.05 * show + glow;
}

vec3 far_rock_wash(vec3 base, vec3 p, vec3 n, float warm, float reach) {
	float far_on = smoothstep(18.0, 50.0, reach);
	if (far_on <= 0.001) {
		return base;
	}
	float wx = land_noise(vec2(p.x * 0.031 + p.y * 0.024, p.z * 0.037 - 4.3)) - 0.5;
	float wy = land_noise(vec2(p.z * 0.029 - p.y * 0.021 + 9.1, p.x * 0.025 + 2.7)) - 0.5;
	float wz = land_noise(vec2(p.x * 0.043 - p.z * 0.027, p.y * 0.034 + 14.2)) - 0.5;
	vec3 q = p + vec3(wx, wy, wz) * 14.0;
	float mass_a = land_noise(vec2(q.x * 0.052 + q.y * 0.031, q.z * 0.041 - q.y * 0.019));
	float mass_b = land_noise(vec2(q.z * 0.038 - q.y * 0.047 + 17.4, q.x * 0.044 + q.y * 0.016 - 6.8));
	float blob = land_noise(vec2(q.x * 0.024 + q.z * 0.021 - 5.2, q.y * 0.026 - q.x * 0.013 + 8.9));
	float crack = land_noise(vec2(q.x * 0.095 - q.y * 0.058 + 23.0, q.z * 0.083 + q.y * 0.032));
	float field = mix(max(mass_a, mass_b) * 0.65 + min(mass_a, blob) * 0.35, blob * 0.55 + mass_b * 0.45, smoothstep(0.28, 0.72, crack));
	float raw = clamp((field - 0.50) * 2.15 + 0.50, 0.0, 1.0);
	float step_low = smoothstep(0.20, 0.34, raw);
	float step_mid = smoothstep(0.46, 0.60, raw);
	float step_high = smoothstep(0.70, 0.84, raw);
	float stepped = step_low * 0.36 + step_mid * 0.38 + step_high * 0.26;
	float ridge_a = 4.0 * step_low * (1.0 - step_low);
	float ridge_b = 4.0 * step_mid * (1.0 - step_mid);
	float ridge_c = 4.0 * step_high * (1.0 - step_high);
	float pooled_edge = max(ridge_a * 0.85, max(ridge_b, ridge_c * 0.70)) * (0.45 + 0.55 * crack);
	float hue_shift = land_noise(vec2(q.x * 0.018 - 3.7, q.z * 0.021 + q.y * 0.014));
	vec3 warm_shade = mix(vec3(0.64, 0.52, 0.50), vec3(0.70, 0.57, 0.47), hue_shift);
	vec3 warm_mid = mix(vec3(0.90, 0.83, 0.75), vec3(0.95, 0.86, 0.73), 1.0 - hue_shift);
	vec3 warm_lit = mix(vec3(1.22, 1.14, 0.99), vec3(1.16, 1.11, 1.01), hue_shift);
	vec3 cool_shade = mix(vec3(0.61, 0.63, 0.77), vec3(0.68, 0.65, 0.74), hue_shift);
	vec3 cool_mid = mix(vec3(0.86, 0.88, 0.94), vec3(0.91, 0.89, 0.92), 1.0 - hue_shift);
	vec3 cool_lit = mix(vec3(1.20, 1.18, 1.10), vec3(1.15, 1.17, 1.18), hue_shift);
	vec3 warm_tone = stepped < 0.5 ? mix(warm_shade, warm_mid, stepped * 2.0) : mix(warm_mid, warm_lit, (stepped - 0.5) * 2.0);
	vec3 cool_tone = stepped < 0.5 ? mix(cool_shade, cool_mid, stepped * 2.0) : mix(cool_mid, cool_lit, (stepped - 0.5) * 2.0);
	vec3 tone_mix = mix(cool_tone, warm_tone, warm);
	float upward = smoothstep(0.68, 0.94, abs(n.y));
	float face_ang = atan(n.z, n.x) * 2.1 + wx * 3.4 + wy * 2.8;
	float face_split = smoothstep(0.28, 0.72, land_noise(vec2(face_ang, q.y * 0.032 + mass_b * 2.1)));
	tone_mix *= mix(0.85, 1.14, face_split * (1.0 - upward) + 0.5 * upward);
	tone_mix *= 1.0 - 0.125 * pooled_edge * (1.0 - upward);
	float distant_fade = 1.0 - 0.36 * smoothstep(155.0, 330.0, reach);
	return mix(base, base * tone_mix, far_on * 0.94 * distant_fade * (1.0 - 0.55 * upward));
}

vec3 land_rock(vec3 color, vec3 p, vec3 n, float reach, float force) {
	float side = p.x * 0.8 + p.z * 0.6;
	float upward = smoothstep(0.55, 0.85, abs(n.y));
	float value = dot(color, vec3(0.299, 0.587, 0.114)) * 0.80 + 0.10;
	value += (land_noise(vec2(side * 0.09, p.y * 0.07)) - 0.5) * 0.16;
	if (force > 0.9) {
		value += land_layers(p, n, side) * (1.0 - upward) * mix(0.22, 0.65, cliff_detail(reach));
		// 用岩壁原有的色層拉開赭石與灰紫，遠處仍保留霧色。
		value = value * 0.93 - 0.012;
	} else {
		// 石壇、階梯的亮面保留石材明暗，避免與象牙色披風和按鈕融在一起。
		value += n.y * 0.035 - 0.024;
	}
	value -= (1.0 - smoothstep(-0.75, 0.05, n.y)) * 0.13;
	float tan_stone = smoothstep(0.05, 0.16, color.r - color.b);
	vec3 body = force > 0.9 ? mix(land_cool(value), land_warm(value), tan_stone) : land_sand(value);
	// 岩紋沿垂直面滲色，受潮的苔痕只落在有斜度的岩肩。
	float paper = land_noise(p.xz * 1.42 + p.y * vec2(0.91, 1.36));
	float near_stone = 1.0 - smoothstep(22.0, 95.0, reach);
	float mineral = smoothstep(0.24, 0.74, paper + 0.08 * n.y);
	body *= mix(vec3(1.0), mix(vec3(0.84, 0.85, 0.94), vec3(1.05, 1.02, 0.99), mineral), near_stone * (force > 0.9 ? 0.78 : 0.45));
	if (force > 0.9) {
		float growth = land_noise(p.zx * 0.45 + p.y * 0.1);
		float moss = smoothstep(0.39, 0.71, n.y + (paper - 0.5) * 0.45) * smoothstep(0.5, 0.78, growth);
		body = mix(body, vec3(0.59, 0.63, 0.42) * (0.56 + value * 0.61), moss * (1.0 - smoothstep(0.90, 0.98, n.y)) * near_stone * 0.60);
	}
	body *= 1.0 + land_speck(p, n, reach) * 0.05;
	float rise = clamp(n.y, 0.0, 1.0);
	body *= mix(vec3(1.0), CREAM, 4.0 * rise * (1.0 - rise));
	float vivid = max(max(color.r, color.g), color.b) - min(min(color.r, color.g), color.b);
	body = mix(body, color, force > 0.9 ? 0.0 : smoothstep(0.24, 0.36, vivid));
	body = force > 0.9 ? wc_cliff(body, p, n, tan_stone, reach) : body;
	return force > 0.9 ? far_rock_wash(body, p, n, tan_stone, reach) : body;
}

vec3 land_facet(vec3 n, vec3 p) {
	float side = p.x * 0.8 + p.z * 0.6;
	float bend = (land_noise(vec2(p.y * 0.16, side * 0.05)) - 0.5) * 1.5;
	bend += (land_noise(p.xz * 0.18 + p.y * vec2(0.07, -0.12)) - 0.5) * 1.28;
	float turn = atan(n.z, n.x) * 1.4324 + bend;
	float slab = floor(turn) + smoothstep(0.22, 0.96, fract(turn)) + 0.5;
	float a = (slab - bend) / 1.4324;
	return normalize(vec3(cos(a) * length(n.xz), n.y + (land_noise(vec2(side * 0.36 + bend, p.y * 0.41)) - 0.5) * 0.7, sin(a) * length(n.xz)));
}

vec3 land_under(float deep) {
	return mix(vec3(0.55, 0.56, 0.69), vec3(1.0), smoothstep(-34.0, -5.0, deep));
}

vec3 land_rim(vec3 color, vec3 normal, vec3 view, float reach, float ink) {
	float facing = dot(normalize(normal), normalize(view));
	float edge = 1.0 - smoothstep(0.0, 0.5, abs(facing));
	float near = 1.0 - smoothstep(30.0, 110.0, reach);
	color *= mix(vec3(1.0), vec3(0.60, 0.44, 0.33), smoothstep(0.35, 0.95, edge) * near * 0.20);
	color = mix(color, haze_color, edge * edge * 0.24 * smoothstep(70.0, 240.0, reach));
	return mix(color, INK, (1.0 - smoothstep(0.03, 0.24, facing)) * ink * near * 0.62);
}
