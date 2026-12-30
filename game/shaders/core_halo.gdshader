shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy, 0.0), 1.0);
}

void fragment() {
	float glow = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	vec3 tint = mix(vec3(0.86, 0.69, 0.46), vec3(1.0, 0.90, 0.64), smoothstep(0.20, 0.68, glow));
	ALBEDO = tint * glow * glow * (0.15 + 0.02 * sin(TIME * 0.9));
}
