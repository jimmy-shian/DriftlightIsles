shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/creature.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform vec3 ink_color = vec3(0.335, 0.265, 0.215);
uniform vec3 day_tint = vec3(1.0);
uniform float ink_mix = 0.66;
uniform float width_per_meter = 0.0011;
uniform float fade_near = 16.0;
uniform float fade_far = 28.0;

void vertex() {
	pose(VERTEX, NORMAL, UV, INSTANCE_CUSTOM, TIME, float(INSTANCE_ID) * 2.39);
	if (COLOR.a < 0.995) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway(MODEL_MATRIX[3].xyz, 1.0 - COLOR.a), 0.0)).xyz;
	}
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	float press = mix(1.25, 0.65, NORMAL.y * 0.5 + 0.5) * (0.75 + 0.35 * sin(VERTEX.x * 17.0 + VERTEX.y * 13.0) * sin(VERTEX.z * 15.0));
	VERTEX += normalize(NORMAL) * press * width_per_meter * min(d, 9.0) * (1.0 - smoothstep(fade_near, fade_far, d)) / length(MODEL_MATRIX[0].xyz);
	int part = int(UV.x + 0.5);
	if (part == 10 || part == 12 || part == 15 || fract(UV.x + 0.5) > 0.6) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = mix(to_display(COLOR.rgb), ink_color, ink_mix) * mix(vec3(1.0), day_tint, 0.36);
}
