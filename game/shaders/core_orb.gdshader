shader_type spatial;
render_mode unshaded;

uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
varying float lift;
varying vec2 brush;

void vertex() {
	lift = NORMAL.y * 0.5 + 0.5;
	brush = VERTEX.xy * 0.43 + VERTEX.z * vec2(0.28, -0.31);
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float wash = texture(wash_map, brush).r - 0.5;
	vec3 body = mix(vec3(0.55, 0.68, 0.59), vec3(0.91, 0.83, 0.64), lift);
	vec3 heart = mix(vec3(0.88, 0.77, 0.55), vec3(0.99, 0.94, 0.81), lift);
	float breath = 0.94 + 0.06 * sin(TIME * 0.9);
	vec3 light = mix(body, heart, smoothstep(0.15, 0.95, face + wash * 0.48) * breath);
	float vein = abs(sin(brush.y * 26.0 + brush.x * 8.0 + wash * 5.0));
	light *= 1.0 + wash * 0.24;
	light = mix(light, vec3(0.98, 0.85, 0.54), 0.31 * (1.0 - smoothstep(0.04, 0.27, vein)));
	ALBEDO = mix(light, vec3(1.0, 0.88, 0.64), (1.0 - smoothstep(0.04, 0.23, face)) * 0.68);
}
