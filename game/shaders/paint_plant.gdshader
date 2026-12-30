shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/unify.gdshaderinc"

uniform sampler2D am_leaves : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_foliage : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_bark : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray paint_tiles : repeat_enable, filter_linear_mipmap;
uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform float scale = 0.21;
uniform vec4 spray_origins[6];
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform vec3 day_tint = vec3(1.0);

varying vec3 at;
varying vec3 local_normal;
varying flat float layer;
varying vec4 exposure;

float land_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float land_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(land_hash(i), land_hash(i + vec2(1.0, 0.0)), f.x), mix(land_hash(i + vec2(0.0, 1.0)), land_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	local_normal = NORMAL;
	layer = floor(UV2.x);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = scaled_normal(MODEL_MATRIX, NORMAL);
	vec3 look = normalize(world - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float zone = land_noise(world.xz * 0.11 + 3.0);
	exposure = vec4(dot(n, sun_direction), n.y, dot(look, sun_direction), zone);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway(world, 1.0 - COLOR.a) * 0.6, 0.0)).xyz;
	if (!IN_SHADOW_PASS && (layer == 4.0 || layer == 5.0) && spray_origins[0].w > 0.5) {
		for (int i = 0; i < 6; i++) {
			if (spray_origins[i].w > 0.5 && distance(MODEL_MATRIX[3].xyz, spray_origins[i].xyz) < 0.12) {
				VERTEX = vec3(0.0);
				break;
			}
		}
	}
}

float leaf_clusters(vec3 p, vec3 n, float reach) {
	vec3 w = n * n;
	vec2 a = texture(am_leaves, vec2(p.z * 0.86 + p.y * 0.51, p.y * 0.86 - p.z * 0.51) * 0.31).ra;
	vec2 b = texture(am_leaves, vec2(p.x * 0.80 - p.z * 0.60, p.z * 0.80 + p.x * 0.60) * 0.27 + vec2(0.23, 0.41)).ra;
	vec2 c = texture(am_leaves, vec2(p.x * 0.94 - p.y * 0.34, p.y * 0.94 + p.x * 0.34) * 0.33 + vec2(0.61, 0.17)).ra;
	vec2 leaf = a * w.x + b * w.y + c * w.z;
	float footprint = length(fwidth(p));
	float fade = (1.0 - smoothstep(0.13, 0.52, footprint)) * (1.0 - smoothstep(75.0, 165.0, reach));
	float broken = smoothstep(0.16, 0.77, leaf.y) - 0.42;
	return fade * ((leaf.x - 0.54) * 1.36 + broken * 0.54);
}

void fragment() {
	float reach = length(VERTEX);
	float distant = smoothstep(14.0, 55.0, reach);
	vec3 color = to_display(COLOR.rgb);
	// 樹冠以法線混合三個方向，防止斜面將筆觸拉成長條。
	vec3 axis = normalize(local_normal);
	vec3 weight = axis * axis;
	vec3 sheet = at * (scale * 0.67);
	vec3 wash = texture(wash_map, sheet.yz).rgb * weight.x
		+ texture(wash_map, sheet.zx).rgb * weight.y
		+ texture(wash_map, sheet.xy).rgb * weight.z;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float rim = 1.0 - smoothstep(0.015, 0.46, abs(dot(normalize(NORMAL), VIEW)));
	float clusters = leaf_clusters(at, axis, reach);
	if (layer == 3.0) {
		vec3 bark = texture(paint_tiles, vec3(UV, layer)).rgb;
		color *= mix(vec3(1.0), bark * 2.0, 0.14);
		vec3 wood = wc_tri(wc_bark, at * vec3(0.51, 0.29, 0.51), axis);
		color = wc_tint(color * 1.12, wood, vec3(0.6922, 0.6051, 0.5139), 1.48, 0.34);
		color += vec3(0.018, 0.014, 0.010) * (1.0 - smoothstep(0.34, 0.64, bark.r));
		color = mix(color, INK, rim * 0.17 * (1.0 - distant));
	} else {
		float pink = layer == 5.0 ? 1.0 : 0.0;
		float snow = smoothstep(0.42, 0.67, color.b) * (1.0 - pink);
		float gold = smoothstep(0.005, 0.075, color.r - color.g) * smoothstep(0.15, 0.30, color.g - color.b) * (1.0 - pink);
		float green = (1.0 - max(pink, max(gold, snow))) * smoothstep(0.004, 0.075, color.g - color.r);
		vec3 original = color;
		vec3 dye = wc_tri(wc_foliage, at * 0.27, axis);
		color = mix(color, wc_leaf(plant_wash(color, 0.86), dye, distant), green);
		// 大片底色疊上破筆，邊界保留深一層的顏料。
		float pool = dot(wash.rg, vec2(0.43, 0.57)) - 0.5;
		float dab = (pool + (dye.g - 0.637) * 0.70 + (exposure.w - 0.5) * 0.16) * (1.0 - distant);
		float sun = exposure.x * 0.66 + exposure.y * 0.34 + dab * 1.05 + clusters * 0.87;
		float warm = smoothstep(-0.39, 0.47, sun);
		vec3 pigment = mix(vec3(0.302, 0.386, 0.401), vec3(0.492, 0.592, 0.401), warm);
		pigment = mix(pigment, vec3(0.828, 0.832, 0.594), smoothstep(0.35, 0.91, sun));
		float value = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(color, pigment * (0.60 + value * 0.64), green * 0.68);
		color *= 1.0 + clusters * 0.27;
		color = mix(color, original * (0.97 + 0.065 * exposure.x + clusters * 0.26), max(pink, gold));
		vec3 frost = mix(vec3(0.83, 0.89, 0.98), vec3(1.0, 0.995, 0.97), smoothstep(-0.43, 0.73, exposure.x));
		color = mix(color, original * frost, snow);
		float back = smoothstep(-0.25, 0.79, exposure.z);
		float scatter = rim * (0.04 + 0.13 * back) * smoothstep(-0.55, 0.57, sun) * (1.0 - snow);
		color = mix(color, vec3(0.953, 0.925, 0.862) * day_tint, scatter * (1.0 - distant));
		color = mix(color, INK, rim * (0.025 + 0.067 * (1.0 - warm) * (1.0 - snow)) * (1.0 - distant));
	}
	color *= 1.0 + (wash.b - 0.5) * 0.083 * (1.0 - distant);
	ALBEDO = mix(color, haze_color, 0.13 * smoothstep(35.0, 135.0, reach));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 sun = LIGHT_COLOR / PI * mix(max(d, 0.0), smoothstep(-0.23, 0.62, d) * 0.80, 0.70) * mix(0.35, 1.0, ATTENUATION);
	DIFFUSE_LIGHT += to_linear(to_display(ambient_linear + sun) - to_display(ambient_linear));
}
