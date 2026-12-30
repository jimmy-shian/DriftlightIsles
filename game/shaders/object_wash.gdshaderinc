// 局部座標跟著物件移動。兩軸都帶些高度，避免立面被拉成直條。
vec2 brush_uv(vec3 p) {
	return p.xz * vec2(0.59, 0.78) + p.y * vec2(0.41, -0.62);
}

vec3 object_light(float sunlit) {
	return mix(vec3(0.946, 0.931, 1.038), vec3(1.052, 1.028, 0.977), sunlit);
}

// 暖紙色留在向上的面，背光側保留灰紫。近處的墨痕隨原有紋理深淺變化。
vec3 object_wash(vec3 pigment, float brush, vec3 normal, vec3 view, float up, float reach) {
	float near_mix = 1.0 - smoothstep(14.0, 42.0, reach);
	float pool = (brush - 0.5) * near_mix;
	float light = smoothstep(-0.6, 0.85, up + pool * 0.30);
	vec3 glaze = mix(vec3(0.955, 0.945, 0.948), vec3(1.035, 1.018, 0.988), light);
	glaze += mix(vec3(0.002, -0.002, 0.031), vec3(0.009, 0.005, -0.003), light) * near_mix;
	vec3 color = pigment * glaze * (1.0 + pool * 0.15);
	float facing = abs(dot(normal, view));
	float edge = (1.0 - smoothstep(0.04, 0.37 + pool * 0.19, facing)) * (1.0 - smoothstep(8.0, 28.0, reach));
	color *= mix(vec3(1.0), CREAM, 4.0 * clamp(up, 0.0, 1.0) * (1.0 - clamp(up, 0.0, 1.0)) * near_mix);
	return color * mix(vec3(1.0), vec3(0.87, 0.82, 0.78), edge);
}

vec3 masonry_wash(vec3 stone, float cobble, float pool, float sun, float up, float facing, float detail) {
	float mark = cobble + (pool - 0.5) * 0.075;
	float facet = smoothstep(0.708, 0.774, mark);
	float lit = smoothstep(-0.32, 0.63, sun + (facet - 0.5) * 0.46);
	float value = dot(stone, vec3(0.299, 0.587, 0.114));
	vec3 shadow = value * vec3(0.885, 0.86, 0.97) + vec3(0.026, 0.024, 0.048);
	vec3 cream = value * vec3(1.075, 1.005, 0.89) + vec3(0.047, 0.042, 0.036);
	vec3 body = mix(stone, mix(shadow, cream, lit), 0.50);
	float joint = 1.0 - smoothstep(0.625, 0.708, mark);
	body = mix(body * (0.96 + 0.08 * facet), INK, joint * 0.10);
	float bevel = smoothstep(0.12, 0.65, up) * (1.0 - smoothstep(0.76, 0.99, up));
	float wear = max(bevel, smoothstep(0.64, 0.95, up) * (1.0 - smoothstep(0.15, 0.62, facing)));
	body = mix(body, vec3(0.953, 0.925, 0.862), wear * (0.15 + 0.22 * facet));
	return mix(stone, body, detail);
}
