shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"
#include "res://shaders/rock_facet.gdshaderinc"
#include "res://shaders/unify.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 warm_light : source_color = vec3(0.902, 0.839, 0.722);
uniform vec3 warm_mid : source_color = vec3(0.812, 0.686, 0.525);
uniform vec3 warm_deep : source_color = vec3(0.725, 0.541, 0.369);
uniform vec3 warm_dark : source_color = vec3(0.557, 0.427, 0.322);
uniform vec3 cool_light : source_color = vec3(0.725, 0.698, 0.671);
uniform vec3 cool_mid : source_color = vec3(0.596, 0.569, 0.553);
uniform vec3 cool_dark : source_color = vec3(0.451, 0.427, 0.427);
uniform float cover_slope = 0.72;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 trait;

varying float sunk;

void vertex() {
	float whole = unify_amount((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	vec3 body = octant_normal(UV2);
	VERTEX += body * CUSTOM0.x * whole;
	NORMAL = normalize(mix(NORMAL, body, whole));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunk = world_position.y - MODEL_MATRIX[3].y;
	world_normal = scaled_normal(MODEL_MATRIX, NORMAL);
	trait = vec3(mix(UV.x, CUSTOM0.z, whole), mix(UV.y, CUSTOM0.y, whole), whole);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 p = world_position;
	float broad = texture(grain, p.xz * 0.012).r;
	float side = dot(p.xz, vec2(0.79, 0.61)) + (broad - 0.5) * 3.0;
	float fine = texture(grain, vec2(side * 0.13, p.y * 0.045)).r;
	fine = mix(fine, texture(grain, p.xz * 0.09).r, smoothstep(0.5, 0.8, abs(n.y)));
	float cool = step(1.5, trait.y);
	float tone = clamp(trait.y - cool * 2.0 + (fine - 0.5) * 0.08 * (1.0 - trait.z), 0.0, 1.0);
	vec3 warm = tone < 0.35 ? mix(warm_dark, warm_deep, tone / 0.35) : (tone < 0.68 ? mix(warm_deep, warm_mid, (tone - 0.35) / 0.33) : mix(warm_mid, warm_light, (tone - 0.68) / 0.32));
	vec3 gray = tone < 0.5 ? mix(cool_dark, cool_mid, tone * 2.0) : mix(cool_mid, cool_light, tone * 2.0 - 1.0);
	vec3 rock = mix(warm, gray, cool);
	float h = (p.y + (broad - 0.5) * 4.4 + side * 0.14 + (fine - 0.5) * 1.9) / 3.45;
	float aa = fwidth(h);
	float line = (1.0 - smoothstep(0.0, 0.24 + aa * 1.5, abs(fract(h) - 0.5))) * smoothstep(0.25, 0.75, fine);
	float wall = 1.0 - smoothstep(0.45, 0.75, abs(n.y));
	rock *= 1.0 - 0.022 * cliff_detail(length(VERTEX)) * line * wall * (1.0 - trait.z) * (1.0 - smoothstep(0.08, 0.35, aa));
	rock *= mix(0.965 + 0.07 * smoothstep(0.38, 0.62, fine), 0.90 + 0.20 * smoothstep(0.22, 0.78, broad * 0.65 + fine * 0.35), trait.z);
	vec3 cover = to_display(COLOR.rgb);
	float speck = texture(grain, p.xz * 0.19).r;
	cover *= 0.965 + 0.07 * smoothstep(0.4, 0.6, speck);
	float up = n.y + (trait.x - 0.5) * 3.0 + (speck - 0.5) * 0.22 + (fine - 0.5) * 0.1;
	float edge = clamp(fwidth(up), 0.1, 0.24);
	float laid = smoothstep(cover_slope - edge, cover_slope + edge, up);
	float reach = length(VERTEX);
	vec3 footprint = fwidth(p);
	float pixel = max(0.0001, max(footprint.x, max(footprint.y, footprint.z)));
	vec3 cut_n = n;
	vec3 body = vec3(0.0);
	if (laid < 0.99) {
		body = rock_wash(rock, p, n, reach, pixel, fine, cut_n);
	}
	if (laid > 0.01) {
		body = mix(body, land_ground(cover, p, n), laid >= 0.99 ? 1.0 : laid);
	}
	body *= land_under(sunk);
	vec3 silhouette = mat3(VIEW_MATRIX) * n;
	float facing = abs(dot(silhouette, VIEW));
	float relief = smoothstep(0.06, 0.34, facing) * (1.0 - laid);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mix(n, cut_n, relief));
	float line_ink = (1.0 - laid) * (1.0 - smoothstep(0.55, 0.85, abs(n.y)));
	line_ink *= 0.62 * (1.0 - smoothstep(16.0, 65.0, reach));
	ALBEDO = land_rim(body, silhouette, VIEW, reach, line_ink);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
