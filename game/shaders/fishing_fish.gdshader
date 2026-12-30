shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/object_wash.gdshaderinc"

uniform float night = 0.0;
uniform float fish_night = 0.0;
uniform bool rod = false;
uniform float effort = 0.0;
varying vec2 dab;
varying flat float eye;

void vertex() {
	dab = brush_uv(VERTEX) * 2.3;
	// 四套魚模型的眼珠是唯一的深墨色區塊，保留原有白色眼神光。
	eye = 1.0 - step(0.14, max(COLOR.r, max(COLOR.g, COLOR.b)));
	// 頭部朝 -Z，尾鰭稍晚跟上身體的彎曲。
	float tail = smoothstep(-0.04, 0.22, VERTEX.z);
	float phase = TIME * 7.0 + float(INSTANCE_ID) * 2.39 - tail * 1.6;
	float swing = sin(phase) * 0.39 + effort * sin(phase * 2.0) * 0.18;
	float angle = rod ? 0.0 : swing * tail;
	mat2 sway = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	VERTEX.xz = sway * VERTEX.xz;
	NORMAL.xz = sway * NORMAL.xz;
}

void fragment() {
	vec3 paint = to_display(COLOR.rgb);
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float brush = texture(wash_map, dab).r;
	vec3 tint = object_wash(paint, brush, NORMAL, VIEW, up, length(VERTEX));
	if (rod) {
		float value = dot(paint, vec3(0.30, 0.59, 0.11));
		vec3 wood = mix(vec3(0.38, 0.28, 0.21), vec3(0.86, 0.73, 0.56), value);
		tint = mix(tint, wood * (0.94 + brush * 0.12), 0.48);
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	tint = mix(tint, vec3(1.0, 0.90, 0.67), edge * smoothstep(0.2, 0.85, up) * 0.32);
	if (!rod) {
		float back = smoothstep(-0.24, 0.78, up);
		float detail = 1.0 - smoothstep(4.0, 16.0, length(VERTEX));
		float scales = texture(wash_map, dab * vec2(1.9, 0.95) + vec2(0.21, 0.43)).g;
		float fleck = smoothstep(0.46, 0.78, scales + (brush - 0.5) * 0.24);
		vec3 rim = mix(vec3(0.98, 0.71, 0.60), vec3(1.0, 0.94, 0.74), back);
		tint *= 1.0 + (fleck - 0.35) * detail * (0.09 + 0.10 * back);
		tint = mix(tint, rim, edge * (0.16 + 0.29 * back) + back * (0.10 + 0.16 * fleck * detail));
	}
	ALBEDO = mix(tint, vec3(1.0, 0.70, 0.24), rod ? 0.0 : eye);
	EMISSION = vec3(1.0, 0.63, 0.18) * (rod ? 0.0 : eye) * (0.32 + 0.45 * max(night, fish_night));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
