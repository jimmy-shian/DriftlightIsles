shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/unify.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform vec3 ink_color = vec3(0.335, 0.265, 0.215);
uniform float ink_mix = 0.82;
uniform float width_per_meter = 0.0014;
uniform float fade_near = 18.0;
uniform float fade_far = 36.0;
uniform float morph = 0.0;
uniform float inside = 0.0;

varying float fade;

void vertex() {
	fade = 0.0;
	vec3 n = octant_normal(UV);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float d = distance(world, eye);
	float wobble = 0.8 + 0.3 * sin(world.x * 3.1 + world.y * 2.3) * sin(world.z * 2.7 + world.y * 1.9);
	float distance_fade = smoothstep(fade_near, fade_far, d);
	float width = width_per_meter * d * wobble;
	if (morph > 0.5) {
		float whole = unify_amount(world, eye);
		VERTEX += octant_normal(UV2) * CUSTOM0.x * whole;
		fade = max(whole, distance_fade);
		COLOR.rgb = mix(COLOR.rgb, CUSTOM0.yzw, whole);
	} else {
		VERTEX += n * width * (1.0 - distance_fade) / length(MODEL_MATRIX[0].xyz);
	}
	if (COLOR.a < 0.995) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - COLOR.a), 0.0)).xyz;
	}
	if (morph > 0.5) {
		VERTEX += n * width * (1.0 - fade) / max(length(mat3(MODEL_MATRIX) * n), 0.00001);
	}
}

void fragment() {
	if (fade >= 1.0) {
		discard;
	}
	float reach_now = length(VERTEX) * mix(1.0, 0.05, inside);
	if (reach_now < 1.5 &&  fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > smoothstep(0.55, 1.5, reach_now)) {
		discard;
	}
	ALBEDO = mix(to_display(COLOR.rgb) * (1.0 - 0.3 * fade), ink_color, ink_mix * (1.0 - fade));
}
