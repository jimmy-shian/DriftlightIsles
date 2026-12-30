shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

varying vec4 tone;
varying float kind;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	tone = COLOR;
	kind = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), 2.0);
	vec2 a = abs(p);
	float star = clamp(1.0 - (pow(a.x, 0.55) + pow(a.y, 0.55)), 0.0, 1.0);
	float shape = kind > 0.5 ? halo : clamp(smoothstep(0.0, 0.23, star) + halo * 0.35, 0.0, 1.0);
	ALBEDO = mix(tone.rgb, vec3(0.94, 0.86, 0.69), 0.35 + smoothstep(0.35, 0.9, shape) * 0.44);
	ALPHA = shape * tone.a;
}
