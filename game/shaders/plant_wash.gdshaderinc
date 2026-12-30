vec3 wc_pair(sampler2D sheet, vec2 uv) {
	return mix(texture(sheet, uv).rgb, texture(sheet, uv * 0.573 + vec2(0.317, 0.719)).rgb, 0.34);
}

vec3 wc_tri(sampler2D sheet, vec3 p, vec3 n) {
	vec3 w = n * n;
	w *= w;
	w /= max(dot(w, vec3(1.0)), 0.0001);
	return wc_pair(sheet, p.zy) * w.x + wc_pair(sheet, p.xz) * w.y + wc_pair(sheet, p.xy) * w.z;
}

vec3 wc_tint(vec3 base, vec3 dye, vec3 average, float strength, float pigment) {
	vec3 ratio = dye / average;
	float value = dot(ratio, vec3(0.299, 0.587, 0.114));
	vec3 detail = mix(vec3(value), ratio, min(pigment * 2.5, 1.0));
	vec3 toned = base * clamp(1.0 + (detail - 1.0) * strength, vec3(0.38), vec3(1.42));
	return mix(toned, dye, pigment);
}

vec3 wc_leaf(vec3 base, vec3 dye, float far) {
	float green = smoothstep(0.015, 0.10, base.g - max(base.r, base.b));
	float snow = smoothstep(0.62, 0.80, min(base.r, min(base.g, base.b))) * (1.0 - green);
	return mix(base, wc_tint(base, dye, vec3(0.6127, 0.6370, 0.4476), mix(1.18, 0.28, snow), green * 0.28), 0.70 * (1.0 - far) * (1.0 - snow * 0.65));
}

vec3 wc_stone(vec3 base, vec3 dye) {
	float warm = smoothstep(0.015, 0.105, base.r - base.b);
	return wc_tint(base, dye, vec3(0.7901, 0.7387, 0.6744), 1.35, warm * 0.32);
}

vec3 wc_waves(sampler2D sheet, vec2 uv, vec2 velocity) {
	vec3 a = texture(sheet, uv + velocity).rgb;
	vec3 b = texture(sheet, uv * 1.42 + vec2(0.37, 0.61) + velocity * vec2(-0.73, 1.28)).rgb;
	vec3 ratio = mix(a, b, 0.39) / vec3(0.7366, 0.8054, 0.8107);
	float crest = smoothstep(0.87, 0.97, max(a.r, b.r));
	return vec3(1.0) + 0.70 * ((ratio - vec3(1.0)) * 0.84 + vec3(0.13, 0.10, 0.075) * crest);
}

// 只改綠葉的冷暖，保留粉花、白雪、發光植株和樹皮的原色。
vec3 plant_wash(vec3 color, float amount) {
	float green = smoothstep(0.015, 0.10, color.g - max(color.r, color.b));
	float tip = smoothstep(0.37, 0.84, color.g);
	vec3 tint = mix(vec3(0.83, 0.97, 1.15), vec3(1.02, 1.01, 0.96), tip);
	vec3 pigment = color * tint + vec3(0.0, 0.0, 0.065) * (1.0 - tip);
	// 陰處帶一點藍灰，向陽的葉片留暖黃和鼠尾草綠。
	float light = dot(pigment, vec3(0.299, 0.587, 0.114));
	vec3 sage = mix(vec3(0.82, 1.02, 0.98), vec3(1.06, 1.01, 0.73), tip);
	pigment = mix(pigment, light * sage, 0.43) + vec3(0.031, 0.007, 0.012);
	return mix(color, pigment, green * amount);
}
