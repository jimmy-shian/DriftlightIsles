shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float water_line = 0.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 base = to_display(COLOR.rgb);
	float below = smoothstep(0.1, 1.2, water_line - world_position.y);
	vec2 flat_uv = world_position.xz * 0.11;
	float a = texture(grain, flat_uv + vec2(TIME * 0.028, TIME * 0.017)).r;
	float b = texture(grain, flat_uv * 1.3 - vec2(TIME * 0.021, TIME * 0.031)).r;
	float net_a = 1.0 - smoothstep(0.008, 0.082, abs(a - b));
	float net_b = 1.0 - smoothstep(0.012, 0.091, abs(a + b - 1.0));
	float net = (net_a * 0.25 + net_b * 0.17) * below * (1.0 - smoothstep(18.0, 66.0, length(VERTEX)));
	vec3 sand = land_sand(0.69 + (land_noise(world_position.xz * 0.21) - 0.5) * 0.3);
	vec3 water = mix(vec3(0.60, 0.80, 0.78), vec3(0.29, 0.56, 0.62), smoothstep(0.4, 4.5, water_line - world_position.y));
	vec3 bed = mix(land_ground(base, world_position, mat3(INV_VIEW_MATRIX) * NORMAL), mix(sand, water, 0.56), below * 0.83);
	bed *= mix(vec3(1.0), wc_waves(wc_water, flat_uv * 1.2, TIME * vec2(0.016, -0.012)), below * 0.46);
	ALBEDO = land_rim(mix(bed, vec3(1.0, 0.95, 0.78), net), NORMAL, VIEW, length(VERTEX), 0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
