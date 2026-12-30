shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"

uniform float pluck[7];
uniform vec3 lit : source_color = vec3(0.94, 0.87, 0.70);

varying float power;

void vertex() {
	int line = clamp(int(UV.x + 0.5), 0, 6);
	power = pluck[line];
	float bow = sin(UV.y * 3.14159);
	VERTEX.x += bow * power * 0.020 * sin(TIME * 78.0 + float(line) * 1.7);
	VERTEX.xz += NORMAL.xz * power * 0.005;
}

void fragment() {
	float pulse = smoothstep(0.0, 0.86, power);
	float sheen = 1.0 - smoothstep(0.0, 0.52, abs(UV.y - 0.54 - 0.08 * pulse));
	vec3 gold = mix(to_display(COLOR.rgb), lit, 0.18 + 0.74 * pulse);
	ALBEDO = mix(gold, vec3(1.0, 0.95, 0.81), sheen * (0.12 + 0.10 * pulse));
}
