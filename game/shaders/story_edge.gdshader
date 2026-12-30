shader_type canvas_item;
render_mode unshaded;

uniform sampler2D wash : filter_linear_mipmap, repeat_enable;

void fragment() {
	// 留白邊沿紙紋滲入底色，插圖中央保留原畫。
	vec2 edge = min(UV, 1.0 - UV) * vec2(1.78, 1.0);
	vec2 grain = texture(wash, UV * vec2(1.6, 0.9)).rg;
	float fade = min(edge.x, edge.y);
	float soft = clamp(grain.x * 0.5 + grain.y * 0.5, 0.0, 1.0);
	float brush = (soft - 0.50) * 0.105;
	float corner = smoothstep(0.0, 0.24, edge.x + edge.y);
	COLOR.a *= smoothstep(0.001, 0.061, fade) * smoothstep(0.0, 0.10, fade + brush) * corner;
}
