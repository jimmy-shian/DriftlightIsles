shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform vec3 ink_color = vec3(0.335, 0.265, 0.215);
uniform float ink_mix = 0.88;
uniform float width_per_meter = 0.0015;
uniform float fade_near = 18.0;
uniform float fade_far = 34.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(world, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (mod(floor(UV2.y + 0.5), 2.0) < 0.5) {
		VERTEX = vec3(0.0);
	} else {
		float press = 0.62 + 0.62 * smoothstep(-0.7, 0.8, sin(world.x * 3.7 + world.y * 2.9) * sin(world.z * 3.3 + world.y * 4.1));
		press *= mix(1.25, 0.75, NORMAL.y * 0.5 + 0.5);
		float distance_fade = smoothstep(fade_near, fade_far, d);
		press = mix(press, 0.58, distance_fade);
		VERTEX += NORMAL * width_per_meter * min(d, 12.0) * press * (1.0 - distance_fade) / length(MODEL_MATRIX[0].xyz);
		if (COLOR.a < 0.995) {
			VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway(world, 1.0 - COLOR.a) * 0.6, 0.0)).xyz;
		}
	}
}

void fragment() {
	ALBEDO = mix(to_display(COLOR.rgb) * 0.5, ink_color, ink_mix);
}
