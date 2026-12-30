shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"
#include "res://shaders/rock_facet.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_mid : source_color = vec3(0.78, 0.647, 0.506);
uniform vec3 rock_light : source_color = vec3(0.878, 0.812, 0.698);
uniform vec3 rock_dark : source_color = vec3(0.612, 0.514, 0.424);
uniform sampler2D wc_cobble : repeat_enable, filter_linear_mipmap;
uniform bool chamber = false;
uniform float layer_height = 3.4;
uniform float cover_slope = 0.72;
uniform float blend_near = 55.0;
uniform float blend_far = 145.0;
uniform float blend_most = 0.34;

varying vec3 world_position;
varying vec3 world_normal;

float band_tone(float index) {
	return fract(sin(index * 12.9898) * 43.7585);
}

vec3 tone_color(float tone) {
	return tone < 0.42 ? rock_mid : (tone < 0.78 ? mix(rock_mid, rock_light, 0.62) : mix(rock_mid, rock_dark, 0.42));
}

varying float sunk;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunk = world_position.y - MODEL_MATRIX[3].y;
	world_normal = scaled_normal(MODEL_MATRIX, NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 p = world_position;
	float broad = texture(grain, p.xz * 0.012).r;
	float side = dot(p.xz, vec2(0.79, 0.61)) + (broad - 0.5) * 3.0;
	float fine = texture(grain, vec2(side * 0.13, p.y * 0.045)).r;
	float warp = land_noise(vec2(p.x * 0.055 + p.y * 0.031, p.z * 0.049 - 2.3)) - 0.5;
	float h = (p.y + (broad - 0.5) * 4.2 + warp * 5.8 + side * 0.16 + (fine - 0.5) * 0.55) / (layer_height * 1.5);
	float index = floor(h);
	float f = h - index;
	float split = 0.34 + 0.42 * band_tone(index + 7.0 + floor(broad * 5.0));
	float aa = clamp(fwidth(h) * 1.8, 0.14, 0.5);
	vec3 a = tone_color(band_tone(index));
	vec3 b = tone_color(band_tone(index + 31.0));
	vec3 below = tone_color(band_tone(index + 30.0));
	vec3 rock = mix(a, b, smoothstep(split - aa, split + aa, f));
	rock = mix(below, rock, smoothstep(0.0, aa * 2.0, f));
	float seam = (1.0 - smoothstep(0.0, 0.18 + aa, min(abs(f - split), f))) * smoothstep(0.28, 0.72, fine + warp * 0.5);
	float whole = blend_most * smoothstep(blend_near, blend_far, distance(p, CAMERA_POSITION_WORLD));
	rock = mix(rock, mix(rock_mid, rock_light, 0.22), whole);
	rock *= 1.0 - 0.032 * cliff_detail(length(VERTEX)) * (1.0 - whole) * seam;
	rock *= mix(0.965 + 0.07 * smoothstep(0.38, 0.62, fine), 1.0, whole);
	vec3 cover = to_display(COLOR.rgb);
	float speck = texture(grain, p.xz * 0.19).r;
	cover *= 0.965 + 0.07 * smoothstep(0.4, 0.6, speck);
	float up = n.y + (UV.x - 0.5) * 3.0 + (speck - 0.5) * 0.22 + (fine - 0.5) * 0.1;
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
	if (chamber) {
		float stain = land_noise(p.xz * 0.39 + p.y * vec2(0.23, -0.37));
		float moss = smoothstep(0.58, 0.82, stain + (fine - 0.5) * 0.36) * (1.0 - smoothstep(0.3, 0.86, n.y));
		body = mix(body, vec3(0.79, 0.72, 0.63) * (0.91 + fine * 0.18), 0.47);
		body = wc_stone(body, wc_tri(wc_cobble, p * 0.32, n));
		body = mix(body, vec3(0.56, 0.61, 0.47), moss * 0.49);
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
