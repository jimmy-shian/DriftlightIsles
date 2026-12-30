shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;


uniform vec3 ink_color = vec3(0.335, 0.265, 0.215);
uniform vec3 day_tint = vec3(1.0);
uniform float ink_mix = 0.80;
uniform float width_per_meter = 0.00084;

varying float distance_softness;

void vertex() {
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	distance_softness = smoothstep(5.5, 15.0, d);
	float press = 1.0 - 0.26 * normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	float width = width_per_meter * min(d, 14.0) * mix(1.0, 0.72, distance_softness);
	VERTEX += NORMAL * width * press / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float strength = ink_mix * mix(1.0, 0.82, distance_softness);
	ALBEDO = mix(vec3(0.97, 0.78, 0.59), ink_color, strength) * mix(vec3(1.0), day_tint, 0.14);
}
