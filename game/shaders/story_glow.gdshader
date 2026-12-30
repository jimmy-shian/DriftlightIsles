shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform int form = 0;
uniform bool facing = true;
uniform vec3 tint : source_color = vec3(0.922, 0.878, 0.745);
uniform float power = 0.4;
uniform vec2 near_fade = vec2(1000.0, 2000.0);

varying float reach;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	reach = length(center);
	if (facing) {
		POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy, 0.0), 1.0);
	}
}

void fragment() {
	float glow = 0.0;
	if (form == 0) {
		float disc = clamp(1.0 - length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
		glow = disc * disc * (0.88 + 0.12 * sin(TIME * 1.1));
	} else if (form == 1) {
		float far = length(UV - vec2(0.5)) * 2.0;
		for (int i = 0; i < 3; i++) {
			float ring = fract(TIME * 0.16 + float(i) / 3.0);
			glow += (1.0 - smoothstep(0.0, 0.068, abs(far - ring))) * (1.0 - ring) * smoothstep(0.0, 0.15, ring);
		}
	} else if (form == 2) {
		float side = 1.0 - abs(UV.x - 0.5) * 2.0;
		glow = side * side * (1.0 - smoothstep(0.35, 1.0, UV.y)) * smoothstep(0.0, 0.12, UV.y) * (0.8 + 0.2 * sin(TIME * 0.7 + UV.x * 5.0));
	} else {
		float flow = UV.y * 2.2 - TIME * 0.55;
		float wave = sin(flow * 6.283 + sin(UV.x * 9.0) * 1.4) * 0.5 + 0.5;
		float fine = sin(flow * 14.1 + UV.x * 17.0) * 0.5 + 0.5;
		glow = (0.35 + 0.5 * wave * wave + 0.25 * fine * wave) * smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x)) * smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
	}
	vec3 pigment = mix(vec3(0.68, 0.82, 0.81), vec3(0.92, 0.86, 0.70), smoothstep(-0.08, 0.12, tint.r - tint.b));
	ALBEDO = mix(tint, pigment, 0.38) * glow * power * 0.79 * (1.0 - smoothstep(near_fade.x, near_fade.y, reach));
}
