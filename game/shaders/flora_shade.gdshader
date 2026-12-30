shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tone : source_color = vec3(0.295, 0.255, 0.265);

varying float seen;

void vertex() {
	seen = 1.0 - smoothstep(0.4, 0.75, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) / max(INSTANCE_CUSTOM.a, 0.1));
	seen *= 1.0 - INSTANCE_CUSTOM.r;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = tone;
	ALPHA = (1.0 - smoothstep(0.02, 1.0, r)) * seen * 0.472;
}
