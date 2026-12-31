shader_type canvas_item;

uniform sampler2D from_art : source_color, filter_linear, repeat_disable;
uniform sampler2D next_art : source_color, filter_linear, repeat_disable;
uniform vec2 from_focus = vec2(0.5);
uniform vec2 next_focus = vec2(0.5);
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform float view_ratio = 1.7778;
uniform float art_ratio = 1.7778;
uniform vec3 paper : source_color = vec3(0.953, 0.922, 0.875);

vec2 fitted(vec2 at, vec2 focus) {
	vec2 span = view_ratio > art_ratio ? vec2(1.0, art_ratio / view_ratio) : vec2(view_ratio / art_ratio, 1.0);
	return clamp(focus - span * 0.5, vec2(0.0), vec2(1.0) - span) + at * span;
}

void fragment() {
	vec3 tone = mix(texture(from_art, fitted(UV, from_focus)).rgb, texture(next_art, fitted(UV, next_focus)).rgb, blend);
	vec2 inset = min(UV, 1.0 - UV);
	float edge = smoothstep(0.0, 0.035, inset.x) * smoothstep(0.0, 0.055, inset.y);
	float foot = smoothstep(0.76, 0.94, UV.y) * 0.95;
	COLOR = vec4(mix(tone, paper, max(1.0 - edge, foot)), 1.0);
}
