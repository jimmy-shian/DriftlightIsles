shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform sampler2D am_leaves : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform vec3 day_tint = vec3(1.0);
uniform sampler2D wc_foliage : repeat_enable, filter_linear_mipmap;
uniform vec3 player_position = vec3(0.0, -1000.0, 0.0);

varying vec2 exposure;
varying vec3 paint_at;
varying vec3 paint_normal;

void vertex() {
	paint_at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	paint_normal = NORMAL;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = scaled_normal(MODEL_MATRIX, NORMAL);
	exposure = vec2(dot(n, sun_direction) * 0.68 + n.y * 0.32, dot(normalize(at - MAIN_CAM_INV_VIEW_MATRIX[3].xyz), sun_direction));
	float sway = sin(TIME * 1.4 + at.x * 0.6 + at.z * 0.45) * (0.012 + 0.035 * (1.0 - COLOR.a)) * wind_power;
	vec3 away = at - player_position;
	float near = 1.0 - smoothstep(0.3, 1.5, length(away));
	vec3 push = vec3(away.x, 0.0, away.z) * near * 0.25;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(vec3(sway, 0.0, sway * 0.6) + wind_sway(at, 1.0 - COLOR.a) + push, 0.0)).xyz;
}

void fragment() {
	vec3 raw = to_display(COLOR.rgb);
	float green = smoothstep(0.015, 0.10, raw.g - max(raw.r, raw.b));
	ALBEDO = plant_wash(raw, 1.0);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float far = smoothstep(12.0, 48.0, length(VERTEX));
	vec3 wash = paint(ALBEDO, paint_at, normalize(paint_normal));
	wash = wc_leaf(wash, wc_tri(wc_foliage, paint_at * 0.38, normalize(paint_normal)), far);
	ALBEDO = mix(wash, soft_rim(wash, NORMAL, VIEW, length(VERTEX)), 0.71);
	vec2 first = texture(am_leaves, (paint_at.xy + paint_at.z * vec2(0.54, -0.32)) * 0.63).ra;
	vec2 second = texture(am_leaves, (paint_at.zy + paint_at.x * vec2(-0.37, 0.61)) * 0.51 + vec2(0.21, 0.46)).ra;
	vec2 marks = mix(first, second, 0.48);
	float detail = (1.0 - far) * (1.0 - smoothstep(0.055, 0.23, length(fwidth(paint_at))));
	float fleck = ((marks.x - 0.54) * 1.55 + (marks.y - 0.41) * 0.55) * detail;
	float side = exposure.x + fleck * 0.81 + (0.5 - COLOR.a) * 0.46;
	vec3 tint = mix(vec3(0.295, 0.379, 0.398), vec3(0.478, 0.597, 0.40), smoothstep(-0.55, 0.33, side));
	tint = mix(tint, vec3(0.827, 0.838, 0.579), smoothstep(0.21, 0.97, side));
	float rim = 1.0 - smoothstep(0.02, 0.48, abs(dot(normalize(NORMAL), VIEW)));
	ALBEDO = mix(ALBEDO, tint, green * (0.51 - 0.23 * far)) * (1.0 + fleck * 0.20 * green);
	ALBEDO = mix(ALBEDO, PAPER * day_tint, rim * smoothstep(0.12, 0.91, exposure.y) * green * 0.14 * (1.0 - far));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
