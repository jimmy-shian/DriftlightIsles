shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform bool raining = false;
uniform vec3 soil_light : source_color = vec3(0.83, 0.72, 0.57);
uniform vec3 soil_mid : source_color = vec3(0.74, 0.59, 0.49);
uniform vec3 soil_deep : source_color = vec3(0.63, 0.52, 0.49);
uniform vec3 sand_light : source_color = vec3(0.95, 0.87, 0.73);
uniform vec3 sand_mid : source_color = vec3(0.87, 0.76, 0.60);
uniform vec3 sand_deep : source_color = vec3(0.76, 0.63, 0.49);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = scaled_normal(MODEL_MATRIX, NORMAL);
}

void fragment() {
	vec3 p = world_position;
	vec3 n = normalize(world_normal);
	vec3 cover = to_display(COLOR.rgb);
	float speck = texture(grain, p.xz * 0.19).r;
	cover *= 0.965 + 0.07 * smoothstep(0.4, 0.6, speck);
	float green = smoothstep(0.02, 0.09, cover.g - max(cover.r, cover.b));
	float snow = smoothstep(0.72, 0.86, min(cover.r, cover.b));
	float sandy = (1.0 - green) * (1.0 - snow);
	float side = p.x * 0.8 + p.z * 0.6;
	float wall = 1.0 - smoothstep(0.62, 0.92, n.y);
	float fine = mix(land_noise(p.xz * 3.1), land_noise(vec2(side * 2.2, p.y * 5.0)), wall);
	float broad = land_noise(p.xz * 1.1 + 4.0);
	float deep = clamp(UV2.y / 1.3 + (broad - 0.5) * 0.34, 0.0, 1.0);
	float band = smoothstep(0.12, 0.52, deep) * 0.55 + smoothstep(0.48, 0.94, deep) * 0.45;
	vec3 soil = mix(mix(soil_light, soil_mid, smoothstep(0.0, 0.5, band)), soil_deep, smoothstep(0.5, 1.0, band));
	vec3 sand = mix(mix(sand_light, sand_mid, smoothstep(0.0, 0.5, band)), sand_deep, smoothstep(0.5, 1.0, band));
	vec3 earth = mix(soil, sand, sandy * 0.85);
	vec3 wash = texture(wash_map, p.xz * 0.28 + p.y * vec2(0.12, 0.26)).rgb;
	earth *= 0.79 + 0.18 * fine + 0.23 * wash.r;
	// 剖面細褐線在土層間斷開，草根旁留一圈不規則的鼠尾草綠。
	float layer = (UV2.y + (broad - 0.5) * 0.15 + (wash.g - 0.5) * 0.045) * 4.1;
	float span = fwidth(layer);
	float feather = clamp(span * 0.5, 0.01, 0.18);
	float seam = fract(layer + 0.5) - 0.5;
	float bank = wall * smoothstep(0.29, 0.62, wash.r) * (1.0 - smoothstep(0.08, 0.36, span));
	float ink = smoothstep(-feather, feather, seam);
	earth *= 1.0 - bank * ink * (1.0 - smoothstep(0.01 - feather, 0.066 + feather, seam)) * 0.34;
	earth += vec3(0.055, 0.044, 0.026) * bank * (1.0 - ink) * smoothstep(-0.27, -0.02, seam);
	float roots = green * (1.0 - smoothstep(0.0, 0.18, UV2.y)) * smoothstep(0.47, 0.74, wash.g + (fine - 0.5) * 0.52);
	earth = mix(earth, vec3(0.57, 0.62, 0.38), roots * 0.76);
	float stone = mix(land_noise(p.xz * 5.8 + 11.0), land_noise(vec2(side * 4.3, p.y * 6.5) + 11.0), wall);
	float stone_aa = min(fwidth(stone) * 0.5, 0.12);
	earth = mix(earth, INK, smoothstep(0.755 - stone_aa, 0.79 + stone_aa, stone) * 0.58);
	earth = mix(earth, mix(vec3(0.58, 0.59, 0.56), vec3(0.88, 0.80, 0.67), broad), smoothstep(0.79 - stone_aa, 0.84 + stone_aa, stone));
	earth = wc_cliff(earth, p * 2.4, n, 0.52 * (1.0 - snow));
	float sun = smoothstep(-0.24, 0.58, dot(n, vec3(0.472, 0.643, 0.604)));
	vec3 tint = mix(vec3(0.54, 0.51, 0.64), vec3(0.953, 0.925, 0.863), sun);
	earth = mix(earth, tint, wall * 0.085);
	earth *= mix(1.0, raining ? 0.78 : 0.91, smoothstep(0.1, 1.2, UV2.y));
	float grit = land_noise(p.xz * 12.0 + p.y * vec2(3.5, 7.1));
	float margin = UV2.x + (fine - 0.5) * 0.42 + (wash.g - 0.5) * 0.29 + (grit - 0.5) * 0.17;
	float aa = clamp(fwidth(margin), 0.025, 0.13);
	float exposed = smoothstep(0.48 - aa, 0.48 + aa, margin);
	float crumbs = smoothstep(0.67, 0.79, grit) * smoothstep(0.15, 0.42, margin);
	exposed = max(exposed, crumbs);
	earth = mix(earth, INK, (1.0 - smoothstep(0.015, 0.065 + aa, abs(margin - 0.49))) * 0.36);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 body = mix(land_ground(cover, p, n), earth, exposed);
	ALBEDO = land_rim(body, NORMAL, VIEW, length(VERTEX), exposed * 0.42);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
