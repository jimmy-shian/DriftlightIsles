shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

uniform vec3 day_tint = vec3(1.0);
uniform vec3 ambient_linear = vec3(0.47, 0.50, 0.60);
uniform vec3 haze_color : source_color = vec3(0.863, 0.914, 0.925);

varying float caustic;
varying float haze;

void vertex() {
	float h = UV.y;
	float phase = INSTANCE_CUSTOM.r * TAU;
	float soft = INSTANCE_CUSTOM.g;
	vec2 run = INSTANCE_CUSTOM.ba;
	float speed = length(run);
	vec2 along = speed > 0.01 ? run / speed : vec2(0.86, 0.51);
	vec2 across = vec2(-along.y, along.x);
	float tall = length(MODEL_MATRIX[1].xyz);
	float beat = TIME * (1.05 + 0.34 * soft + 1.5 * speed) + phase * 0.35 + UV2.x - h * 4.2 - dot(MODEL_MATRIX[3].xz, along) * 0.8;
	float bend = h * h * tall;
	float lean = smoothstep(0.0, 0.75, speed) * 0.92 + sin(beat) * (0.20 + 0.10 * speed);
	vec2 drift = (along * lean + across * sin(beat * 0.73 + phase) * (0.17 + 0.08 * speed)) * bend;
	float fall = dot(drift, drift) / (2.0 * max(tall * max(h, 0.2), 0.05));
	VERTEX.y *= 0.88 + 0.12 * soft;
	vec3 shift = vec3(drift.x, -min(fall, tall * h * 0.55), drift.y);
	VERTEX += (vec4(shift, 0.0) * MODEL_MATRIX).xyz / vec3(dot(MODEL_MATRIX[0], MODEL_MATRIX[0]), dot(MODEL_MATRIX[1], MODEL_MATRIX[1]), dot(MODEL_MATRIX[2], MODEL_MATRIX[2]));
	caustic = sin(h * 9.0 - TIME * 1.8 + phase + UV2.x) * 0.5 + 0.5;
	haze = smoothstep(18.0, 75.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec3 leaf = mix(vec3(0.20, 0.40, 0.38), vec3(0.42, 0.67, 0.53), smoothstep(0.0, 1.0, UV.y));
	float edge = smoothstep(0.53, 1.0, abs(UV.x * 2.0 - 1.0));
	float gleam = smoothstep(0.58, 0.94, caustic) * UV.y * (0.05 + 0.18 * edge);
	leaf = mix(leaf, vec3(0.97, 0.91, 0.70), gleam * (1.0 - haze));
	ALBEDO = mix(leaf * day_tint * (0.90 + 0.20 * ambient_linear), haze_color, haze * 0.70);
}
