shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/object_wash.gdshaderinc"
#include "res://shaders/creature.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform float night = 0.0;
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform sampler2D coat_map : filter_linear_mipmap, repeat_disable;

varying vec3 coat_at;
varying vec3 coat_normal;
varying flat float shine;
varying flat float lid;
varying flat float solid;

void vertex() {
	int part = int(UV.x + 0.5);
	// 在擺動、呼吸、拍翼前取樣，避免動作時筆觸滑動。
	coat_at = VERTEX * 5.2;
	coat_normal = NORMAL;
	shine = part == 10 || part == 12 ? 1.0 : (part == 11 ? 0.45 : 0.0);
	lid = part == 10 && flap <= 0.0 ? smoothstep(0.2, 0.8, -INSTANCE_CUSTOM.z - 1.0) : 0.0;
	solid = part >= 10 && part <= 12 || part == 15 ? 1.0 : 0.0;
	pose(VERTEX, NORMAL, UV, INSTANCE_CUSTOM, TIME, float(INSTANCE_ID) * 2.39);
	if (COLOR.a < 0.995) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway(MODEL_MATRIX[3].xyz, 1.0 - COLOR.a), 0.0)).xyz;
	}
}

void fragment() {
	vec3 plain = to_display(COLOR.rgb);
	vec3 coat = texture(coat_map, UV2).rgb;
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float up = world_normal.y;
	float reach = length(VERTEX);
	// 依毛皮底色疊兩種濃淡，眼睛、角尖與金鈴保留原來的實色。
	vec3 brush = wash_at(coat_at, normalize(coat_normal));
	float near_coat = 1.0 - smoothstep(7.0, 24.0, reach);
	float tuft = smoothstep(0.29, 0.67, brush.g * 0.65 + brush.b * 0.35);
	coat *= mix(vec3(1.0), mix(vec3(0.92, 0.93, 0.96), vec3(1.06, 1.04, 1.0), tuft), near_coat);
	float sunlit = smoothstep(-0.38, 0.68, dot(world_normal, sun_direction) + (tuft - 0.5) * 0.16 * near_coat);
	vec3 washed = object_wash(coat, brush.r, NORMAL, VIEW, up, reach);
	coat = mix(coat, washed, 0.52 + 0.48 * near_coat) * mix(vec3(1.0), object_light(sunlit), 0.82 * near_coat);
	float backlight = smoothstep(0.0, 0.85, dot(mat3(INV_VIEW_MATRIX) * -VIEW, sun_direction));
	float edge = 1.0 - smoothstep(0.02, 0.54, abs(dot(NORMAL, VIEW)));
	float fuzz = smoothstep(-0.13, 0.74, up + (tuft - 0.5) * 0.32) * edge * near_coat;
	coat = mix(coat, vec3(0.96, 0.89, 0.77), fuzz * (0.15 + 0.08 * backlight));
	ALBEDO = mix(mix(coat, plain, solid), vec3(0.52, 0.43, 0.37), lid);
	float bright = smoothstep(0.32, 0.65, dot(plain, vec3(0.299, 0.587, 0.114)));
	EMISSION = ALBEDO * 0.2 * step(0.01, flap) * (1.0 - night * 0.7) + plain * shine * bright * (0.34 + 0.58 * night) * (1.0 - lid);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 sun = LIGHT_COLOR / PI * mix(clamp(d, 0.0, 1.0), smoothstep(-0.25, 0.45, d) * 0.8, 0.75) * ATTENUATION;
	DIFFUSE_LIGHT += to_linear(to_display(ambient_linear + sun) - to_display(ambient_linear));
}
