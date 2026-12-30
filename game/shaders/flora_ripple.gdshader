shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.99, 0.96, 0.86);
uniform vec3 day_tint = vec3(1.0);
uniform float rain_mix = 0.0;
uniform float strength = 0.5;
uniform float fade_near = 26.0;
uniform float fade_far = 52.0;

varying float phase;
varying float seen;

void vertex() {
	phase = INSTANCE_CUSTOM.r;
	seen = 1.0 - smoothstep(fade_near, fade_far, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
}

float ring(float r, float t) {
	float width = 0.048 + 0.035 * t + min(0.05, fwidth(r));
	float band = 1.0 - smoothstep(0.005, width, abs(r - t * 0.85));
	return band * smoothstep(0.0, 0.2, t) * (1.0 - t) * (1.0 - t * 0.4);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = atan(p.y, p.x + 0.00001);
	float brush = sin(turn * 3.0 + phase * 20.0 + TIME * 0.48);
	float r = length(p) * (1.0 + 0.042 * brush);
	float beat = TIME * 0.2 + phase * 7.0;
	float mark = ring(r, fract(beat)) + ring(r, fract(beat + 0.42)) * 0.82;
	mark += rain_mix * ring(r, fract(TIME * 0.51 + phase * 5.0)) * 0.52;
	ALBEDO = mix(vec3(0.76, 0.89, 0.85), tone, 0.73 + 0.27 * brush) * day_tint;
	ALPHA = min(1.0, mark * strength * seen * (1.24 + 0.34 * brush + 0.42 * rain_mix));
}
