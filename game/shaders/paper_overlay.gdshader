shader_type canvas_item;
render_mode unshaded, blend_mul;

uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform vec3 day_tint = vec3(1.0);

uniform sampler2D wc_paper : repeat_enable, filter_linear_mipmap;
uniform float paper_night = 0.0;

void fragment() {
	vec2 at = FRAGCOORD.xy / 512.0;
	float fiber = texture(wc_paper, at).g - 0.9549;
	float cloud = texture(wash_map, at * 0.37).r;
	vec2 away = (UV - 0.5) * 2.0;
	float edge = smoothstep(0.98, 1.44, length(away) + (cloud - 0.5) * 0.22);
	float pressure = (1.0 - 0.84 * paper_night) * clamp(day_tint.g, 0.28, 1.0);
	vec3 margin = mix(vec3(1.0), vec3(0.968, 0.942, 0.902), edge * 0.45 * pressure);
	COLOR = vec4(margin * (1.0 + clamp(fiber * 1.34, -0.105, 0.055) * pressure), 1.0);
}
