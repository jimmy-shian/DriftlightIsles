shader_type spatial;
render_mode unshaded, shadows_disabled;

#include "res://shaders/soft_light.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform vec3 rim : source_color;

void fragment() {
	// 沿用建材原有的頂點色，讓窗框、屋瓦與門柱在半透明狀態仍能辨認。
	float paper = texture(grain, UV * 0.8).r - 0.5;
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float edge = 1.0 - smoothstep(0.035, 0.67, abs(dot(NORMAL, VIEW)) + paper * 0.14);
	vec3 wash = mix(to_display(COLOR.rgb), tint, 0.48);
	wash *= 0.87 + 0.13 * up + 0.16 * paper;
	ALBEDO = mix(mix(wash, vec3(0.95, 0.91, 0.84), 0.09), rim, 0.62 * edge);
	ALPHA = 0.52 + 0.16 * edge + 0.12 * paper;
}
