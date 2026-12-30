shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tone : source_color = vec3(0.235, 0.185, 0.205);
uniform float depth = 0.8;
uniform float still = 0.0;
uniform float reach = 46.0;

varying float strength;

void vertex() {
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.xyz *= 0.988;
	POSITION = PROJECTION_MATRIX * seen;
	strength = max(INSTANCE_CUSTOM.r, still) * (1.0 - smoothstep(reach * 0.6, reach, away));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float shade = 1.0 - smoothstep(0.12, 1.0, r);
	ALBEDO = tone;
	ALPHA = min(shade * sqrt(shade) * strength * depth * 1.18, 1.0);
}
