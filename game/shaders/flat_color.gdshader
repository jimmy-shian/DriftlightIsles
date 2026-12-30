shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"

uniform float strength = 1.0;

void fragment() {
	vec3 base = to_display(COLOR.rgb * strength);
	// 僅暈開發光材質邊緣，主角眼睛沿用原本的深色。
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	float glow = smoothstep(1.0, 1.2, strength);
	// 金色鑲線比星芒再深一階，淺色燈芯和冷色光源保持原色。
	float gilt = glow * smoothstep(0.32, 0.45, base.r - base.b) * (1.0 - smoothstep(0.76, 0.91, base.g));
	base *= mix(vec3(1.0), vec3(0.92, 0.86, 0.80), gilt);
	ALBEDO = mix(base, vec3(1.0, 0.91, 0.71), edge * edge * glow * 0.28);
}
