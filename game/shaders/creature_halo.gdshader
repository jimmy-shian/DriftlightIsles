shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint = vec3(0.96, 0.85, 0.64);
uniform float night = 0.0;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 seen = center + vec3(VERTEX.xy * size, 0.0) - normalize(center) * 0.3;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	float edge = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	ALBEDO = tint * edge * edge * night * 0.29;
}
