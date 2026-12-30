shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 day_tint = vec3(1.0);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float phase = 0.0;
uniform float strength = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float brush = texture(grain, UV * 0.78 + phase * vec2(0.012, -0.017)).r;
	float r = length(p) + (brush - 0.5) * 0.035;
	// 三道有缺口的水痕向外暈開。外圈透明，咬鉤時帶一點夕陽金。
	float line = abs(fract(r * 3.0 - phase + 0.5) - 0.5);
	float aa = clamp(fwidth(r) * 1.8, 0.01, 0.18);
	float stroke = 1.0 - smoothstep(0.018, 0.073 + 0.024 * strength + aa, line);
	float breaks = smoothstep(0.22, 0.57, brush);
	float envelope = (1.0 - smoothstep(0.28, 0.98, r)) * smoothstep(0.06, 0.15, r);
	ALBEDO = mix(vec3(0.94, 0.91, 0.87), vec3(0.96, 0.89, 0.74), strength * breaks) * day_tint;
	ALPHA = fade * envelope * mix(0.47, 0.94, strength) * (0.06 + stroke * (0.22 + breaks * 0.78));
}
